extends Node3D
## 3D NPR (三渲二) Aya Shameimaru figure, black crow wings, props,
## GPU-animated 3-crow flock, wind circle & damped-spring combat animation.

const MODEL := preload("res://boss/aya/aya.glb")
const CROW_SHADER := preload("res://shaders/boss/aya_crows.gdshader")
const CIRCLE_SHADER := preload("res://shaders/boss/boss_magic_circle.gdshader")
const CastMotion = preload("res://scripts/boss/cast_motion.gd")
var motion: CastMotion
const AsterActor = preload("res://scripts/player/aster_actor.gd")

const MAX_BANK_RAD := 0.384 # ±22° crisp lateral strafe roll

var body := Node3D.new()
var figure: Node3D
var rig: Skeleton3D
var aster := AsterActor.new()
var joints: Dictionary = {}
var local_rest: Array[Quaternion] = []
var world_rest: Array[Quaternion] = []

var hair_bones: Array[String] = []
var ribbon_bones: Array[String] = []
var dress_bones: Array[String] = []

var face_mesh: MeshInstance3D
var brow_mesh: MeshInstance3D
var _shapes: Dictionary = {}

# Procedural NPR wings & camera prop attached to Skeleton3D
var wing_mount: BoneAttachment3D
var wing_left: Node3D
var wing_right: Node3D
var camera_mount: BoneAttachment3D
var camera_prop: Node3D
var lens_flash: MeshInstance3D
var lens_flash_mat: StandardMaterial3D

# VFX: back wind magic circle, expanding gale ring, drifting maple leaves, 3-crow flock
var magic_circle: MeshInstance3D
var magic_mat: ShaderMaterial
var wind_ring: MeshInstance3D
var wind_ring_mat: StandardMaterial3D
var maple_particles: CPUParticles3D
var crow_flock: MultiMeshInstance3D
var crow_mm: MultiMesh

# Damped spring & secondary motion state
var age := 0.0
var tilt := Vector3.ZERO
var spring := Vector3.ZERO
var drag_pose := Vector3.ZERO
var cast := 0.0
var thrust := 0.0
var casting_side := 0.0
var battle_glow := 0.0
var blink_val := 0.0
var _blink_timer := 2.4

# 3-stage transition timelines
var slash_age := -1.0
var slash_side := 1.0
var spell_age := -1.0
var cam_snap_age := -1.0
var _flash_alpha := 0.0

func _ready() -> void:
	add_child(body)
	_build_figure()
	_build_magic_circle()
	_build_wind_ring()
	_build_maple_leaves()
	_build_crow_flock()

func _build_figure() -> void:
	figure = MODEL.instantiate() as Node3D
	if figure == null:
		return
	figure.position.y = -0.82
	body.add_child(figure)

	var skels := figure.find_children("*", "Skeleton3D", true, false)
	if not skels.is_empty():
		rig = skels[0] as Skeleton3D
		for i in rig.get_bone_count():
			var bname: String = rig.get_bone_name(i)
			joints[bname] = i
			local_rest.append(rig.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion())
			world_rest.append(rig.get_bone_global_rest(i).basis.orthonormalized().get_rotation_quaternion())
			if bname.begins_with("hair"):
				hair_bones.append(bname)
			elif bname.begins_with("Ribon"):
				ribbon_bones.append(bname)
			elif bname.begins_with("Dress"):
				dress_bones.append(bname)
		aster.reset(1.7)
		aster.bind_hand(rig, 1.0, "hand.L", AsterActor.AYA_LEFT_DIGITS)
		aster.bind_hand(rig, -1.0, "hand.R", AsterActor.AYA_RIGHT_DIGITS)
		aster.bind_eyes(rig, "head", ["eye.L", "eye.R"])

	# Apply clean NPR Toon shading & identify facial blend-shape meshes
	for node in figure.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		if mi.find_blend_shape_by_name("Smile") >= 0 and mi.find_blend_shape_by_name("Eye.Close.L") >= 0:
			face_mesh = mi
		if mi.find_blend_shape_by_name("Eyebrow.Angry.L") >= 0:
			brow_mesh = mi
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			if mat is StandardMaterial3D:
				var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				var mname := sm.resource_name.to_lower()
				if "outline" in mname:
					sm.cull_mode = BaseMaterial3D.CULL_FRONT
					sm.albedo_color = Color(0.08, 0.05, 0.06, 1.0)
					sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				else:
					sm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
					sm.specular_mode = BaseMaterial3D.SPECULAR_TOON
					sm.roughness = 0.84
					sm.metallic = 0.0
					sm.rim_enabled = true
					sm.rim = 0.14
					sm.rim_tint = 0.45
				mi.set_surface_override_material(s, sm)

	if face_mesh:
		for k in ["Eye.Close.L", "Eye.Close.R", "Eye.Close.Smile.L", "Eye.Close.Smile.R", "Smile", "AAA", "Eye.Big.L", "Eye.Big.R"]:
			_shapes["face:" + k] = face_mesh.find_blend_shape_by_name(k)
	if brow_mesh:
		for k in ["Eye.Close.L", "Eye.Close.R", "Eyebrow.Angry.L", "Eyebrow.Angry.R", "Eyebrow.UP.L", "Eyebrow.UP.R", "Eyebrow.Sad.L", "Eyebrow.Sad.R"]:
			_shapes["brow:" + k] = brow_mesh.find_blend_shape_by_name(k)

	_attach_crow_wings()
	_attach_retro_camera()
	motion = CastMotion.new()
	motion.bind(figure, rig, CastMotion.Role.AYA)

