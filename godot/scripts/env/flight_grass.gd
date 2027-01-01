extends Node3D
## Deterministic near-field grass. Each patch is one bounded opaque draw.

const Geography = preload("res://scripts/env/landscape.gd")
const GRASS_SHADER := preload("res://shaders/flight_grass.gdshader")
const PATCH_LENGTH := 18.0
const TILE := 14.0
const SHORE_PATCHES := 13
const BRUSH_FIELD := preload("res://atlas_brush.png")


var material := ShaderMaterial.new()
var mesh: ArrayMesh
var blooms: ArrayMesh
var brush: Image
var geography: Geography
var compact: bool
var reach: float
var knee: float
var home := Vector2i(9999,9999)
var live := {}
var queue: Array[Vector2i] = []

func setup(geo: Geography, lite: bool, knee_height: float) -> void:
	geography = geo
	compact = lite
	knee = knee_height
	name = "DynamicGrass"
	material.shader = GRASS_SHADER
	material.set_shader_parameter("canopy_probes", preload("res://canopy_probes.png"))
	var fade := Vector2(24.0, 38.0) if compact else Vector2(40.0, 56.0)
	material.set_shader_parameter("fade_distance", fade)
	reach = fade.y
	mesh = _blade_tuft(5 if compact else 8)
	mesh.surface_set_material(0, material)
	blooms = _daisies(2 if compact else 3)
	blooms.surface_set_material(0, material)
	# Read the shared brush field once at build time. No extra shader
	# texture read is needed per vertex or pixel on a phone.
	brush = BRUSH_FIELD.get_image()

	var rng := RandomNumberGenerator.new()
	rng.seed = 872119
	var clusters := FastNoiseLite.new()
	clusters.seed = 872119
	clusters.frequency = .19
	for index in SHORE_PATCHES:
		var x := -127.0 + PATCH_LENGTH * float(index)
		var center := Vector2(x, geography.shore_z(x) + 10.6)
		var heading := Vector2(8.0, geography.shore_z(x + 4.0) - geography.shore_z(x - 4.0)).normalized()
		_patch(self, geography, mesh, blooms, brush, rng, clusters, center, heading, Vector2(PATCH_LENGTH, 18.0),
			420 if compact else 760, fade.y, true)


func _meadow_weight(pos: Vector2, point: Vector3) -> float:
	if point.y < 0.62 or point.y > 480.0:
		return 0.0
	if absf(pos.x - 2043.0) < 51.0 and absf(pos.y - 623.0) < 58.0:
		return 0.0
	if absf(pos.x - 370.0) < 61.0 and absf(pos.y - (-1852.9)) < 53.0:
		return 0.0
	if Geography.Moon.clear(pos,.12) or Geography.Village.excludes_grass(pos):
		return 0.0
	var h_dx:= float(geography.height(pos + Vector2(1.5, 0.0))) - point.y
	var h_dz:= float(geography.height(pos + Vector2(0.0, 1.5))) - point.y
	var grad:= sqrt(h_dx * h_dx + h_dz * h_dz) / 1.5
	var flat:= 1.0 - smoothstep(0.24, 0.44, grad)
	if flat <= 0.001:
		return 0.0
	return flat * (0.55 + 0.45 * float(geography.forest_weight(pos)))

func prime(at: Vector3) -> void:
	stream(at)
	while live.size() < 16 and not queue.is_empty():
		_grow_tile(queue.pop_back())

func stream(player: Vector3) -> void:
	var xz := Vector2(player.x,player.z)
	var key := Vector2i((xz/TILE).floor())
	if home != key:
		home = key
		queue.clear()
		var rings := ceili(reach/TILE)+1
		for tile: Vector2i in live.keys():
			if Vector2(home-tile).length()*TILE > reach+TILE*2.:
				live[tile].queue_free()
				live.erase(tile)
		if float(geography.height(xz)) > -2.0 and player.y - float(geography.height(xz)) <= reach + 10.0:
			for z in range(-rings,rings+1):
				for x in range(-rings,rings+1):
					var tile := home+Vector2i(x,z)
					if not live.has(tile) and Vector2(x,z).length()*TILE < reach+TILE*1.5:
						queue.append(tile)
			queue.sort_custom(func(a: Vector2i,b: Vector2i)->bool: return a.distance_squared_to(home)>b.distance_squared_to(home))
	if queue.is_empty() or player.y - geography.height(xz) > reach + 10.0: return
	# Keep work bounded on teleport. Build the tile underfoot before its neighbours.
	var until := Time.get_ticks_usec() + (1550 if compact else 2350)
	while not queue.is_empty() and Time.get_ticks_usec()<until:
		_grow_tile(queue.pop_back())

