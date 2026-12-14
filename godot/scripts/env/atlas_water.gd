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
	mat.set_shader_parameter("ridge_skyline", preload("res://water_skyline.png"))
	if low:
		mat.set_shader_parameter("bed_tile", preload("res://terrain_sand.webp"))
	if main_lake:
		for block: Array in WaterIndex.BLOCKS:
			_add_block(block, level, mat)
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