func _attach_crow_wings() -> void:
	if rig == null:
		return
	var spine_name := "ribs" if joints.has("ribs") else ("spine" if joints.has("spine") else "")
	if spine_name.is_empty():
		return
	wing_mount = BoneAttachment3D.new()
	wing_mount.bone_name = spine_name
	rig.add_child(wing_mount)

	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color("#181920")
	wmat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	wmat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	wmat.roughness = 0.65
	wmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	wmat.rim_enabled = true
	wmat.rim = 0.42
	wmat.rim_tint = 0.35

	wing_left = _build_wing_node(1.0, wmat)
	wing_left.position = Vector3(-0.07, 0.14, -0.10)
	wing_mount.add_child(wing_left)

	wing_right = _build_wing_node(-1.0, wmat)
	wing_right.position = Vector3(0.07, 0.14, -0.10)
	wing_mount.add_child(wing_right)

func _build_wing_node(side: float, mat: Material) -> Node3D:
	# side = +1 (-X/+X mirror in skeleton space)
	var pivot := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Layered stylized raven feathers sweeping outward & downward
	var feathers := [
		[Vector3(0.0, 0.04, 0.0), Vector3(-0.46 * side, 0.32, -0.12), Vector3(-0.84 * side, 0.18, -0.22), 0.13],
		[Vector3(-0.04 * side, 0.01, 0.0), Vector3(-0.42 * side, 0.18, -0.14), Vector3(-0.76 * side, -0.04, -0.24), 0.12],
		[Vector3(-0.05 * side, -0.02, 0.0), Vector3(-0.36 * side, 0.04, -0.14), Vector3(-0.62 * side, -0.24, -0.22), 0.11],
		[Vector3(-0.04 * side, -0.04, 0.0), Vector3(-0.26 * side, -0.10, -0.13), Vector3(-0.44 * side, -0.38, -0.19), 0.095],
		[Vector3(-0.02 * side, -0.06, 0.0), Vector3(-0.16 * side, -0.18, -0.10), Vector3(-0.26 * side, -0.44, -0.15), 0.08],
	]
	for f: Array in feathers:
		var p0: Vector3 = f[0]
		var p1: Vector3 = f[1]
		var p2: Vector3 = f[2]
		var w: float = float(f[3])
		var a := p0 + Vector3(0.0, w * 0.45, 0.02)
		var b := p0 - Vector3(0.0, w * 0.45, -0.01)
		var c := p1 + Vector3(0.0, w * 0.65, 0.03)
		var d := p1 - Vector3(0.0, w * 0.55, -0.02)
		var tip := p2
		for v: Vector3 in [a, c, d, a, d, b, c, tip, d]:
			st.set_smooth_group(-1)
			st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(mi)
	return pivot

