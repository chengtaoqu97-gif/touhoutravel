extends RefCounted
## Deterministic near-field grass. Each patch is one bounded opaque draw.

const Geography = preload("res://scripts/env/landscape.gd")
const GRASS_SHADER := preload("res://shaders/flight_grass.gdshader")
const PATCH_LENGTH := 18.0
const FOREST_PATCHES := 11
const SHORE_PATCHES := 13
const BRUSH_FIELD := preload("res://atlas_brush.png")


static func attach(parent: Node3D, geography: Geography, compact: bool) -> void:
	var grass := Node3D.new()
	grass.name = "DynamicGrass"
	parent.add_child(grass)
	var material := ShaderMaterial.new()
	material.shader = GRASS_SHADER
	var fade := Vector2(24.0, 38.0) if compact else Vector2(40.0, 56.0)
	material.set_shader_parameter("fade_distance", fade)
	var mesh := _blade_tuft(3 if compact else 4)
	mesh.surface_set_material(0, material)
	var blooms := _daisies(2 if compact else 3)
	blooms.surface_set_material(0, material)
	# Read the shared brush field once at build time. No extra shader
	# texture read is needed per vertex or pixel on a phone.
	var brush := BRUSH_FIELD.get_image()

	var rng := RandomNumberGenerator.new()
	rng.seed = 872119
	var clusters := FastNoiseLite.new()
	clusters.seed = 872119
	clusters.frequency = .19
	for index in FOREST_PATCHES:
		var distance := (float(index) + .5) * PATCH_LENGTH
		var center := geography.trail.sample_baked(distance)
		var heading := (geography.trail.sample_baked(distance + 2.0) - center).normalized()
		for side: float in [-1.0, 1.0]:
			var lateral := Vector2(-heading.y, heading.x) * side
			_patch(grass, geography, mesh, blooms, brush, rng, clusters, center + lateral * 8.9,
				heading, Vector2(PATCH_LENGTH, 13.0), 360 if compact else 650, fade.y, false)

	for index in SHORE_PATCHES:
		var x := -127.0 + PATCH_LENGTH * float(index)
		var center := Vector2(x, geography.shore_z(x) + 10.6)
		var heading := Vector2(8.0, geography.shore_z(x + 4.0) - geography.shore_z(x - 4.0)).normalized()
		_patch(grass, geography, mesh, blooms, brush, rng, clusters, center, heading, Vector2(PATCH_LENGTH, 18.0),
			420 if compact else 760, fade.y, true)


static func _patch(parent: Node3D, geography: Geography, mesh: ArrayMesh, blooms: ArrayMesh,
		brush: Image, rng: RandomNumberGenerator,
		clusters: FastNoiseLite, center: Vector2, heading: Vector2, size: Vector2,
		candidates: int, reach: float, shore: bool) -> void:
	var side := Vector2(-heading.y, heading.x)
	var origin := geography.point(center)
	var placements: Array[Transform3D] = []
	var flower_positions: Array[Transform3D] = []
	var flower_pigments := PackedColorArray()
	var variation := PackedColorArray()
	var bounds := AABB()
	var blade_bounds := mesh.get_aabb()
	for sample in candidates:
		var position := center + heading * rng.randf_range(-.5, .5) * size.x
		position += side * rng.randf_range(-.5, .5) * size.y
		var point := geography.point(position)
		var edge := smoothstep(2.5, 6.4, geography.path_distance(position))
		var patch := smoothstep(-.44, .44, clusters.get_noise_2d(position.x, position.y))
		var density := edge * lerpf(.29, .98, patch)
		if shore:
			density *= smoothstep(.09, .65, point.y) * (1.0 - smoothstep(8.0, 13.0, point.y))
		if rng.randf() > density or point.y < .11:
			continue
		var scale := rng.randf_range(.66, 1.43) * lerpf(.70, 1.06, edge)
		var frame := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * scale)
		var transform := Transform3D(frame, point - origin + Vector3.DOWN * .018)
		var instance_bounds := transform * blade_bounds
		bounds = instance_bounds if placements.is_empty() else bounds.merge(instance_bounds)
		placements.append(transform)
		var uv := position / 209.0 + Vector2(.27, .38)
		var texel := Vector2i(fposmod(uv.x, 1.0) * brush.get_width(), fposmod(uv.y, 1.0) * brush.get_height())
		var sampled := brush.get_pixelv(texel)
		var tone := sampled.r * .48 + sampled.g * .52
		var pigments := Color(rng.randf(), rng.randf(), tone, geography.forest_weight(position))
		variation.append(pigments)
		# Pockets of flowers open in the same light gaps as the grass.
		var pocket := clusters.get_noise_2d(position.x * .71 + 71.3, position.y * .71 - 12.1)
		var flower_chance := smoothstep(.02, .54, pocket) * (.25 if shore else .15)
		if rng.randf() < flower_chance:
			flower_positions.append(transform)
			flower_pigments.append(pigments)
	if placements.is_empty():
		return
	var end := reach + size.length() * .65 + bounds.size.y
	_batch(parent, mesh, placements, variation, bounds, origin, end, "ShoreGrassPatch" if shore else "ForestGrassPatch")
	if not flower_positions.is_empty():
		_batch(parent, blooms, flower_positions, flower_pigments, bounds, origin, end, "MeadowFlowers")


