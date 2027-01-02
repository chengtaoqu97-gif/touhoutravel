extends Node3D
## Art origin is the chest; the PMX faces local +Z.
const MODEL := preload("res://boss/cirno.glb")
const Patterns = preload("res://scripts/boss/ice_patterns.gd")
const CastMotion = preload("res://scripts/boss/cast_motion.gd")
var motion: CastMotion
const AsterActor = preload("res://scripts/player/aster_actor.gd")
var rig: Skeleton3D
var aster := AsterActor.new()
var skin: MeshInstance3D
var dress: Array[StringName] = []
var hair: Array[StringName] = []
var wings: Array[MeshInstance3D] = []
var bow := Node3D.new()
var wing_material := StandardMaterial3D.new()
var clock := 0.
var tilt := Vector2.ZERO
var rate := Vector2.ZERO
var cloth := Vector2.ZERO
var gaze := Vector2.ZERO
var wing_phase := 0.
var travel := 0.
var braking := 0.
var drive := 0.
var lift_age := 3.
var last_phase := 0
var chest_turn := 0.
var windup := 0.
var release := 0.
var expression := Vector4.ZERO
var arms: Array[Arm] = []
var bones := {}
var rest_rot: Array[Quaternion] = []
var rest_frame: Array[Quaternion] = []
var brow_shape: int
var smile_shape: int
var narrow_shape: int
var open_shape: int
var wide_shape: int
var blink_shape: int
var wing_root: Node3D
var magic_circle: MeshInstance3D
var magic_mat: ShaderMaterial
var orbit_shards: Array[MeshInstance3D] = []
var aura_level := 0.0

class Arm:
	var side: float
	var shoulder: int
	var elbow: int
	var wrist: int
	var fingers := PackedInt32Array()
	var upper: Vector3
	var lower: Vector3
	var hand := Vector3.ZERO

var yaw := 0.

static func crystal() -> ArrayMesh:
	var shape := SurfaceTool.new()
	shape.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := i*TAU/6.
		var b := (i+1)*TAU/6.
		var l := Vector3(.23*cos(a),-.13,.19*sin(a))
		var r := Vector3(.23*cos(b),-.13,.19*sin(b))
		for v: Vector3 in [Vector3.UP,l,r,Vector3.DOWN*.72,r,l]:
			shape.set_smooth_group(-1)
			shape.add_vertex(v)
	shape.generate_normals()
	return shape.commit()

static func ribbon_loop() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := [Vector3(.04,.035,.036),Vector3(.18,.15,.006),Vector3(.37,.19,-.045),Vector3(.41,.13,-.062),Vector3(.37,-.10,-.050),Vector3(.18,-.079,.004),Vector3(.04,-.025,.035)]
	for i in rim.size():
		var a: Vector3 = rim[i]
		var b: Vector3 = rim[(i+1)%rim.size()]
		for v: Vector3 in [a,b,Vector3(.22,.018,.061),b,a,Vector3(.21,.028,-.105)]:
			st.set_smooth_group(-1)
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()