func _attach_retro_camera() -> void:
	if rig == null:
		return
	var hip_name := "hips" if joints.has("hips") else ("torso" if joints.has("torso") else "")
	if hip_name.is_empty():
		return
	camera_mount = BoneAttachment3D.new()
	camera_mount.bone_name = hip_name
	rig.add_child(camera_mount)

	camera_prop = Node3D.new()
	camera_prop.position = Vector3(0.20, -0.05, 0.12)
	camera_prop.rotation = Vector3(0.15, 0.35, -0.22)
	camera_mount.add_child(camera_prop)

	preload("res://scripts/player/tengu_camera.gd").decorate(camera_prop)
	lens_flash = MeshInstance3D.new()
	var fq := QuadMesh.new()
	fq.size = Vector2(0.55, 0.55)
	lens_flash.mesh = fq
	lens_flash.position = Vector3(0.0, 0.01, 0.08)
	lens_flash_mat = StandardMaterial3D.new()
	lens_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lens_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lens_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	lens_flash_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	lens_flash_mat.albedo_color = Color(1.0, 0.98, 0.90, 0.0)
	lens_flash.material_override = lens_flash_mat
	lens_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lens_flash.hide()
	camera_prop.add_child(lens_flash)

func _build_magic_circle() -> void:
	magic_circle = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.6, 3.6)
	magic_circle.mesh = q
	magic_mat = ShaderMaterial.new()
	magic_mat.shader = CIRCLE_SHADER
	magic_mat.set_shader_parameter("primary_color", Color(1.0, 0.36, 0.24))
	magic_mat.set_shader_parameter("accent_color", Color(0.55, 0.96, 1.0))
	magic_mat.set_shader_parameter("petals", 8.0)
	magic_circle.material_override = magic_mat
	magic_circle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	magic_circle.position = Vector3(0.0, 0.08, -0.75)
	add_child(magic_circle)

func _build_wind_ring() -> void:
	wind_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.96
	tm.outer_radius = 1.00
	tm.rings = 40
	tm.ring_segments = 6
	wind_ring.mesh = tm
	wind_ring_mat = StandardMaterial3D.new()
	wind_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wind_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wind_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	wind_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	wind_ring_mat.albedo_color = Color(0.55, 0.94, 1.0, 0.0)
	wind_ring.material_override = wind_ring_mat
	wind_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wind_ring.hide()
	add_child(wind_ring)

func _build_maple_leaf_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3(0.0, 0.0, 0.0)
	var lobes := [
		Vector3(0.0, 0.065, 0.0), Vector3(0.048, 0.032, 0.008), Vector3(0.056, -0.014, -0.006),
		Vector3(0.018, -0.048, 0.0), Vector3(-0.018, -0.048, 0.0), Vector3(-0.056, -0.014, -0.006),
		Vector3(-0.048, 0.032, 0.008),
	]
	for i in lobes.size():
		var a: Vector3 = lobes[i]
		var b: Vector3 = (lobes[i] + lobes[(i + 1) % lobes.size()]) * 0.42
		var c: Vector3 = lobes[(i + 1) % lobes.size()]
		for tri: Array in [[center, a, b], [center, b, c]]:
			for idx in 3:
				st.set_color(Color("#f04018") if idx > 0 else Color("#ff9a2e"))
				st.set_smooth_group(-1)
				st.add_vertex(tri[idx] as Vector3)
	st.generate_normals()
	return st.commit()

func _build_maple_leaves() -> void:
	maple_particles = CPUParticles3D.new()
	maple_particles.amount = 14
	maple_particles.lifetime = 2.4
	maple_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	maple_particles.emission_sphere_radius = 1.45
	maple_particles.direction = Vector3(0.25, 0.25, 0.0)
	maple_particles.spread = 120.0
	maple_particles.gravity = Vector3(0.0, -0.28, 0.0)
	maple_particles.initial_velocity_min = 0.35
	maple_particles.initial_velocity_max = 0.95
	maple_particles.angular_velocity_min = -180.0
	maple_particles.angular_velocity_max = 180.0
	maple_particles.scale_amount_min = 0.75
	maple_particles.scale_amount_max = 1.35
	var leaf_mesh := _build_maple_leaf_mesh()
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.vertex_color_use_as_albedo = true
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	lm.albedo_color = Color(1.0, 1.0, 1.0, 0.92)
	leaf_mesh.surface_set_material(0, lm)
	maple_particles.mesh = leaf_mesh
	maple_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(maple_particles)