class Layout:
	var origin: Vector3
	var bounds := AABB()
	var grass: Array[Transform3D] = []
	var flowers: Array[Transform3D] = []
	var tint := PackedColorArray()
	var petals := PackedColorArray()

func _grow_tile(tile: Vector2i) -> void:
	var root := Node3D.new()
	add_child(root)
	live[tile] = root
	var data := layout(tile)
	if data.grass.is_empty(): return
	_batch(root,mesh,data.grass,data.tint,data.bounds,data.origin,reach+15.,"ForestGrassPatch")
	if not data.flowers.is_empty():
		_batch(root, blooms, data.flowers, data.petals, data.bounds, data.origin, reach + 15.0, "ForestFlowers")

func layout(tile: Vector2i) -> Layout:
	var data := Layout.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(tile)^872119
	var corner := Vector2(tile)*TILE
	var origin := geography.point(corner+Vector2.ONE*TILE*.5)
	data.origin = origin
	var grid := 20 if compact else 28
	var total := 0
	var max_y := mesh.get_aabb().end.y
	for i in grid*grid:
		var pos := corner + (Vector2(i%grid,floori(float(i)/grid))+Vector2(rng.randf_range(.09,.91),rng.randf_range(.09,.91)))*TILE/grid
		var point:= geography.point(pos)
		var meadow_w:= _meadow_weight(pos, point)
		if meadow_w < 0.12: continue
		var path := geography.road_clearance(pos)
		if path < 3.05 or rng.randf() > smoothstep(3.05, 4.85, path) * meadow_w: continue
		var forest:= float(geography.forest_weight(pos))
		var uv := pos / 209.0 + Vector2(.27,.38)
		var sample := brush.get_pixel(int(fposmod(uv.x,1.)*brush.get_width()),int(fposmod(uv.y,1.)*brush.get_height()))
		var pigment := Color(rng.randf(),rng.randf(),sample.r*.48+sample.g*.52,forest)
		var axes := Basis(Vector3.UP,rng.randf_range(0.,TAU))
		var step := total%5
		var height:= (knee + 0.014) / max_y if step % 2 == 1 else rng.randf_range(0.76, 1.16)
		var scale_xz:= rng.randf_range(0.88, 1.24)
		if step==4:
			height = rng.randf_range(1.12, 1.58)
			pigment.r = fposmod(.5+.24*sin(pos.x*1.7)+.24*sin(pos.y*1.3)+.13*pigment.r,1.)
		var at := point-origin-Vector3.UP*.014
		var t := Transform3D(axes.scaled(Vector3(scale_xz,height,scale_xz)),at)
		data.bounds = data.bounds.expand(at)
		if step==4:
			data.flowers.append(t)
			data.petals.append(pigment)
		else:
			data.grass.append(t)
			data.tint.append(pigment)
		total += 1
	return data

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
		var edge := smoothstep(4.35, 6.4, geography.road_clearance(position))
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
	# Photorealistic natural grass clump: slender, curved, 3-segment tapered blades
	# with varied height, outward parabolic droop, and subtle curved edge normals.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in count:
		var angle := float(index) * 2.399963 + 0.17 * sin(float(index) * 3.1)
		var forward := Vector3(cos(angle), 0.0, sin(angle))
		var across := Vector3(-forward.z, 0.0, forward.x)
		var spread := 0.035 + 0.095 * (float(index % 4) / 3.0)
		var root := forward * spread + across * (0.038 * sin(float(index) * 4.7))
		var height := 0.22 + 0.044 * float((index * 3) % 5) + (0.035 if index % 3 == 0 else 0.0)
		var lean := 0.14 + 0.052 * float((index * 2) % 4)
		var droop := 0.018 + 0.028 * float(index % 3)
		var w0 := 0.0155 + 0.0030 * float(index % 3)
		var w1 := w0 * 0.82
		var w2 := w0 * 0.48

		var p1 := root + Vector3.UP * (height * 0.40) + forward * (lean * 0.22)
		var p2 := root + Vector3.UP * (height * 0.78) + forward * (lean * 0.62)
		var tip := root + Vector3.UP * (height - droop) + forward * (lean * 1.12)

		var n_base := (Vector3.UP * 0.75 - forward * 0.55).normalized()
		var n_mid  := (Vector3.UP * 0.86 - forward * 0.36).normalized()
		var n_tip  := (Vector3.UP * 0.94 + forward * 0.18).normalized()
		# Slight cross-blade V-normal tilt lets sunlight catch blade ridges naturally.
		var n0_l := (n_base - across * 0.28).normalized()
		var n0_r := (n_base + across * 0.28).normalized()
		var n1_l := (n_mid - across * 0.24).normalized()
		var n1_r := (n_mid + across * 0.24).normalized()
		var n2_l := (n_mid * 0.5 + n_tip * 0.5 - across * 0.18).normalized()
		var n2_r := (n_mid * 0.5 + n_tip * 0.5 + across * 0.18).normalized()

		# Encode per-blade dry-tip variety in UV2.y (0..0.38, safely below flower threshold 0.45)
		var blade_var := Vector2(0.0, float((index * 7) % 10) * 0.036)
		var pts := [
			root - across * w0, root + across * w0,
			p1 - across * w1,   p1 + across * w1,
			p2 - across * w2,   p2 + across * w2,
			tip,
		]
		var nrms := [n0_l, n0_r, n1_l, n1_r, n2_l, n2_r, n_tip]
		var uvs := [
			Vector2(0.0, 0.0), Vector2(1.0, 0.0),
			Vector2(0.0, 0.38), Vector2(1.0, 0.38),
			Vector2(0.0, 0.74), Vector2(1.0, 0.74),
			Vector2(0.5, 1.0),
		]
		for v: int in [0, 1, 3, 0, 3, 2, 2, 3, 5, 2, 5, 4, 4, 5, 6]:
			surface.set_uv(uvs[v])
			surface.set_uv2(blade_var)
			surface.set_normal(nrms[v])
			surface.add_vertex(pts[v])
	surface.index()
	return surface.commit()