func _ready() -> void:
	var model := MODEL.instantiate() as Node3D
	add_child(model)
	model.position.y = -1.0
	model.scale *= 1.32
	rig = model.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	motion = CastMotion.new()
	motion.bind(model, rig, CastMotion.Role.CIRNO)
	for m in model.find_children("*","MeshInstance3D",true,false):
		if m.find_blend_shape_by_name("Smile")>=0: skin = m
	blink_shape = skin.find_blend_shape_by_name("Blink")
	brow_shape = skin.find_blend_shape_by_name("FocusBrow")
	smile_shape = skin.find_blend_shape_by_name("Smile")
	narrow_shape = skin.find_blend_shape_by_name("NarrowEyes")
	open_shape = skin.find_blend_shape_by_name("OpenMouth")
	wide_shape = skin.find_blend_shape_by_name("WideEyes")
	for i in rig.get_bone_count():
		var id := rig.get_bone_name(i)
		bones[id] = i
		rest_rot.append(rig.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion())
		rest_frame.append(rig.get_bone_global_rest(i).basis.orthonormalized().get_rotation_quaternion())
		if "Skirt" in id and "0_0" in id: dress.append(id)
		if str(id).begins_with("髪_") and str(id).ends_with("-01"): hair.append(id)
	for prefix in ["左","右"]:
		var a := Arm.new()
		a.side = 1. if prefix=="左" else -1.
		a.shoulder = bones[prefix+"腕"]
		a.elbow = bones[prefix+"ひじ"]
		a.wrist = bones[prefix+"手首"]
		a.upper = rig.get_bone_global_rest(a.elbow).origin-rig.get_bone_global_rest(a.shoulder).origin
		a.lower = rig.get_bone_global_rest(a.wrist).origin-rig.get_bone_global_rest(a.elbow).origin
		for digit in ["人指","中指","薬指","小指"]:
			for joint in ["１","２"]:
				var finger := rig.find_bone(prefix+digit+joint)
				if finger>=0:a.fingers.append(finger)
		arms.append(a)
	aster.bind_hand(rig, 1.0, "左手首", AsterActor.CIRNO_LEFT_DIGITS)
	aster.bind_hand(rig, -1.0, "右手首", AsterActor.CIRNO_RIGHT_DIGITS)
	aster.bind_eyes(rig, "頭", ["左目", "右目"])
	wing_root = _socket(&"上半身3")
	var head_socket := _socket(&"頭")
	reset_motion()
	wing_material.albedo_color = Color(.48,.86,1.0,.82)
	wing_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wing_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	wing_material.emission_enabled = true
	wing_material.emission = Color(.32,.78,1.0)
	wing_material.emission_energy_multiplier = 1.65
	var mesh := crystal()
	for i in 6:
		var shard := MeshInstance3D.new()
		shard.mesh = mesh
		shard.material_override = wing_material
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wing_root.add_child(shard)
		wings.append(shard)
	# Gorgeous rotating hexagram ice magic circle + orbiting crystal prisms
	magic_circle = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(5.2, 5.2)
	magic_circle.mesh = quad
	magic_mat = ShaderMaterial.new()
	magic_mat.shader = preload("res://shaders/boss/boss_magic_circle.gdshader")
	magic_mat.set_shader_parameter("primary_color", Color(0.32, 0.85, 1.0))
	magic_mat.set_shader_parameter("accent_color", Color(0.92, 0.98, 1.0))
	magic_mat.set_shader_parameter("petals", 6.0)
	magic_circle.material_override = magic_mat
	magic_circle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	magic_circle.position = Vector3(0.0, 0.1, -0.65)
	add_child(magic_circle)
	var orb_mat := StandardMaterial3D.new()
	orb_mat.albedo_color = Color("#b8f1ff")
	orb_mat.emission_enabled = true
	orb_mat.emission = Color(0.38, 0.88, 1.0)
	orb_mat.emission_energy_multiplier = 2.1
	orb_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 6:
		var prism := MeshInstance3D.new()
		prism.mesh = mesh
		prism.material_override = orb_mat
		prism.scale = Vector3.ONE * 0.34
		prism.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(prism)
		orbit_shards.append(prism)
	var bow_src := StandardMaterial3D.new()
	bow_src.albedo_color = Color("#326fa8")
	bow_src.roughness = 0.55
	var bow_mat := CastMotion.make_cast_material(bow_src, 2, 0.80, false)
	head_socket.add_child(bow)
	bow.position = Vector3(0,.94,-.09)
	var fabric := ribbon_loop()
	var knot := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = .065
	ball.height = .096
	ball.radial_segments = 8
	ball.rings = 4
	knot.mesh = ball
	knot.material_override = bow_mat
	bow.add_child(knot)
	for side: float in [-1.,1.]:
		var fold := MeshInstance3D.new()
		fold.mesh = fabric
		fold.material_override = bow_mat
		bow.add_child(fold)
		fold.scale.x = side
		fold.rotation.z = side*.12