func _build_crow_flock() -> void:
	crow_flock = MultiMeshInstance3D.new()
	crow_mm = MultiMesh.new()
	crow_mm.transform_format = MultiMesh.TRANSFORM_3D
	crow_mm.use_colors = true
	crow_mm.use_custom_data = true
	crow_mm.mesh = _build_crow_mesh()
	crow_mm.instance_count = 3
	crow_flock.multimesh = crow_mm
	var mat := ShaderMaterial.new()
	mat.shader = CROW_SHADER
	crow_flock.material_override = mat
	crow_flock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(crow_flock)

func _build_crow_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Fuller raven head, torso & fanned tail (COLOR.g = 0 -> rigid)
	var nose := Vector3(0.0, 0.02, 0.28)
	var crown := Vector3(0.0, 0.07, 0.12)
	var torso_l := Vector3(-0.07, 0.0, 0.04)
	var torso_r := Vector3(0.07, 0.0, 0.04)
	var keel := Vector3(0.0, -0.05, 0.02)
	var rump := Vector3(0.0, 0.04, -0.15)
	var tail_l := Vector3(-0.10, 0.01, -0.36)
	var tail_r := Vector3(0.10, 0.01, -0.36)
	var body_tris := [
		nose, torso_l, crown,
		nose, crown, torso_r,
		nose, keel, torso_l,
		nose, torso_r, keel,
		crown, torso_l, rump,
		crown, rump, torso_r,
		keel, rump, torso_l,
		keel, torso_r, rump,
		rump, tail_l, tail_r,
	]
	for v: Vector3 in body_tris:
		st.set_color(Color(1.0, 0.0, 1.0, 1.0))
		st.set_smooth_group(-1)
		st.add_vertex(v)
	# Swept crow wings (COLOR.g = root 0.15 -> tip 1.0 driven by shader vertex wave)
	for s in [-1.0, 1.0]:
		var w0 := Vector3(0.05 * s, 0.03, 0.09)
		var w1 := Vector3(0.05 * s, 0.01, -0.08)
		var wm0 := Vector3(0.28 * s, 0.05, 0.11)
		var wm1 := Vector3(0.25 * s, 0.02, -0.11)
		var wt := Vector3(0.52 * s, 0.02, -0.10)
		var pts := [
			[w0, 0.15], [wm0, 0.55], [wm1, 0.55],
			[w0, 0.15], [wm1, 0.55], [w1, 0.15],
			[wm0, 0.55], [wt, 1.0], [wm1, 0.55],
		]
		for pair: Array in pts:
			st.set_color(Color(1.0, float(pair[1]), 1.0, 1.0))
			st.set_smooth_group(-1)
			st.add_vertex(pair[0] as Vector3)
	st.generate_normals()
	return st.commit()

func set_low_detail(is_low: bool) -> void:
	if is_instance_valid(maple_particles):
		maple_particles.amount = 7 if is_low else 14

func trigger_fan_slash(side := 1.0) -> void:
	slash_age = 0.0
	slash_side = side

func trigger_spell_cast() -> void:
	spell_age = 0.0

func trigger_camera_snap() -> void:
	cam_snap_age = 0.0

