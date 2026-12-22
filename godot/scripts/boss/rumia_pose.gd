extends Node3D

const MODEL := preload("res://boss/rumia/moto_rumia.glb")
const CastMotion = preload("res://scripts/boss/cast_motion.gd")
var motion: CastMotion
const AsterActor = preload("res://scripts/player/aster_actor.gd")
var figure: Node3D
var aster := AsterActor.new()
var blink_index := -1
var focus_index := -1
var voice_index := -1
var rig: Skeleton3D
var joints: Dictionary = {}
var local_rest: Array[Quaternion] = []
var world_rest: Array[Quaternion] = []
var face: MeshInstance3D
var smile_index := -1
var smile := 0.
var body := Node3D.new()
var tilt := Vector3.ZERO
var spring := Vector3.ZERO
var drag_pose := Vector3.ZERO
var age := 0.
var cast := 0.
var thrust := 0.
var casting_side := 0.
var talk := 0.
var lakeside := 0.
var focus := 0.
var magic_circle: MeshInstance3D
var magic_mat: ShaderMaterial
var dark_orbs: Array[MeshInstance3D] = []
var battle_glow := 0.0
var pounce_pose := 0.0

func _ready() -> void:
	add_child(body)
	set_figure(MODEL.instantiate() as Node3D)
	var dust := CPUParticles3D.new()
	dust.amount=22
	dust.lifetime=1.9
	dust.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius=1.15
	dust.gravity=Vector3(0,.28,0)
	dust.scale_amount_min=.14
	dust.scale_amount_max=.34
	var quad := QuadMesh.new()
	quad.material=preload("res://boss/rumia/aura.tres")
	dust.mesh=quad
	add_child(dust)
	# Gorgeous rotating crimson-violet twilight magic circle + orbiting shadow orbs
	magic_circle = MeshInstance3D.new()
	var circle_quad := QuadMesh.new()
	circle_quad.size = Vector2(5.6, 5.6)
	magic_circle.mesh = circle_quad
	magic_mat = ShaderMaterial.new()
	magic_mat.shader = preload("res://shaders/boss/boss_magic_circle.gdshader")
	magic_mat.set_shader_parameter("primary_color", Color(0.76, 0.22, 0.96))
	magic_mat.set_shader_parameter("accent_color", Color(1.0, 0.34, 0.46))
	magic_mat.set_shader_parameter("petals", 8.0)
	magic_circle.material_override = magic_mat
	magic_circle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	magic_circle.position = Vector3(0.0, 0.15, -0.7)
	add_child(magic_circle)
	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = 0.22
	orb_mesh.height = 0.44
	orb_mesh.radial_segments = 10
	orb_mesh.rings = 6
	var orb_mat := StandardMaterial3D.new()
	orb_mat.albedo_color = Color("#1d092b")
	orb_mat.emission_enabled = true
	orb_mat.emission = Color(0.88, 0.20, 0.56)
	orb_mat.emission_energy_multiplier = 2.0
	for i in 4:
		var orb := MeshInstance3D.new()
		orb.mesh = orb_mesh
		orb.material_override = orb_mat
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(orb)
		dark_orbs.append(orb)

func set_figure(model: Node3D) -> void:
	if figure:
		body.remove_child(figure)
		figure.queue_free()
	face=null
	smile_index=-1
	blink_index=-1
	focus_index=-1
	voice_index=-1
	joints.clear()
	local_rest.clear()
	world_rest.clear()
	figure=model
	body.add_child(figure)
	for part in figure.find_children("*","MeshInstance3D",true,false):
		var candidate:=part as MeshInstance3D
		var index:=candidate.find_blend_shape_by_name("LakeSmile")
		if index>=0:
			face=candidate
			smile_index=index
			blink_index=candidate.find_blend_shape_by_name("Blink")
			focus_index=candidate.find_blend_shape_by_name("Focus")
			voice_index=candidate.find_blend_shape_by_name("Voice")
			break
	figure.position.y = -.82
	rig = figure.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	for i in rig.get_bone_count():
		joints[rig.get_bone_name(i)]=i
		local_rest.append(rig.get_bone_rest(i).basis.get_rotation_quaternion())
		world_rest.append(rig.get_bone_global_rest(i).basis.get_rotation_quaternion())
	aster.reset(3.1)
	motion = CastMotion.new()
	motion.bind(figure, rig, CastMotion.Role.RUMIA)

func bone(key: String, euler: Vector3) -> void:
	var id := int(joints.get(key,-1))
	if id<0:return
	var rest := world_rest[id]
	var local := local_rest[id]
	rig.set_bone_pose_rotation(id,local*rest.inverse()*Quaternion.from_euler(euler)*rest)