# Keep original art-space offsets while following the animated chest and head.
func _socket(id: StringName) -> Node3D:
	var anchor := BoneAttachment3D.new()
	anchor.bone_name = id
	rig.add_child(anchor)
	var socket := Node3D.new()
	anchor.add_child(socket)
	# The GLB may insert identity nodes above the skeleton: use its full rest frame.
	socket.transform = (global_transform.affine_inverse()*rig.global_transform*rig.get_bone_global_rest(bones[id])).affine_inverse()
	return socket

func reset_motion() -> void:
	clock = 0.
	aster.reset(0.9)
	wing_phase = .5
	travel = 0.
	braking = 0.
	drive = 0.
	lift_age = 3.
	last_phase = 0
	tilt = Vector2.ZERO
	rate = Vector2.ZERO
	gaze = Vector2.ZERO
	cloth = Vector2.ZERO
	expression = Vector4.ZERO
	chest_turn = 0.
	windup = 0.
	release = 0.
	yaw = 0.
	rotation = Vector3.ZERO
	for a in arms:
		a.hand = Vector3(a.side*.19,-.28,.07)

func turn(i: int, delta: Quaternion) -> void:
	rig.set_bone_pose_rotation(i,(rest_rot[i]*rest_frame[i].inverse()*delta*rest_frame[i]).normalized())

func pose(id: StringName, angles: Vector3) -> void:
	turn(bones[id],Quaternion.from_euler(angles))

# Times are seconds relative to projectile release. The wrist reaches forward as the
# volley leaves, hangs briefly, then arcs back into the flying pose.
func cast_weights(age: float, lead: float, hold: float) -> Vector2:
	var reach := smoothstep(-.14,.035,age)
	var recover := 1.-smoothstep(hold,hold+.30,age)
	return Vector2(smoothstep(-lead,-.14,age)*(1.-reach),reach*recover)

func aim_arm(a: Arm, hand: Vector3, pole: Vector3, palm: float, curl: float, dt: float) -> void:
	# Analytic two-bone reach in the shoulder's rest frame, preserving the PMX twist chain.
	a.hand = a.hand.lerp(hand,1.-exp(-dt*25.))
	var axis := a.hand.normalized()
	var upper_len := a.upper.length()
	var lower_len := a.lower.length()
	var distance := clampf(a.hand.length(),absf(upper_len-lower_len)+.001,upper_len+lower_len-.003)
	var along := (upper_len*upper_len-lower_len*lower_len+distance*distance)/(2.*distance)
	var elbow_dir := pole.slide(axis).normalized()
	var elbow := axis*along+elbow_dir*sqrt(maxf(0.,upper_len*upper_len-along*along))
	var upper_turn := Quaternion(a.upper.normalized(),elbow.normalized())
	var lower_dir := (axis*distance-elbow).normalized()
	var lower_turn := Quaternion(a.lower.normalized(),upper_turn.inverse()*lower_dir)
	turn(a.shoulder,upper_turn)
	turn(a.elbow,lower_turn)
	turn(a.wrist,Quaternion.from_euler(Vector3(-.14+palm*.22,a.side*palm*.24,-a.side*palm*.35)))
	for i in a.fingers:
		turn(i,Quaternion(Vector3.BACK,-a.side*curl))

