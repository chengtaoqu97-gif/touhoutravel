extends Node3D
## One room per World3D at a time. Repeated details are batched, not individual
## physics bodies. Dense bindings use a small, distance-limited instance pool.
const Motion = preload("res://scripts/env/scarlet_motion.gd")
const PORTRAIT := "res://architecture/scarlet_interior/remilia_oil.webp"
var is_library := false
var mobile := false
var _kit := {}
var _groups := {}
var _bindings := {}
var _book_batches: Array[MultiMeshInstance3D] = []
var _lamps: Array[OmniLight3D] = []
var _last_at := Vector3.INF
var _hour: Node3D
var _minute: Node3D
var _shade := []
var _light_sources: Array[Vector3] = []

func _ready() -> void:
	is_library = has_node("ReaderSeat")
	for piece: MeshInstance3D in $Kit.find_children("*","MeshInstance3D",true,false):
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_kit[piece.name] = piece.mesh
		piece.visible = piece.name in ["LibraryShell", "FeastShell", "ReservedTapestry"]
	if is_library:
		_build_library()
	else:
		for z in range(-42,43,7):
			_module("VaultRibs",Vector3(0,0,z))
			for side: int in [-1,1]:
				if side==1 and z==0: continue # Clear the frontal portrait view.
				var p := Vector3(side*15,0,z)
				_module("Pillars",p)
				_module("Sconce",p+Vector3(-side*.42,2.48,0),-side*PI/2)
				_shade.append(Vector3(p.x,p.z,2.87))
				_light_sources.append(p+Vector3(-side*1.15,3.13,0))
		_build_feast()
	for key: String in _groups: _batch(key,_groups[key])
	# Small independent zones avoid skin-level geometry drawing across the room.
	for key in _bindings:
		var group := _batch("Bindings",_bindings[key])
		group.visibility_range_end = 10.0 if mobile else 15.0
		group.visibility_range_end_margin = 1.5
		_book_batches.append(group)
	_shadows()
	# A constant number of non-shadowed lamps track the nearest chandeliers.
	for i in (3 if mobile else 5):
		var lamp := OmniLight3D.new()
		lamp.shadow_enabled = false
		lamp.light_specular = .44
		lamp.omni_attenuation = 1.12
		_lamps.append(lamp)
		add_child(lamp)
	# Single low-intensity directional fill. No per-room sky or extra viewport.
	var skylight := DirectionalLight3D.new()
	skylight.rotation_degrees = Vector3(-58,28,0)
	skylight.light_color = Color("#d5d8ff" if is_library else "#ffe6c4")
	skylight.light_energy = .53
	skylight.light_specular = .06
	add_child(skylight)

func _module(id: String, pos: Vector3, yaw := 0., scale_factor := Vector3.ONE) -> void:
	if not _groups.has(id): _groups[id] = []
	var at := Transform3D(Basis(Vector3.UP,yaw).scaled_local(scale_factor),pos)
	_groups[id].append(at)
	if id == "Stacks":
		var cell := Vector3i(floori(pos.x/10),floori(pos.y/5),floori(pos.z/10))
		if not _bindings.has(cell): _bindings[cell] = []
		_bindings[cell].append(at)

func _batch(id: String, poses: Array) -> MultiMeshInstance3D:
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.mesh = _kit[id]
	mesh.instance_count = poses.size()
	for i in poses.size(): mesh.set_instance_transform(i,poses[i])
	var group := MultiMeshInstance3D.new()
	group.name = id + "Batch"
	group.multimesh = mesh
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(group)
	return group

func _shadows() -> void:
	var mm := QuadMesh.new()
	mm.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/interior/scarlet_contact.gdshader")
	mm.material = mat
	_kit["Contacts"] = mm
	var placements := []
	for p: Vector3 in _shade:
		placements.append(Transform3D(Basis(Vector3.RIGHT,-PI/2).scaled_local(Vector3(p.z,p.z,1)),Vector3(p.x,.054,p.y)))
	_batch("Contacts",placements)