func _ease_in_out(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

func _bone(key: String, euler: Vector3) -> void:
	var id := int(joints.get(key, -1))
	if id < 0:
		return
	var rest := world_rest[id]
	var local := local_rest[id]
	rig.set_bone_pose_rotation(id, local * rest.inverse() * Quaternion.from_euler(euler) * rest)

func _aim_limb(joint_name: String, next_name: String, direction: Vector3) -> void:
	var joint := int(joints.get(joint_name, -1))
	var next_joint := int(joints.get(next_name, -1))
	if joint < 0 or next_joint < 0 or rig.get_bone_parent(next_joint) != joint:
		return
	var parent := rig.get_bone_parent(joint)
	if parent < 0:
		return
	var parent_rotation := rig.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	var rest_rotation := local_rest[joint]
	var outgoing := rest_rotation * rig.get_bone_rest(next_joint).origin.normalized()
	var desired := parent_rotation.inverse() * direction.normalized()
	rig.set_bone_pose_rotation(joint, Quaternion(outgoing, desired) * rest_rotation)

func _set_shape(mesh: MeshInstance3D, prefix: String, key: String, val: float) -> void:
	if mesh == null:
		return
	var idx := int(_shapes.get(prefix + ":" + key, -1))
	if idx >= 0:
		mesh.set_blend_shape_value(idx, clampf(val, 0.0, 1.0))

func animate(dt: float, speed: Vector3, accel: Vector3, look_at_point: Vector3,
		charge: float, release: float, attack_side: float, battle_mode: bool) -> void:
	age += dt
	cast = lerpf(cast, charge, 1.0 - exp(-dt * 9.0))
	thrust = lerpf(thrust, release, 1.0 - exp(-dt * 14.0))
	casting_side = lerpf(casting_side, attack_side, 1.0 - exp(-dt * 11.0))
	battle_glow = lerpf(battle_glow, 1.25 if (charge > 0.1 or release > 0.1) else (0.78 if battle_mode else 0.34), 1.0 - exp(-dt * 4.5))

	# Advance 3-stage transition timers
	if slash_age >= 0.0:
		slash_age += dt
		if slash_age >= 0.82:
			slash_age = -1.0
	if spell_age >= 0.0:
		spell_age += dt
		if spell_age >= 1.22:
			spell_age = -1.0
	if cam_snap_age >= 0.0:
		cam_snap_age += dt
		if cam_snap_age >= 0.78:
			cam_snap_age = -1.0

	# Turn smoothly toward look target (+Z facing)
	var look := look_at_point - global_position
	var turn := 0.0
	if look.length_squared() > 0.001:
		var yaw := atan2(look.x, look.z)
		turn = angle_difference(rotation.y, yaw)
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-dt * 4.5))

	# Damped spring body pose blending (pitch + ±22° lateral bank + rebound)
	var local_speed := speed * global_basis
	var local_accel := accel * global_basis
	var pitch := clampf(local_speed.z * 0.036 - local_speed.y * 0.058, -0.32, 0.52)
	var bank := clampf(turn * -1.15 - local_accel.x * 0.020 - local_speed.x * 0.022, -MAX_BANK_RAD, MAX_BANK_RAD)
	var goal := Vector3(pitch + 0.12 * thrust - 0.14 * cast, 0.0, bank)
	var ticks := maxi(1, ceili(dt / 0.01667))
	var step := dt / float(ticks)
	for _i in ticks:
		spring += (goal - tilt) * 78.0 * step
		spring *= exp(-step * 11.0)
		tilt += spring * step
	drag_pose = drag_pose.lerp(tilt, 1.0 - exp(-dt * 3.2))
	body.rotation = tilt
	body.position.y = 0.055 * sin(age * 2.2) + 0.04 * cast

	# Compute 3-stage fan slash weight (windup -> slash -> settle)
	var slash_w := 0.0
	var slash_twist := 0.0
	if slash_age >= 0.0:
		if slash_age < 0.28:
			var p := _ease_in_out(slash_age / 0.28)
			slash_w = -0.65 * p
			slash_twist = -0.35 * p * slash_side
		elif slash_age < 0.48:
			var p := _ease_in_out((slash_age - 0.28) / 0.20)
			slash_w = lerpf(-0.65, 1.10, p)
			slash_twist = lerpf(-0.35, 0.45, p) * slash_side
		else:
			var p := _ease_in_out((slash_age - 0.48) / 0.34)
			slash_w = lerpf(1.10, 0.0, p)
			slash_twist = lerpf(0.45, 0.0, p) * slash_side

	# Compute 3-stage spell cast weight (tuck -> spread & raise -> settle)
	var spell_spread := 0.0
	var spell_tuck := 0.0
	if spell_age >= 0.0:
		if spell_age < 0.32:
			spell_tuck = _ease_in_out(spell_age / 0.32)
		elif spell_age < 0.87:
			var p := _ease_in_out((spell_age - 0.32) / 0.55)
			spell_tuck = 1.0 - p
			spell_spread = sin(p * PI * 0.82)
		else:
			var p := _ease_in_out((spell_age - 0.87) / 0.35)
			spell_spread = (1.0 - p) * 0.54

	# Compute camera snap weight
	var cam_w := 0.0
	if cam_snap_age >= 0.0:
		if cam_snap_age < 0.28:
			cam_w = _ease_in_out(cam_snap_age / 0.28)
		elif cam_snap_age < 0.52:
			cam_w = 1.0
		else:
			cam_w = 1.0 - _ease_in_out((cam_snap_age - 0.52) / 0.26)
		_flash_alpha = maxf(0.0, 1.0 - absf(cam_snap_age - 0.32) / 0.12) if cam_snap_age >= 0.20 and cam_snap_age <= 0.44 else 0.0
	else:
		_flash_alpha = 0.0

	if rig:
		var nod := clampf(-atan2(look.y, maxf(0.65, Vector2(look.x, look.z).length())), -0.24, 0.24)
		var effort := clampf(speed.length() / 16.0 + cast * 0.5 + thrust * 0.6 + (0.35 if spell_age >= 0.0 else 0.0), 0.0, 1.0)
		var idle_w := 0.0 if (battle_mode or slash_age >= 0.0 or spell_age >= 0.0 or cam_snap_age >= 0.0) else clampf(1.0 - speed.length() / 2.5, 0.0, 1.0)
		var look_angles := Vector2(clampf(turn * 0.45, -0.20, 0.20), clampf(-nod * 0.45, -0.15, 0.15))
		aster.advance(dt, effort, idle_w, look_angles, Vector2.ZERO,
			clampf(cast + spell_spread, 0.0, 1.0), clampf(cam_w + (0.3 if battle_mode else 0.0), 0.0, 1.0),
			0.45 if not battle_mode else 0.15, blink_val, 1.0)
		var breath := (aster.breath_air - 0.5) * 2.0
		motion.advance(dt,clampf(2.*idle_w,0.,1.),local_speed,breath)
		var scout := motion.lead if motion.second else 0.
		var breeze := motion.gesture if not motion.second else 0.
		_bone("ribs", Vector3(0.03 * breath + 0.14 * spell_tuck - 0.12 * spell_spread + aster.chest_euler.x * 0.5,
			slash_twist + aster.chest_euler.y * 0.45, aster.chest_euler.z * 0.4))
		_bone("neck", aster.neck_euler)
		_bone("head", Vector3(nod - 0.05 * breath + 0.06 * cam_w + aster.head_euler.x * 0.5,
			-slash_twist * 0.4 + scout*.31 + aster.head_euler.y * 0.5, -tilt.z * 0.35 + aster.head_euler.z * 0.4))
		aster.apply_eyes()

		# Model-space aim_limb for natural arms & fan holding (breaks T-pose cleanly)
		var r_upper_dir := Vector3(-0.56 + 0.35 * spell_spread - 0.15 * slash_w, -0.74 + 0.92 * spell_spread + 0.30 * maxf(0.0, slash_w), 0.28 + 0.25 * slash_w)
		var r_lower_dir := Vector3(-0.22 + 0.32 * slash_w, 0.38 + 0.68 * spell_spread + 0.45 * slash_w, 0.88 - 0.28 * spell_spread)
		# The fan prop follows the wrist. Sweep it twice, then relax.
		r_lower_dir += Vector3(.18,.28+.28*motion.beat,-.15)*breeze
		_aim_limb("upper_arm.R", "lower_arm.R", r_upper_dir)
		_aim_limb("lower_arm.R", "hand.R", r_lower_dir)
		_bone("hand.R", Vector3(0.12 * sin(age * 2.8) + 0.35 * slash_w, 0.0, -0.20 * slash_w))

		var l_upper_dir := Vector3(0.50 - 0.18 * cam_w + 0.22 * spell_spread, -0.82 + 0.65 * cam_w + 0.35 * spell_spread, 0.20 + 0.48 * cam_w)
		var l_lower_dir := Vector3(0.18 - 0.25 * cam_w, -0.32 + 0.92 * cam_w + 0.45 * spell_spread, 0.78 + 0.35 * cam_w)
		l_upper_dir += Vector3(.17,.34,.11)*scout
		l_lower_dir += Vector3(-.22,.70,-.19)*scout
		_aim_limb("upper_arm.L", "lower_arm.L", l_upper_dir)
		_aim_limb("lower_arm.L", "hand.L", l_lower_dir)
		_bone("hand.L", Vector3(0.18 * cam_w, 0.0, 0.10))
		aster.apply_relaxed_digits(rig, clampf(1.0 - cam_w * 0.55, 0.25, 1.0),
			clampf(0.45 * (1.0 - maxf(absf(slash_w), spell_spread)), 0.15, 0.45), 0.0)

		# Bind independent Fan bone directly to right hand in model space
		var fan_id := int(joints.get("Fan", -1))
		var hand_r_id := int(joints.get("hand.R", -1))
		if fan_id >= 0 and hand_r_id >= 0:
			var hr_xf: Transform3D = rig.get_bone_global_pose(hand_r_id)
			var fan_basis := Basis.looking_at(Vector3(0.08 * slash_w, -0.95, 0.25 + 0.35 * slash_w).normalized(), Vector3.UP)
			fan_basis = fan_basis.rotated(Vector3.RIGHT, 0.65 + .31*breeze*motion.beat + 0.55 * slash_w + 0.40 * spell_spread)
			var fan_pos := hr_xf.origin + Vector3(0.12, 0.06, 0.10)
			rig.set_bone_global_pose_override(fan_id, Transform3D(fan_basis, fan_pos), 1.0, true)

		# Graceful airborne leg poise
		_bone("thigh.L", Vector3(-0.14 - 0.06 * breath + 0.18 * tilt.x, 0.0, -0.05))
		_bone("shin.L", Vector3(0.28 + 0.10 * breath, 0.0, 0.0))
		_bone("thigh.R", Vector3(-0.26 + 0.06 * breath + 0.18 * tilt.x, 0.0, 0.05))
		_bone("shin.R", Vector3(0.46 - 0.08 * breath, 0.0, 0.0))

		# Secondary delayed wind sway on hair, hat ribbons, and pleated skirt
		var wind_f := clampf(speed.length() * 0.025 + 0.22, 0.18, 0.95)
		var sway_pitch := -drag_pose.x * 0.55 - 0.08 * wind_f + 0.06 * sin(age * 4.4)
		var sway_roll := -drag_pose.z * 0.65 + 0.05 * cos(age * 3.9)
		for hb: String in hair_bones:
			_bone(hb, Vector3(sway_pitch * 0.65, 0.0, sway_roll * 0.75))
		for rb: String in ribbon_bones:
			_bone(rb, Vector3(sway_pitch * 0.85 + 0.08 * sin(age * 5.2), 0.0, sway_roll * 0.95))
		for db: String in dress_bones:
			var is_back := "D" in db or "E" in db
			var lift := (0.14 if is_back else 0.08) * wind_f + 0.05 * sin(age * 4.8)
			_bone(db, Vector3(sway_pitch * 0.75 + lift, 0.0, sway_roll * 0.65))

	# Adaptive black crow wings + camera prop transition
	var flap_rate := 4.5 + minf(8.5, speed.length() * 0.32) + spell_spread * 4.0
	var wing_amp := 0.20 + minf(0.22, speed.length() * 0.015) + spell_spread * 0.35 - spell_tuck * 0.14
	var flap := sin(age * flap_rate) * wing_amp
	var wing_open := 0.35 + spell_spread * 0.58 - spell_tuck * 0.42
	if wing_left:
		wing_left.rotation = Vector3(-0.18 + 0.22 * spell_tuck, -wing_open - flap * 0.65, 0.18 + flap * 0.85)
	if wing_right:
		wing_right.rotation = Vector3(-0.18 + 0.22 * spell_tuck, wing_open + flap * 0.65, -0.18 - flap * 0.85)

	if camera_prop:
		camera_prop.position = Vector3(lerpf(0.20, 0.02, cam_w), lerpf(-0.05, 0.36, cam_w), lerpf(0.12, 0.28, cam_w))
		camera_prop.rotation = Vector3(lerpf(0.15, 0.0, cam_w), lerpf(0.35, 0.0, cam_w), lerpf(-0.22, 0.0, cam_w))
	if lens_flash:
		lens_flash.visible = _flash_alpha > 0.02
		if lens_flash.visible:
			lens_flash_mat.albedo_color.a = _flash_alpha * 0.92
			lens_flash.scale = Vector3.ONE * (0.6 + _flash_alpha * 1.3)

	# Periodic eye blink & battle/smile blend shapes
	_blink_timer -= dt
	if _blink_timer <= 0.0:
		blink_val = 1.0
		if _blink_timer <= -0.14:
			_blink_timer = 3.6
			blink_val = 0.0
	else:
		blink_val = 0.0
	var smile_v := 0.42 if not battle_mode else maxf(0.15, 0.35 - cast * 0.3)
	var angry_v := clampf(cast * 0.75 + spell_spread * 0.8, 0.0, 1.0)
	_set_shape(face_mesh, "face", "Eye.Close.L", blink_val)
	_set_shape(face_mesh, "face", "Eye.Close.R", blink_val)
	_set_shape(face_mesh, "face", "Smile", smile_v)
	_set_shape(brow_mesh, "brow", "Eye.Close.L", blink_val)
	_set_shape(brow_mesh, "brow", "Eye.Close.R", blink_val)
	_set_shape(brow_mesh, "brow", "Eyebrow.Angry.L", angry_v)
	_set_shape(brow_mesh, "brow", "Eyebrow.Angry.R", angry_v)

	# Magic circle & expanding spell wind ring
	if magic_circle:
		magic_circle.visible = battle_glow > 0.08
		if magic_circle.visible:
			magic_mat.set_shader_parameter("clock_time", age * (1.7 if (charge > 0.1 or spell_age >= 0.0) else 0.95))
			magic_mat.set_shader_parameter("intensity", clampf(battle_glow * 0.65 + spell_spread * 0.45, 0.25, 1.05))
			magic_circle.scale = Vector3.ONE * clampf(0.78 + 0.14 * battle_glow + 0.22 * spell_spread, 0.75, 1.15)

	if wind_ring:
		var ring_p := -1.0
		if spell_age >= 0.30 and spell_age < 0.95:
			ring_p = (spell_age - 0.30) / 0.65
		elif slash_age >= 0.26 and slash_age < 0.62:
			ring_p = (slash_age - 0.26) / 0.36
		wind_ring.visible = ring_p >= 0.0 and ring_p <= 1.0
		if wind_ring.visible:
			var sc := lerpf(0.75, 4.6, _ease_in_out(ring_p))
			wind_ring.scale = Vector3(sc, sc * 0.25, sc)
			wind_ring_mat.albedo_color.a = (1.0 - ring_p) * 0.52

	# Update 3 orbiting crows via MultiMesh transforms
	if crow_mm:
		for i in 3:
			var rad := 2.05 + 0.58 * float(i) + spell_spread * 0.85
			var spd := 1.45 + 0.25 * float(i) + spell_spread * 0.85
			var ang := age * spd + float(i) * (TAU / 3.0)
			var pos := Vector3(cos(ang) * rad, 0.45 + 0.38 * float(i) + 0.28 * sin(age * 2.1 + float(i)), sin(ang) * rad)
			var tangent := Vector3(-sin(ang), 0.14 * cos(age * 2.1 + float(i)), cos(ang)).normalized()
			var b := Basis.looking_at(-tangent, Vector3.UP)
			b = b.rotated(tangent, -0.30)
			crow_mm.set_instance_transform(i, Transform3D(b * 0.85, pos))
			crow_mm.set_instance_custom_data(i, Color(float(i) * 2.1, 7.8 + float(i) * 1.2 + spell_spread * 3.0, 0.0, 0.0))
