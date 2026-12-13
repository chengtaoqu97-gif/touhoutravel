extends RefCounted

const MeshUpload = preload("res://scripts/mobile/mesh_upload.gd")

const LAND_LAYER := 4
const FOREST_OFFSETS := [Vector2(0, 0), Vector2(-17, -20), Vector2(16, -27), Vector2(-6, -44)]
const SHORE_CENTRES := [-66.0, -39.0, -11.0, 19.0, 46.0]
const SHRINE_OFFSETS := [Vector2(-14, 29), Vector2(13, 21), Vector2(-19, 3)]

# Small pieces of physical ground cover live near the playable paths. All
# instances share two meshes and the terrain LOD manages the rest of the world.
static func decorate(parent: Node3D, geo, compact: bool) -> void:
	var scatter := Node3D.new()
	scatter.name = "SurfaceScatter"
	parent.add_child(scatter)
	var random := RandomNumberGenerator.new()
	random.seed = 653914
	var stone := _pebble_mesh()
	var leaf := _leaf_mesh()
	for offset: Vector2 in FOREST_OFFSETS:
		var centre: Vector2 = geo.forest_entry + offset
		_patch(scatter, geo, centre, Vector2(13, 15), 45 if compact else 84, false,
			stone, random, compact, false)
		_patch(scatter, geo, centre, Vector2(13, 15), 68 if compact else 130, true,
			leaf, random, compact, false)
	for x: float in SHORE_CENTRES:
		var centre := Vector2(x, geo.shore_z(x) + 4.3)
		_patch(scatter, geo, centre, Vector2(14, 8), 72 if compact else 136, false,
			stone, random, compact, true)
	for offset: Vector2 in SHRINE_OFFSETS:
		var centre: Vector2 = geo.SHRINE + offset
		_patch(scatter, geo, centre, Vector2(10, 12), 47 if compact else 95, false,
			stone, random, compact, false)


static func _patch(parent: Node3D, geo, centre: Vector2, span: Vector2, density: int, litter: bool,
		mesh: ArrayMesh, random: RandomNumberGenerator, compact: bool, shore: bool) -> void:
	var origin: Vector3 = geo.point(centre)
	var transforms: Array[Transform3D] = []
	var tints := PackedColorArray()
	var dark := Color("#a04e24") if litter else Color("#69695f")
	var pale := Color("#d1a050") if litter else Color("#b8a085")
	for _index in density:
		var position := centre + span * Vector2(random.randf_range(-1., 1.), random.randf_range(-1., 1.))
		var point: Vector3 = geo.point(position)
		var height := point.y
		if height < -.23 or (shore and height > 3.25):
			continue
		var path: float = geo.path_distance(position)
		var blend := smoothstep(.75, 3.1, path)
		var chance := lerpf(.42, .98, blend) if litter else lerpf(.68, 1., blend)
		if random.randf() > chance:
			continue
		# Slightly favour small pieces. Raised pebbles are concentrated along
		# the wet bank, never tall enough to change the walkable floor.
		var size := lerpf(.028, .11 if litter else (.27 if shore else .15), pow(random.randf(), 1.5))
		var scale := Vector3(1., random.randf_range(.44, .79), random.randf_range(.58, 1.12))
		var rotation := Basis(Vector3.UP, random.randf()*TAU)
		var xf := Transform3D(rotation.scaled_local(scale * size), point - origin + Vector3.UP * .018)
		transforms.append(xf)
		var tint := dark.lerp(pale, random.randf())
		if shore:
			var damp := 1. - smoothstep(.28, 1.7, height)
			tint = tint.lerp(Color("#4f6a66"), damp * .64)
		tints.append(tint)
	if transforms.is_empty():
		return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = transforms.size()
	for index in transforms.size():
		batch.set_instance_transform(index, transforms[index])
		batch.set_instance_color(index, tints[index])
	var painter := MultiMeshInstance3D.new()
	painter.name = "LeafLitter" if litter else "GroundPebbles"
	painter.multimesh = batch
	painter.position = origin
	painter.layers = LAND_LAYER
	painter.visibility_range_end = 38.0 if compact else 66.0
	painter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(painter)


static func _material(double_sided: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = .98
	material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if double_sided:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func _triangle(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, value: float) -> void:
	var shade := Color(value, value, value)
	var normal := (c-a).cross(b-a).normalized()
	for point in [a, b, c]:
		mesh.set_color(shade)
		mesh.set_normal(normal)
		mesh.add_vertex(point)


static func _pebble_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshUpload.bind_material(surface, _material(false))
	var lower := PackedVector3Array()
	var crown := PackedVector3Array()
	var facets := 7
	for i in facets:
		var angle := float(i)/facets*TAU
		var rim := Vector2.from_angle(angle) * (.89 + .11*cos(angle*3. + .4))
		lower.append(Vector3(rim.x, -.15, rim.y))
		crown.append(Vector3(rim.x*.73, .29 + .105*cos(angle*2.-.72), rim.y * .72))
	for i in facets:
		var next := (i + 1) % facets
		_triangle(surface, lower[i], lower[next], crown[next], .81)
		_triangle(surface, lower[i], crown[next], crown[i], .86)
		_triangle(surface, Vector3(.04, .45, -.075), crown[i], crown[next], .99)
	surface.index()
	return MeshUpload.commit(surface)


static func _leaf_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshUpload.bind_material(surface, _material(true))
	var spine := [Vector3(0., .022, -.32), Vector3(.03, .16, .27), Vector3(.12, .088, .95)]
	var left := Vector3(-.34, .02, .26)
	var right := Vector3(.35, .041, .33)
	_triangle(surface, spine[0], left, spine[1], .91)
	_triangle(surface, spine[1], left, spine[2], .93)
	_triangle(surface, spine[0], spine[1], right, .71)
	_triangle(surface, spine[1], spine[2], right, .79)
	return MeshUpload.commit(surface)
