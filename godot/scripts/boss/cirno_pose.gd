extends Node3D
## Art origin is the chest; the PMX faces local +Z.
const MODEL := preload("res://boss/cirno.glb")
var rig: Skeleton3D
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
var arm := 0.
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
	for m in model.find_children("*","MeshInstance3D",true,false):
		if m.get_blend_shape_count() > 0: skin = m
	for i in rig.get_bone_count():
		var id := rig.get_bone_name(i)
		if "Skirt" in id and "0_0" in id: dress.append(id)
		if str(id).begins_with("髪_") and str(id).ends_with("-01"): hair.append(id)
	wing_material.albedo_color = Color(.35,.72,.92,.70)
	wing_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wing_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	wing_material.emission_enabled = true
	wing_material.emission = Color(.11,.29,.44)
	var mesh := crystal()
	for i in 6:
		var shard := MeshInstance3D.new()
		shard.mesh = mesh
		shard.material_override = wing_material
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shard)
		wings.append(shard)
	var bow_mat := StandardMaterial3D.new()
	bow_mat.albedo_color = Color("#326fa8")
	bow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	add_child(bow)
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

func pose(id: StringName, angles: Vector3) -> void:
	var i := rig.find_bone(id)
	if i < 0:return
	var rest := rig.get_bone_global_rest(i).basis.orthonormalized().get_rotation_quaternion()
	var turn := Quaternion.from_euler(angles)
	rig.set_bone_pose_rotation(i,rig.get_bone_rest(i).basis.get_rotation_quaternion()*rest.inverse()*turn*rest)

func animate(dt: float, velocity: Vector3, acceleration: Vector3, player: Vector3, cast: float, attack: float, freeze: float) -> void:
	clock += dt
	var to := player-global_position
	var angle := atan2(to.x,to.z)
	yaw = lerp_angle(yaw,angle,1.-exp(-dt*3.2))
	var local_v := velocity.rotated(Vector3.UP,-yaw)
	var local_a := acceleration.rotated(Vector3.UP,-yaw)
	var goal := Vector2(clampf(local_v.z*.019-local_v.y*.04,-.34,.36),clampf(-local_a.x*.047,-.38,.38))
	for sub in ceili(dt/.022):
		var h := minf(.022,dt-sub*.022)
		rate += ((goal-tilt)*72.-rate*10.8)*h
		tilt += rate*h
	rotation = Vector3(tilt.x,yaw,tilt.y)
	cloth = cloth.lerp(Vector2(local_v.y,local_v.x)*.028,1.-exp(-dt*3.))
	gaze = gaze.lerp(Vector2(clampf(-atan2(to.y,maxf(1.,Vector2(to.x,to.z).length())),-.45,.42),clampf(angle_difference(yaw,angle),-.5,.5)),1.-exp(-dt*5.))
	pose(&"頭",Vector3(gaze.x-cast*.18,gaze.y,0))
	arm = lerpf(arm, maxf(cast,freeze),1.-exp(-dt*11.))
	for side in 2:
		var sign_x := -1. if side==0 else 1.
		var prefix := "左" if side==0 else "右"
		pose(prefix+"腕",Vector3(-.15-attack*.67*side,0.,sign_x*(.73-arm*.93-local_v.y*.017)))
		pose(prefix+"ひじ",Vector3(-.20-attack*.29*side,0.,0.))
		pose(prefix+"足",Vector3(-.07-local_v.z*.016,0.,sign_x*.05))
		pose(prefix+"ひざ",Vector3(.18+absf(local_v.z)*.024,0.,0.))
	for id in dress: pose(id,Vector3(-cloth.x+sin(clock*2.2)*.045,0.,cloth.y*.5))
	for id in hair: pose(id,Vector3(-cloth.x*.65,0.,cloth.y*.55+sin(clock*2.4)*.037))
	bow.rotation.z = cloth.y*.6+sin(clock*2.)*.045
	if skin: skin.set_blend_shape_value(0,clampf(1.-absf(fposmod(clock,4.8)-.12)/.12,0.,1.))
	for i in 6:
		var s := -1. if i<3 else 1.
		var n := i%3
		var wave := sin(clock*(2.8+minf(velocity.length()*.095,1.4))+n*.55)
		var axis := Vector3(s*(.62+.12*n),.64-n*.48,-.26-wave*.18).normalized()
		var w := wings[i]
		w.position = Vector3(s*.23,.35-.10*n,-.17)+axis*(.33+.075*n)
		w.quaternion = Quaternion(Vector3.UP,axis)
		w.scale = Vector3(.70,.49+.06*n,.68)
	wing_material.emission_energy_multiplier = .48+.12*sin(clock*2.4)+arm*.8