func _build_library() -> void:
	# Baked and runtime layout share one source of truth; every shelf's visible
	# front has geometry and a matching collision band in the packed scene.
	for p: Vector4 in get_meta("stack_layout", PackedVector4Array()):
		_module("Stacks",Vector3(p.x,p.y,p.z),p.w)
		if is_zero_approx(p.y) and Vector2(p.x,p.z).length()<25.:
			_shade.append(Vector3(p.x,p.z,2.4))
	for p: Vector4 in get_meta("sconce_layout", PackedVector4Array()):
		_module("Sconce",Vector3(p.x,p.y,p.z),p.w)
	for p: Vector4 in get_meta("lustre_layout", PackedVector4Array()):
		_module("Lustre",Vector3(p.x,p.y,p.z),p.w,Vector3.ONE*.8)
	for p: Vector3 in get_meta("light_layout", PackedVector3Array()):
		_light_sources.append(p)
	# The single silver shaft falls from the six-spoke ceiling to the carpet.
	# Batched fixtures, not lights per candle; no second viewport or sky pass.
	var beam := CylinderMesh.new()
	beam.height = 26.8
	beam.top_radius = 9.1
	beam.bottom_radius = 12.2
	beam.radial_segments = 48
	beam.rings = 1
	beam.cap_top = false
	beam.cap_bottom = false
	var shaft := MeshInstance3D.new()
	shaft.mesh = beam
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/interior/scarlet_skylight.gdshader")
	shaft.material_override = mat
	shaft.position = Vector3(0,13.49,0)
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shaft)

func _build_feast() -> void:
	for s: int in [-1,1]:
		for i in 12:
			if s==1 and i in [5,6]: continue
			_module("Arcade",Vector3(s*22.89,0,-38.5+i*7),-s*PI/2)
	for z: int in [-35,-21,-7,7,21,35]:
		if absi(z)>12: _module("Lustre",Vector3(0,12.46,z))
		for s: int in [-1,1]:
			_module("Lustre",Vector3(10*s,8.47,z))
			_light_sources.append(Vector3(10*s,5.69,z))
			for d: int in [-5,-3,-1,1,3,5]:
				_module("PlaceSetting",Vector3(10*s,0,z+d))
				_shade.append(Vector3(10*s,z+d,5.38))
	for x: int in [-6,0,6]: _light_sources.append(Vector3(x,5.8,-42.89))
	# Use the exterior dial calibration and actual silhouette of its hands.
	var motion := Motion.new()
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = Color("#302738")
	enamel.roughness = .64
	enamel.cull_mode = BaseMaterial3D.CULL_DISABLED
	_hour = motion._instance($Clock,motion._hand_mesh(3.48,.312,enamel),"HourHand")
	_minute = motion._instance($Clock,motion._hand_mesh(5.12,.245,enamel),"MinuteHand")
	_hour.position.z = .49
	_minute.position.z = .58
	motion.free()
	# Leave a framed, authored heraldic textile unless a supplied painting exists.
	# It replaces the medallion, not the fabric or frame surrounding the canvas.
	if ResourceLoader.exists(PORTRAIT):
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = load(PORTRAIT) as Texture2D
		mat.roughness = .89
		mat.emission_enabled = true
		mat.emission_texture = mat.albedo_texture
		mat.emission_energy_multiplier = .07
		var canvas := MeshInstance3D.new()
		var rect := QuadMesh.new()
		rect.size = Vector2(10.34,12.93)
		canvas.mesh = rect
		canvas.material_override = mat
		canvas.rotation.y = -PI*.5
		canvas.position.x = -.33
		$Portrait.add_child(canvas)

func update_clock(t: float) -> void:
	if is_library: return
	var hour := Motion.time_on_dial(t)
	_hour.rotation.z = -hour*TAU/12.
	_minute.rotation.z = -fposmod(hour,1.)*TAU

func focus(at: Vector3) -> void:
	if at.distance_squared_to(_last_at) < 2.89: return
	_last_at = at
	var candidates := _light_sources.duplicate()
	candidates.sort_custom(func(a: Vector3,b: Vector3) -> bool: return a.distance_squared_to(at)<b.distance_squared_to(at))
	for i in _lamps.size():
		var lamp := _lamps[i]
		lamp.position = candidates[i]
		var over_reader := is_library and lamp.position.x==0. and lamp.position.z==0.
		lamp.light_color = Color("#c6d6ff" if over_reader else "#ffc788")
		lamp.light_energy = 3.39 if over_reader else 1.69
		lamp.omni_range = 26.0 if over_reader else (16. if lamp.position.y>5. else 11.)