func animate(dt: float, velocity: Vector3, acceleration: Vector3, player: Vector3, phase: int, prep: float, pattern: Patterns) -> void:
	clock += dt
	var to_player := player-global_position
	var look := atan2(to_player.x,to_player.z)
	var planar := Vector2(velocity.x,velocity.z).length()
	var heading := atan2(velocity.x,velocity.z)
	var heading_blend := (.76 if phase==0 else .57)*smoothstep(.5,5.,planar)
	var desired_yaw := look+clampf(angle_difference(look,heading),-1.85,1.85)*heading_blend
	var old_yaw := yaw
	yaw = lerp_angle(yaw,desired_yaw,1.-exp(-dt*4.1))
	var yaw_speed := angle_difference(old_yaw,yaw)/maxf(dt,.001)
	var v := velocity.rotated(Vector3.UP,-yaw)
	var a := acceleration.rotated(Vector3.UP,-yaw)
	var climb := clampf(v.y*.19,-1.,1.)
	travel = lerpf(travel,smoothstep(.32,6.,velocity.length()),1.-exp(-dt*5.5))
	if phase>0 and last_phase==0:lift_age = 0.
	lift_age += dt
	last_phase = phase
	# A short compression and wing downstroke carry her from patrolling into flight.
	var push := smoothstep(.08,.25,lift_age)*(1.-smoothstep(.36,.72,lift_age))
	var decel := -acceleration.dot(velocity.normalized())
	drive = lerpf(drive,smoothstep(1.5,9.,-decel),1.-exp(-dt*5.))
	braking = lerpf(braking,smoothstep(.8,9.,decel),1.-exp(-dt*(9. if decel>1. else 3.5)))
	wing_phase = fmod(wing_phase+dt*lerpf(4.1,8.7,clampf(travel*.5+absf(climb)*.5+braking*.4,0.,1.)),TAU)
	var beat := sin(wing_phase)
	var bank := clampf(-.035*a.x-.027*v.x+.064*yaw_speed,-.39,.39)
	var pitch := .07+travel*.36+drive*.15+push*.13-climb*.31-braking*.40
	var goal := Vector2(pitch,bank)
	# Stable substeps allow a little rebound when a fast pass stops.
	var remaining := minf(dt,.16)
	while remaining>.00001:
		var h := minf(.016,remaining)
		rate += ((goal-tilt)*82.-rate*11.2)*h
		tilt += rate*h
		remaining -= h
	rotation = Vector3(tilt.x,yaw,tilt.y)
	gaze = gaze.lerp(Vector2(clampf(-atan2(to_player.y,maxf(1.,Vector2(to_player.x,to_player.z).length())),-.45,.42),clampf(angle_difference(yaw,look),-.75,.75)),1.-exp(-dt*5.5))

	var is_spell := phase>0 and phase%2==0
	aura_level = lerpf(aura_level, 0.25 if phase == 0 else (1.35 if is_spell else 0.85), 1.0 - exp(-dt * 4.5))
	if magic_circle:
		magic_circle.visible = aura_level > 0.05
		magic_mat.set_shader_parameter("clock_time", clock * (1.45 if is_spell else 0.85))
		magic_mat.set_shader_parameter("intensity", aura_level)
		magic_circle.scale = Vector3.ONE * (0.85 + 0.28 * aura_level + 0.10 * sin(clock * 3.4))
	for i in orbit_shards.size():
		var prism := orbit_shards[i]
		prism.visible = phase > 0
		if prism.visible:
			var ang := clock * (2.4 if is_spell else 1.45) + TAU * float(i) / float(orbit_shards.size())
			var rad := 1.75 if is_spell else 1.35
			prism.position = Vector3(cos(ang) * rad, 0.15 + 0.35 * sin(ang * 2.0 + clock), sin(ang) * rad * 0.6 - 0.35)
			prism.rotation = Vector3(clock * 1.4 + i, ang, sin(clock * 2.0 + i) * 0.4)
	var previous := Vector2.ZERO
	var incoming := Vector2.ZERO
	var next_side := 1. if pattern.beat%2==0 else -1.
	var hold := .15 if is_spell else .07
	if phase==4:
		# Spread the first orbs, arrest them at 1.8 s, then break the hold at 3.3 s.
		var time := pattern.clock-prep
		previous = cast_weights(time,.66,.12)
		incoming = cast_weights(time-1.8,.64,.30)+cast_weights(time-3.3,.46,.12)
		if time>7.2:incoming += cast_weights(time-7.9,.65,.12)
	elif phase>0:
		var time_to_next := pattern.clock-pattern.next-prep
		var lead := (.85 if pattern.beat==0 else .39) if is_spell else .32
		previous = cast_weights(pattern.clock-pattern.last_volley,lead,hold)
		incoming = cast_weights(time_to_next,lead,hold)
	var both := previous+incoming
	windup = lerpf(windup,minf(1.,both.x),1.-exp(-dt*21.))
	release = lerpf(release,minf(1.,both.y),1.-exp(-dt*27.))
	var swing := next_side*((incoming.y-previous.y)*.44-(incoming.x-previous.x)*.48)
	if phase==4:swing = windup*.15-release*.10
	chest_turn = lerpf(chest_turn,swing,1.-exp(-dt*15.))
	var effort := clampf(travel * 0.55 + windup * 0.5 + release * 0.65 + braking * 0.35, 0.0, 1.0)
	var idle_w := clampf(1.0 - travel, 0.0, 1.0) if phase == 0 else 0.0
	aster.advance(dt, effort, idle_w, Vector2(gaze.y * 0.22, -gaze.x * 0.22), Vector2.ZERO,
		clampf(windup + release, 0.0, 1.0), 0.35 if phase > 0 else 0.15, 0.55 if phase == 0 else 0.25, 0.0, 1.0)
	motion.advance(dt,idle_w,v,aster.breath_air*2.-1.)
	var hip: int = bones[&"腰"]
	var bob := (.016+.016*travel)*beat-.045*push+aster.breath.chest.y*0.45
	rig.set_bone_pose_position(hip,rig.get_bone_rest(hip).origin+rest_frame[rig.get_bone_parent(hip)].inverse()*Vector3(0,bob,0))
	pose(&"下半身",Vector3(-.045-travel*.09,-chest_turn*.22,tilt.y*-.16))
	pose(&"上半身",Vector3(-.13*windup+.16*release+aster.breath.extension*1.15,.54*chest_turn+aster.rest.chest.y*0.25,.028*sin(clock*2.)-.05*braking))
	pose(&"上半身2",Vector3(.08*release-.025*beat,.42*chest_turn,-.05*tilt.y))
	pose(&"首",Vector3(-tilt.x*.31-.10*windup+aster.neck_euler.x,gaze.y*.33-chest_turn*.22,-tilt.y*.25))
	pose(&"頭",Vector3(gaze.x-tilt.x*.27+.055*release+aster.head_euler.x*0.25,gaze.y*.66-chest_turn*.32+aster.head_euler.y*0.25,-tilt.y*.28+.027*sin(clock*1.73)+.14*motion.lead))
	aster.apply_eyes()
	for limb in arms:
		var side := limb.side
		var prefix := "左" if side>0. else "右"
		var sidebeat := sin(wing_phase+side*.63)
		# Downstroke opens the arms; on a glide the trailing arm and leg tuck in.
		var balance := side*clampf(tilt.y*2.2+sin(clock*1.7)*.28,-1.,1.)
		var base := Vector3(side*(.145+.12*travel+.084*braking+.047*sidebeat),-.29+.10*travel+.065*sidebeat+.09*climb,.095-.19*travel+.072*sin(wing_phase+side)+.10*braking)
		base += Vector3(side*.035*balance,.075*balance-.085*push,.083*balance-.13*drive)
		base.z += side*tilt.y*.24
		# A one-handed wave, then a two-handed balancing stretch.
		if motion.second:
			base = base.lerp(Vector3(side*.32,.05,.11),motion.gesture)
		elif side > 0.:
			base = base.lerp(Vector3(.22+.065*motion.beat,.20,.18),motion.gesture)
		var old_weight := 1. if side==-next_side else (.72 if is_spell else .17)
		var new_weight := 1. if side==next_side else (.72 if is_spell else .17)
		if phase==4 or phase==6:
			old_weight=1.
			new_weight=1.
		var gather := minf(1.,previous.x*old_weight+incoming.x*new_weight)
		var thrust := minf(1.,previous.y*old_weight+incoming.y*new_weight)
		var drawn := Vector3(side*.20,.10 if is_spell else -.03,-.17)
		var reach := Vector3(side*.036,.005,.397)
		if phase==2:
			drawn = Vector3(side*.31,.10,-.10)
			reach = Vector3(-side*.09,-.02,.388)
		elif phase==4:
			drawn = Vector3(side*.35,.12,-.11)
			reach = Vector3(side*.105,.07,.38)
		elif phase==6:
			drawn = Vector3(side*.18,.32,-.045)
			reach = Vector3(side*.06,-.16,.35)
		# Let the strike track Marisa while the hips are still banking away.
		reach = reach.rotated(Vector3.RIGHT,clampf(gaze.x-tilt.x,-.52,.52))
		reach = reach.rotated(Vector3.UP,clampf(gaze.y-chest_turn,-.80,.80))
		var hand := base.lerp(drawn,gather).lerp(reach,thrust)
		aim_arm(limb,hand,Vector3(side*.69,-.76,-.53),thrust-gather*.4,.09+.24*gather-.075*thrust,dt)
		# D bones carry the PMX skin weights. The names without D drive MMD IK controls.
		var tuck := .37+.47*travel+.26*climb+side*.32*sin(clock*2.15)+.26*balance+.22*windup+.18*push
		pose(prefix+"足D",Vector3(-.13-.4*tuck+braking*.22,side*(.06+.10*travel),side*(.11+tilt.y*side*.23)))
		pose(prefix+"ひざD",Vector3(.37+maxf(.02,tuck)*1.06,0.,0.))
		pose(prefix+"足首D",Vector3(.20+travel*.16-tuck*.16,side*.08,0.))
	if phase == 0:
		var relax_w := clampf(0.70 * (1.0 - windup), 0.0, 0.70)
		aster.apply_relaxed_digits(rig, relax_w, relax_w, 0.0)
	cloth = cloth.lerp(Vector2(climb,v.x*.12),1.-exp(-dt*3.6)).limit_length(1.3)
	for id in dress: pose(id,Vector3(.13*travel-.12*cloth.x+.05*beat,0.,cloth.y*.14))
	for id in hair: pose(id,Vector3(.08*travel-.11*cloth.x,0.,cloth.y*.16+.035*sin(wing_phase-.6)))
	bow.rotation.z = -.10*tilt.y+cloth.y*.12+sin(wing_phase-.7)*.048
	_animate_wings(beat,climb)
	_animate_face(dt,phase)

