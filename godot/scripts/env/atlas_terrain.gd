extends Node3D

const Geography = preload("res://scripts/env/landscape.gd")

# The elevation atlas stores x and z in metres, with row zero at the north edge.
const MINIMUM := Vector2(-8500.0, -5700.0)
const EXTENT := Vector2(12000.0, 10000.0)
const MAX_DEPTH := 9
const LAND_LAYER := 4
const TERRAIN_SHADER := preload("res://shaders/atlas_ground.gdshader")
const SurfaceScatter := preload("res://scripts/env/atlas_surface_scatter.gd")

var _camera: Camera3D
var _geography: Geography
var _low_cost := false
var _min_depth := 3
var _split_ratio := 0.70
var _last_position := Vector3.INF
var _last_clearance := INF
var _clock := 0.0
var _material := ShaderMaterial.new()
var _batches: Array[MultiMesh] = []
var _shadow_tiles: Array[MultiMeshInstance3D] = []
var _origins: Array[PackedVector2Array] = []
var _previous: Array[PackedVector2Array] = []


func configure(camera: Camera3D, geography: Geography, low: bool) -> void:
	_camera = camera
	_geography = geography
	_low_cost = low
	_min_depth = 2 if low else 3
	_split_ratio = 0.47 if low else 0.70
	_material.shader = TERRAIN_SHADER
	_material.set_shader_parameter("height_atlas", load("res://atlas_height.png"))
	_material.set_shader_parameter("slope_atlas", load("res://atlas_slopes.png"))
	_material.set_shader_parameter("brush_atlas", preload("res://atlas_brush.png"))
	_material.set_shader_parameter("surface_marks", preload("res://surface_marks.png"))
	_material.set_shader_parameter("earth_tile", preload("res://terrain_trail.webp"))
	_material.set_shader_parameter("sand_tile", preload("res://terrain_sand.webp"))
	_material.set_shader_parameter("gravel_tile", preload("res://terrain_gravel.webp"))
	_material.set_shader_parameter("surface_relief", load("res://atlas_surface_relief.png"))
	_material.set_shader_parameter("geology_atlas", load("res://atlas_geology.png"))
	_material.set_shader_parameter("shrine_floor", geography.temple_floor)
	_material.set_shader_parameter("hakurei_hills", Geography.ShrineHills.ATLAS)
	var hill_region := Geography.ShrineHills.ENVELOPE
	_material.set_shader_parameter("hakurei_region", Vector4(hill_region.position.x,hill_region.position.y,hill_region.size.x,hill_region.size.y))
	_material.set_shader_parameter("hakurei_max_delta", Geography.ShrineHills.MAX_DELTA)
	var trail_region := Geography.Approach.TEXTURE_RECT
	_material.set_shader_parameter("hakurei_approach_region", Vector4(trail_region.position.x,trail_region.position.y,trail_region.size.x,trail_region.size.y))
	_material.set_shader_parameter("hakurei_approach_mask", Geography.Approach.MASK)
	_material.set_shader_parameter("scarlet_terrace", Vector3(Geography.Scarlet.ORIGIN.x, Geography.Scarlet.ORIGIN.y, Geography.Scarlet.DECK))
	var site = Geography.Scarlet
	_material.set_shader_parameter("scarlet_deck_dimensions", Vector4(site.HALF_WIDTH,site.CENTER_Z,site.HALF_DEPTH,site.CUT))
	_material.set_shader_parameter("scarlet_grade_profile", Vector3(site.SHOULDER,site.TERRACE_MARGIN,site.GRADE_DROP))
	var route := Geography.Scarlet.TRAIL_RECT
	_material.set_shader_parameter("scarlet_trail_region", Vector4(route.position.x,route.position.y,route.size.x,route.size.y))
	_material.set_shader_parameter("sun_paths", preload("res://sun_paths.png"))
	_material.set_shader_parameter("canopy_probes", preload("res://canopy_probes.png"))
	_material.set_shader_parameter("low_cost", low)
	var divisions := 16 if low else 24
	for depth in range(MAX_DEPTH + 1):
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		var tile_size := EXTENT / float(1 << depth)
		# Refine only the closest mobile ring. All rings must share their
		# original edge alignment, so double the last ring, not the whole map.
		batch.mesh = _tile(tile_size, 32 if low and depth == MAX_DEPTH else divisions)
		# Group each LOD in one draw. Shader displacement is outside the flat
		# source mesh bounds, so supply the conservative elevation range here.
		batch.custom_aabb = AABB(Vector3(MINIMUM.x, -320, MINIMUM.y), Vector3(EXTENT.x, 2520, EXTENT.y))
		var instance := MultiMeshInstance3D.new()
		instance.name = "TerrainLOD%d" % depth
		instance.multimesh = batch
		instance.material_override = _material
		instance.layers = LAND_LAYER
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not low and depth >= 6:
			_shadow_tiles.append(instance)
		add_child(instance)
		_batches.append(batch)
		_origins.append(PackedVector2Array())
		_previous.append(PackedVector2Array())
	_add_horizon()
	SurfaceScatter.decorate(self, _geography, low)
	_update_tiles()


