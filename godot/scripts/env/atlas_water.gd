extends Node3D
## Horizontal lake and river surfaces clipped by the actual world terrain.
## Sparse pre-baked runs include a margin around each shore for terrain LOD.

const Mirror = preload("res://scripts/env/lake_reflection.gd")
const RIPPLE_DATA := preload("res://water_ripples.png")
const CLOUD_NOISE := preload("res://summer_cloud_noise.png")
const WaterIndex = preload("res://scripts/env/wetlands_index.gd")
const GRID_STEP := Vector2(12000.0, 10000.0) / 128.0
const WORLD_NW := Vector2(-8500, -5700)
const WATER_LAYER := 2

var mirror: Mirror
var water_material: ShaderMaterial

func configure(camera: Camera3D, _geography: RefCounted, low: bool, center: Vector2,
		radius: Vector2, level: float, main_lake: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	water_material = mat
	mat.shader = preload("res://shaders/mobile_water.gdshader") if low else preload("res://shaders/water.gdshader")
	mat.set_shader_parameter("center", center)
	mat.set_shader_parameter("radius", radius)
	mat.set_shader_parameter("ripple_data", RIPPLE_DATA)
	mat.set_shader_parameter("cloud_noise", CLOUD_NOISE)
	mat.set_shader_parameter("main_water", main_lake)
	mat.set_shader_parameter("depth_field", preload("res://water_depth.png"))
	mat.set_shader_parameter("shore_probes", preload("res://lake_probes.png"))
	mat.set_shader_parameter("canopy_probes", preload("res://canopy_probes.png"))
	mat.set_shader_parameter("ridge_skyline", preload("res://water_skyline.png"))
	if low:
		mat.render_priority = -8
		mat.set_shader_parameter("bed_tile", preload("res://terrain_sand.webp"))
	if main_lake:
		for block: Array in WaterIndex.BLOCKS:
			_add_block(block, level, mat)
		_create_patch(camera, _geography, low)
		mirror = Mirror.new()
		add_child(mirror)
		mirror.configure(camera, mat, level, low)
	else:
		var pond := CylinderMesh.new()
		pond.top_radius = 1
		pond.bottom_radius = 1
		pond.height = .016
		pond.radial_segments = 64
		pond.rings = 0
		var surface := _surface(pond, mat)
		surface.position = Vector3(center.x, level, center.y)
		surface.scale = Vector3(radius.x, 1, radius.y)
	return mat

func _surface(mesh: Mesh, mat: ShaderMaterial) -> MeshInstance3D:
	var surface := MeshInstance3D.new()
	surface.mesh = mesh
	surface.material_override = mat
	surface.layers = WATER_LAYER
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)
	return surface

func _add_block(block: Array, level: float, mat: ShaderMaterial) -> void:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in range(0, block.size(), 4):
		var a := WORLD_NW + Vector2(block[i], block[i + 1]) * GRID_STEP
		var b := WORLD_NW + Vector2(block[i + 2], block[i + 3]) * GRID_STEP
		var first := vertices.size()
		vertices.append(Vector3(a.x, level, a.y))
		vertices.append(Vector3(b.x, level, a.y))
		vertices.append(Vector3(b.x, level, b.y))
		vertices.append(Vector3(a.x, level, b.y))
		indices.append_array(PackedInt32Array([first, first + 1, first + 2, first, first + 2, first + 3]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_surface(mesh, mat)

# Sparse far tiles remain flat. Only one camera-local grid carries displacement.
# The outer ring flattens to the same datum before it meets the tiled mesh.
const HALF_PATCH := 48.
var _patch: MeshInstance3D
const Bed := preload("res://scripts/env/lake_bed.gd")
var _bed: Bed
var _source: Camera3D
var _places: RefCounted
var _near_water: Array[Rect2] = []
var _last_probe := Vector2.INF
var _near := false
var _clock := 0.
var _wind := .65
var _spacing := 1.

func _create_patch(camera: Camera3D, geography: RefCounted, low: bool) -> void:
	_source = camera
	_bed = Bed.new()
	add_child(_bed)
	_places = geography
	var plane := PlaneMesh.new()
	var cuts := 80 if low else 128
	_spacing = HALF_PATCH*2./cuts
	plane.size = Vector2.ONE * HALF_PATCH * 2.
	plane.subdivide_width = cuts-1
	plane.subdivide_depth = cuts-1
	_patch = _surface(plane,water_material)
	_patch.name = "WindWaves"
	_patch.extra_cull_margin = 1.
	_patch.hide()
	for block: Array in WaterIndex.BLOCKS:
		for i in range(0,block.size(),4):
			var lo := WORLD_NW+Vector2(block[i],block[i+1])*GRID_STEP
			var hi := WORLD_NW+Vector2(block[i+2],block[i+3])*GRID_STEP
			_near_water.append(Rect2(lo,hi-lo).grow(HALF_PATCH+12.))

func advance(seconds: float, cloud: float, swimming: bool, tier: int) -> void:
	_clock = seconds
	var camera := _source.global_position
	var here := Vector2(camera.x,camera.z)
	var gust := sin(seconds*.56) + .55*sin(seconds*.91+1.7)
	_wind = clampf(.72+.42*cloud+.17*gust,.41,1.46)
	if here.distance_squared_to(_last_probe)>100.:
		_last_probe = here
		_near = false
		for area in _near_water:
			if area.has_point(here):
				_near = true
				break
	var range_y := 37. if tier==2 else 70.
	_patch.visible = _near and camera.y<range_y
	var center := here.snapped(Vector2.ONE*_spacing)
	var gain := 0.
	if _patch.visible:
		# The positive model offset identifies the near grid in both GLES shaders.
		_patch.position = Vector3(center.x,.5,center.y)
		gain = 1.-smoothstep(range_y*.55,range_y,camera.y)
	water_material.set_shader_parameter("wave_patch",Vector3(center.x,center.y,gain))
	var below := swimming and camera.y < surface_height(camera)
	_bed.place(camera,_places,below)
	water_material.set_shader_parameter("sea_state",Vector4(seconds,_wind,float(swimming),float(below)))

func surface_height(at: Vector3) -> float:
	var p := Vector2(at.x,at.z)
	var depth := -float(_places.height(p))
	if depth <= .04: return 0.
	# Match wind_wave in water_optics. The eye and swimming capsule only sample
	# the gravity waves, never the tiny high-frequency normal-map ripples.
	var a := p.dot(Vector2(.54,.31)) - 2.47*_clock
	var b := p.dot(Vector2(.41,.99)) - 3.25*_clock + .8
	var c := p.dot(Vector2(1.48,-.38)) - 3.87*_clock + 1.5
	return _wind*smoothstep(.04,1.65,depth)*(.099*sin(a)+.047*sin(b)+.023*sin(c))