static func _daisies(count: int) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var angle := 2.39996 * float(i) + 0.4
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-direction.z, 0.0, direction.x)
		var root := direction * (0.04 + 0.055 * float(i))
		var centre := root + direction * 0.062 + Vector3.UP * (0.21 + 0.038 * float(i))
		_triangle(surface, root - side * 0.0045, root + side * 0.0045, centre, 0.0, 0.0, 1.0)
		for j in 6:
			var phi := TAU * float(j) / 6.0 + angle
			var radial := Vector3(cos(phi), 0.14 + direction.z * 0.10, sin(phi))
			var tangent := Vector3(-sin(phi), 0.0, cos(phi))
			var tip := centre + radial * 0.042
			var left := centre + radial * 0.024 - tangent * 0.011
			var right := centre + radial * 0.026 + tangent * 0.011
			_triangle(surface, centre, left, tip, 0.65, 1.0, 1.0)
			_triangle(surface, centre, right, tip, 0.65, 1.0, 1.0)
			var next := phi + TAU / 6.0
			var pivot := centre + Vector3.UP * 0.004
			_triangle(surface, pivot, pivot + radial * 0.012, pivot + Vector3(cos(next), 0.0, sin(next)) * 0.012, 1.0, 1.0, 1.0)
	surface.index()
	return surface.commit()


static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, part: float,
		base_flex: float, tip_flex: float) -> void:
	var points := [a,b,c]
	for index in 3:
		surface.set_normal(Vector3.UP)
		surface.set_uv(Vector2(.5, base_flex if index < 2 else tip_flex))
		surface.set_uv2(Vector2(part,1. if index==2 and part>.45 and part<.9 else 0.))
		surface.add_vertex(points[index])