func _animate_wings(beat: float, climb: float) -> void:
	for i in wings.size():
		var s := -1. if i<3 else 1.
		var n := i%3
		var sweep := sin(wing_phase-float(n)*.26)
		var fan := .22*sweep+.21*climb+.30*windup-.18*release+s*tilt.y*.46
		var axis := Vector3(s*(.80+braking*.26),.71-n*.52+fan,-.30-travel*.43+sweep*.34).normalized()
		var w := wings[i]
		w.position = Vector3(s*.23,.35-.10*n,-.17)+axis*(.33+.075*n)
		w.quaternion = Quaternion(Vector3.UP,axis)
		w.scale = Vector3(.70,.49+.06*n,.68)
	wing_material.emission_energy_multiplier = .51+.09*beat+windup*.44+release*.65

func _animate_face(dt: float, phase: int) -> void:
	var smile := .55+.13*sin(clock*1.65) if phase==0 else .33+.07*sin(clock*1.6)
	var focus := .12+.31*travel+.56*windup+.30*release if phase!=0 else .05
	var eyes := .08+windup*.43+braking*.16
	var mouth := .06+windup*.11+release*(.80 if phase%2==0 else .43)
	var target := Vector4(smile*(1.-release*.88),minf(1.,focus),eyes,mouth)
	expression = expression.lerp(target,1.-exp(-dt*13.))
	var blink := 1.-smoothstep(.025,.115,absf(fposmod(clock+1.0,4.8)-.13))
	skin.set_blend_shape_value(blink_shape,blink)
	skin.set_blend_shape_value(smile_shape,expression.x)
	skin.set_blend_shape_value(brow_shape,expression.y)
	skin.set_blend_shape_value(narrow_shape,expression.z*(1.-blink))
	skin.set_blend_shape_value(open_shape,expression.w)
	skin.set_blend_shape_value(wide_shape,.31*release*(1.-blink))