# Aim the upper arm and then the forearm in model space using each rig's
# actual rest directions. The forearm follows the posed shoulder and elbow.
func aim_limb(joint_name: String, next_name: String, direction: Vector3) -> void:
	var joint := int(joints.get(joint_name,-1))
	var next_joint := int(joints.get(next_name,-1))
	if joint<0 or next_joint<0 or rig.get_bone_parent(next_joint)!=joint:
		return
	var parent := rig.get_bone_parent(joint)
	if parent<0:return
	var parent_rotation := rig.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	var rest_rotation := local_rest[joint]
	var outgoing := rest_rotation*rig.get_bone_rest(next_joint).origin.normalized()
	var desired := parent_rotation.inverse()*direction.normalized()
	rig.set_bone_pose_rotation(joint,Quaternion(outgoing,desired)*rest_rotation)

func animate(dt: float, speed: Vector3, accel: Vector3, look_at_point: Vector3,
		charge: float, release: float, attack_side: float, at_lake: bool, speaking: bool, pounce: float = 0.0) -> void:
	age+=dt
	lakeside=lerpf(lakeside,float(at_lake),1.-exp(-dt*5.))
	pounce_pose=lerpf(pounce_pose, clampf(pounce, 0.0, 1.0), 1.0 - exp(-dt * 8.5))
	battle_glow=lerpf(battle_glow, 0.0 if at_lake else (1.25 if (charge > 0.1 or release > 0.1) else 0.72), 1.0 - exp(-dt * 4.5))
	if magic_circle:
		magic_circle.visible = battle_glow > 0.04
		if magic_circle.visible:
			magic_mat.set_shader_parameter("clock_time", age * (1.5 if charge > 0.1 else 0.9))
			magic_mat.set_shader_parameter("intensity", battle_glow)
			var s := 0.85 + 0.25 * battle_glow + 0.14 * sin(age * 3.8)
			magic_circle.scale = Vector3.ONE * s
	for i in dark_orbs.size():
		var orb := dark_orbs[i]
		orb.visible = battle_glow > 0.05
		if orb.visible:
			var a := age * 2.1 + TAU * float(i) / float(dark_orbs.size())
			var rad := 1.45 + 0.35 * cast
			orb.position = Vector3(cos(a) * rad, 0.2 + 0.35 * sin(a * 2.0), sin(a) * rad * 0.65 - 0.3)
			orb.scale = Vector3.ONE * (0.75 + 0.35 * battle_glow)
	talk=lerpf(talk,float(speaking),1.-exp(-dt*9.))
	cast=lerpf(cast,charge,1.-exp(-dt*9.))
	thrust=lerpf(thrust,release,1.-exp(-dt*16.))
	casting_side=lerpf(casting_side,attack_side,1.-exp(-dt*12.))
	focus=lerpf(focus,maxf(cast,.7*thrust),1.-exp(-dt*8.))
	expression()
	var look := look_at_point-global_position
	var turn := 0.
	if look.length_squared()>.001:
		var yaw:=atan2(look.x,look.z)
		turn=angle_difference(rotation.y,yaw)
		rotation.y=lerp_angle(rotation.y,yaw,1.-exp(-dt*4.))
	var local_speed := speed*global_basis
	var local_accel := accel*global_basis
	var pitch := clampf(local_speed.z*.037-local_speed.y*.064 + pounce_pose * 0.48,-.31,.65)
	var bank := clampf(turn*-1.22-local_accel.x*.022-local_speed.x*.016,-.37,.37)
	var goal := Vector3((pitch+.10*thrust-.13*cast)*(1.-lakeside),0.,bank*(1.-lakeside))
	var ticks:=maxi(1,ceili(dt/.01667))
	var step:=dt/ticks
	for i in ticks:
		spring+=(goal-tilt)*78.*step
		spring*=exp(-step*11.)
		tilt+=spring*step
	drag_pose=drag_pose.lerp(tilt,1.-exp(-dt*3.4))
	body.rotation=tilt
	var nod:=clampf(-atan2(look.y,maxf(.65,Vector2(look.x,look.z).length())),-.26,.26)
	var effort := clampf(speed.length() / 14.0 + cast * 0.5 + thrust * 0.6 + pounce_pose * 0.7, 0.0, 1.0)
	var idle_w := clampf(lakeside * (1.0 - cast) * (1.0 - thrust), 0.0, 1.0)
	aster.advance(dt, effort, idle_w, Vector2(clampf(turn * 0.35, -0.2, 0.2), clampf(nod * 0.3, -0.15, 0.15)),
		Vector2.ZERO, focus, talk * 0.45, smile, 0.0, 1.0)
	motion.advance(dt,idle_w,local_speed,aster.breath_air*2.-1.)
	var curious := motion.lead * (-1. if motion.second else 1.)
	body.position.y=lerpf(.043,.024,lakeside)*sin(age*2.1)+.045*cast+aster.hip_shift.y*0.6
	var breath:=(aster.breath_air - 0.5) * 2.0
	bone("上半身",Vector3(.028*breath+.09*thrust-.10*cast+aster.chest_euler.x*0.55,.17*thrust*casting_side+aster.chest_euler.y*0.55,tilt.z*-.21+aster.chest_euler.z*0.45))
	bone("首",aster.neck_euler)
	bone("頭",Vector3(nod*.62-tilt.x*.45-.14*cast+.035*talk*sin(age*8.8)+aster.head_euler.x*0.50,
		.05*sin(age*.81)+clampf(turn*.32,-.25,.25)+aster.head_euler.y*0.50,.09+.15*curious+.032*breath-tilt.z*.38+aster.head_euler.z*0.45))
	for sign: float in [-1.,1.]:
		var side: String="左" if sign>0. else "右"
		var push:=thrust*(.67+.33*sign*casting_side)
		var sway:=.085*sin(age*2.75+sign*.8)
		var lift:=clampf(local_speed.y*.039,-.18,.18)
		var upper:=Vector3(sign*.82,-.46+sway+lift,-.17).lerp(Vector3(sign*.26,-.94,.11),lakeside)
		var lower:=Vector3(sign*.75,-.36+sway+lift,-.34).lerp(Vector3(sign*.10,-.90,.39),lakeside)
		# Open her palms to balance by the water, or lift one hand as she talks.
		if motion.second:
			upper = upper.lerp(Vector3(sign*.86,-.23,.10), motion.gesture)
			lower = lower.lerp(Vector3(sign*.64,.08,.46), motion.follow)
		elif sign < 0.:
			upper = upper.lerp(Vector3(-.4,-.66,.39), motion.gesture)
			lower = lower.lerp(Vector3(.44,.69,.52),motion.follow)
		upper=upper.lerp(Vector3(sign*.77,.12,-.43),cast).lerp(Vector3(sign*.29,-.05,.96),push)
		lower=lower.lerp(Vector3(sign*.22,.70,.58),cast).lerp(Vector3(-sign*.12,.03,1.),push)
		bone(side+"肩",Vector3(-cast*.055,0.,sign*(cast*.082+push*.054+aster.breath.collar.y*6.0)))
		aim_limb(side+"腕",side+"ひじ",upper)
		aim_limb(side+"ひじ",side+"手首",lower)
		bone(side+"手首",Vector3(.08*sin(age*3.+sign),sign*(.07+.10*cast),-sign*(.16+.07*breath+.18*push)))
		bone(side+"人指１",Vector3(.04,0.,sign*(.17-.14*push+.03*aster.breath_follow)))
		bone(side+"中指１",Vector3(.04,0.,sign*(.22-.15*push+.04*aster.breath_follow)))
		var tuck:=lerpf(.19,.014,lakeside)+sign*.11*sin(age*2.05)+.15*cast
		bone(side+"足",Vector3(tuck+local_speed.z*.024,0.,sign*(.026+.041*thrust)))
		bone(side+"ひざ",Vector3(-tuck*.94-.10*(1.-lakeside),0.,0.))
		bone(side+"足首",Vector3(tuck*.43,0.,0.))
	for key: String in ["頭リボン元","頭リボンＡ","頭リボンＢ","前髪Ａ","前髪Ｂ","前髪Ｃ","前髪Ｄ","前髪Ｅ"]:
		bone(key,Vector3(drag_pose.x*.46+.05*sin(age*3.2),.09*thrust*casting_side,-drag_pose.z*.61+.066*sin(age*3.76)))
	for row: int in [0,6,12]:
		for sector in range(0,24,3):
			var wave:=sin(age*3.0+sector*.37-row*.15)*(.021+.003*row)*(.45+.55*(1.-lakeside))
			bone("fs%d_%d" % [row,sector],Vector3(-drag_pose.x*.21+wave,.014*sin(age*2.3+sector),-drag_pose.z*.18))

func expression() -> void:
	if not face:
		return
	smile=clampf(.16+.70*lakeside+.14*talk-.37*focus,0.,1.)
	face.set_blend_shape_value(smile_index,smile)
	if blink_index>=0:
		var eyelid:=maxf(0.,1.-absf(fposmod(age+2.7,4.65)-.093)/.093)
		face.set_blend_shape_value(blink_index,smoothstep(0.,1.,eyelid)*(1.-.25*smile))
	if focus_index>=0:face.set_blend_shape_value(focus_index,.74*focus)
	if voice_index>=0:face.set_blend_shape_value(voice_index,talk*(.17+.16*absf(sin(age*13.))))