func set_shadow_budget(tier: int) -> void:
	# On the lower-resolution shadow atlas, the displaced/skirted land
	# tiles can shadow themselves into visible lines along calm shores.
	# Keep receiving tree/rider/shrine shadows, and preserve terrain
	# casting on High rather than increasing global bias for every object.
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if tier == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for batch in _shadow_tiles:
		batch.cast_shadow = mode


func _add_horizon() -> void:
	# A low-detail apron blends the authored world into distant haze.
	# It shares atlas border samples and is outside the camera travel bounds.
	var border_count:=128
	var height_steps:=[0., 24., 95., 235., 490., 900., 1550., 2500., 3800., 5600., 9000., 15300., 28000.]
	var vertices:=PackedVector3Array()
	var indices:=PackedInt32Array()
	for border in height_steps.size():
		var margin:float=height_steps[border]
		var lo:=MINIMUM-Vector2.ONE*margin
		var extent:=EXTENT+Vector2.ONE*margin*2.
		for side in 4:
			for i in border_count:
				var f:=float(i)/border_count
				var corners:=[Vector2(f,0),Vector2(1,f),Vector2(1.-f,1),Vector2(0,1.-f)]
				var point:Vector2=lo+extent*corners[side]
				vertices.append(Vector3(point.x,0.,point.y))
	var ring_size:=4*border_count
	for ring in height_steps.size()-1:
		for j in ring_size:
			var a:=ring*ring_size+j
			var b:=ring*ring_size+(j+1)%ring_size
			indices.append_array(PackedInt32Array([b,a,a+ring_size,b,a+ring_size,b+ring_size]))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var horizon:=MeshInstance3D.new()
	horizon.name="HorizonTerrain"
	horizon.mesh=mesh
	horizon.material_override=_material
	horizon.layers=LAND_LAYER
	horizon.custom_aabb=AABB(Vector3(-36500,-600,-33700),Vector3(68000,2900,66000))
	horizon.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(horizon)


func _tile(tile_size: Vector2, divisions: int) -> ArrayMesh:
	var positions := PackedVector3Array()
	var indices := PackedInt32Array()
	var row := divisions + 1
	for z in row:
		for x in row:
			positions.append(Vector3(tile_size.x * x / divisions, 0, tile_size.y * z / divisions))
	for z in divisions:
		for x in divisions:
			var i := z * row + x
			indices.append_array(PackedInt32Array([i, i+1, i+row, i+1, i+row+1, i+row]))
	# Clockwise perimeter viewed from above. A skirt closes each T-junction
	# between adjacent resolutions without per-tile index-buffer rewrites.
	var rim := PackedInt32Array()
	for x in divisions: rim.append(x)
	for z in divisions: rim.append(z*row+divisions)
	for x in range(divisions, 0, -1): rim.append(divisions*row+x)
	for z in range(divisions, 0, -1): rim.append(z*row)
	var first_skirt := positions.size()
	var drop := maxf(1.1, tile_size.x / divisions * 1.8)
	for i in rim:
		positions.append(positions[i] - Vector3.UP * drop)
	for i in rim.size():
		var next := (i + 1) % rim.size()
		indices.append_array(PackedInt32Array([
			rim[i], first_skirt+i, rim[next], rim[next], first_skirt+i, first_skirt+next
		]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _process(delta: float) -> void:
	if not is_instance_valid(_camera) or _batches.is_empty():
		return
	_clock += delta
	var movement := _camera.global_position.distance_squared_to(_last_position)
	if movement > 40000.0 or (_clock > 0.12 and movement > 64.0):
		_update_tiles()


func _update_tiles() -> void:
	_clock = 0.0
	_last_position = _camera.global_position
	var observer := Vector2(_last_position.x, _last_position.z)
	_last_clearance = maxf(0.0, _last_position.y - maxf(0.0, float(_geography.height(observer))))
	for depth in _origins.size():
		_origins[depth] = PackedVector2Array()
	_select(MINIMUM, EXTENT, 0, observer)
	for depth in range(_min_depth, MAX_DEPTH + 1):
		var origins := _origins[depth]
		if origins == _previous[depth]:
			continue
		_previous[depth] = origins
		var batch := _batches[depth]
		if origins.size() > batch.instance_count:
			batch.instance_count = nearest_po2(origins.size())
		for i in origins.size():
			var p := origins[i]
			batch.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(p.x, 0.0, p.y)))
		batch.visible_instance_count = origins.size()


func _select(origin: Vector2, size_m: Vector2, depth: int, observer: Vector2) -> void:
	var nearest := observer.clamp(origin, origin + size_m)
	var distance_squared := nearest.distance_squared_to(observer) + _last_clearance * _last_clearance * 0.60
	var extent := size_m.x * _split_ratio
	if depth < MAX_DEPTH and (depth < _min_depth or distance_squared < extent * extent):
		var half := size_m * 0.5
		_select(origin, half, depth+1, observer)
		_select(origin+Vector2(half.x, 0), half, depth+1, observer)
		_select(origin+Vector2(0, half.y), half, depth+1, observer)
		_select(origin+half, half, depth+1, observer)
	else:
		_origins[depth].append(origin)