static func _batch(parent: Node3D, mesh: ArrayMesh, placements: Array[Transform3D], variation: PackedColorArray,
		bounds: AABB, origin: Vector3, reach: float, label: String) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = mesh
	multimesh.instance_count = placements.size()
	multimesh.custom_aabb = bounds.grow(1.2)
	for index in placements.size():
		multimesh.set_instance_transform(index, placements[index])
		multimesh.set_instance_custom_data(index, variation[index])

	var batch := MultiMeshInstance3D.new()
	batch.name = label
	batch.position = origin
	batch.multimesh = multimesh
	batch.visibility_range_end = reach
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(batch, true)


static func _blade_tuft(count: int) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in count:
		var angle := float(index) * 2.39996
		var forward := Vector3(cos(angle), 0.0, sin(angle))
		var across := Vector3(-forward.z, 0.0, forward.x)
		var root := forward * (.033 + .025 * float(index % 3))
		var height := .115 + .028 * float((index * 3) % 5)
		var lean := .16 + .042 * float(index % 4)
		var base := across * .022
		var middle := across * (.026 + float(index % 3) * .004)
		var knee := root + Vector3.UP * height * .87 + forward * lean * .43
		# A bent, diagonally clipped tip makes a rounded silhouette at low angles.
		var tip := root + Vector3.UP * height * .93 + forward * lean
		var normal := (Vector3.UP * .89 - forward * .32).normalized()
		var points := [root-base, root+base, knee+middle, knee-middle,
			tip + across*.008, tip - across*.007 - forward*.022 + Vector3.UP*.009]
		var uv := [Vector2(0,0),Vector2(1,0),Vector2(1,.65),Vector2(0,.65),Vector2(.62,1),Vector2(.35,.95)]
		for v: int in [0,1,2, 0,2,3, 3,2,4, 3,4,5]:
			surface.set_uv(uv[v])
			surface.set_uv2(Vector2.ZERO)
			surface.set_normal(normal)
			surface.add_vertex(points[v])
	surface.index()
	return surface.commit()


static func _daisies(count: int) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var angle := 2.39996 * float(i)
		var direction := Vector3(cos(angle),0,sin(angle))
		var side := Vector3(-direction.z,0,direction.x)
		var root := direction * (.05 + .067*float(i))
		var centre := root + direction * .068 + Vector3.UP * (.20 + .043*float(i))
		_triangle(surface,root-side*.007,root+side*.007,centre, 0.0, .0, 1.0)
		for j in 5:
			var phi := TAU*float(j)/5.0 + angle
			var radial := Vector3(cos(phi),.16+direction.z*.12,sin(phi))
			var tangent := Vector3(-sin(phi),0,cos(phi))
			var tip := centre + radial*.052
			var left := centre + radial*.031 - tangent*.016
			var right := centre + radial*.034 + tangent*.016
			_triangle(surface,centre,left,tip,.65,1.0,1.0)
			_triangle(surface,centre,tip,right,.65,1.0,1.0)
			var next := phi+TAU/5.0
			var pivot := centre + Vector3.UP*.005
			_triangle(surface,pivot,pivot+radial*.015,pivot+Vector3(cos(next),0,sin(next))*.015,1.0,1.0,1.0)
	surface.index()
	return surface.commit()


static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, part: float,
		base_flex: float, tip_flex: float) -> void:
	var points := [a,b,c]
	for index in 3:
		surface.set_normal(Vector3.UP)
		surface.set_uv(Vector2(.5, base_flex if index < 2 else tip_flex))
		surface.set_uv2(Vector2(part,0))
		surface.add_vertex(points[index])
