extends Node3D

const Geography = preload("res://scripts/env/landscape.gd")

## Summer woodland across the shared atlas. Only visible neighbourhoods are
## submitted. Overlapping near/middle tiles refer to the same lattice trees.
const WORLD_MIN := Vector2(-8500., -5700.)
const WORLD_SIZE := Vector2(12000., 10000.)
const FOREST := Vector2(-3200., 1100.)
const SHRINE := Vector2(2040., 630.)
const CLOSE_STEP := 12.5
const MAT := preload("res://shaders/regional_foliage.gdshader")
const SPRIG := preload("res://canopy_sprigs.png")
const BARK := preload("res://forest_bark.webp")
const DARK := Color("#41493c")
const LIT := Color("#929979")
const FIR_DARK := Color("#39463f")
const FIR_LIT := Color("#7b8876")

var camera: Camera3D
var geo: Geography
var compact := false
var woodland := FastNoiseLite.new()
var breaks := FastNoiseLite.new()
var meshes: Array = []
var ranges: Array[Vector4] = []
var spans: Array[int] = [8, 18, 16]
var far_step := 49.
var eye := Vector2(INF, INF)
var eye_altitude := -100000.
var active: Dictionary = {}
var queue: Array = []
var wanted: Dictionary = {}
var pool: Array[MultiMeshInstance3D] = []
var work_key := Vector3i(-1, -1, -1)
var row := 0
var instance_data: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
var counts := PackedInt32Array([0, 0])
var lowest := PackedFloat32Array([INF, INF])
var highest := PackedFloat32Array([-INF, -INF])

func configure(view: Camera3D, geography: Geography, low: bool) -> void:
	camera = view
	geo = geography
	compact = low
	far_step = 61. if compact else 49.
	for buffer in instance_data:
		buffer.resize(18 * 18 * 16)
	woodland.seed = 7583
	woodland.frequency = .0017
	woodland.fractal_octaves = 3
	breaks.seed = 4657
	breaks.frequency = .0084
	breaks.fractal_octaves = 2
	var blend_near := Vector2(53, 71) if compact else Vector2(75, 97)
	var middle_end := Vector2(365, 425) if compact else Vector2(510, 610)
	ranges = [
		Vector4(0., 0., blend_near.x, blend_near.y),
		Vector4(blend_near.x, blend_near.y, middle_end.x, middle_end.y),
		Vector4(middle_end.x - 100., middle_end.y - 90., 18000., 19000.)
	]
	for level in 3:
		var material := ShaderMaterial.new()
		material.shader = MAT
		material.set_shader_parameter("range_m", ranges[level])
		material.set_shader_parameter("detail_level", level)
		material.set_shader_parameter("compact_profile", compact)
		material.set_shader_parameter("sprigs", SPRIG)
		material.set_shader_parameter("bark", BARK)
		meshes.append([_build_mesh(level, false, material), _build_mesh(level, true, material)])
	set_process(true)

func _process(_dt: float) -> void:
	if not is_instance_valid(camera) or geo == null:
		return
	var p := Vector2(camera.global_position.x, camera.global_position.z)
	var altitude := camera.global_position.y
	if p.distance_squared_to(eye) > 40. * 40. or absf(eye_altitude - altitude) > 70.:
		_update_tiles(p, altitude)
	var deadline := Time.get_ticks_usec() + (880 if compact else 1320)
	while Time.get_ticks_usec() < deadline:
		if work_key.z < 0:
			if queue.is_empty():
				break
			work_key = queue.pop_back()[1]
			row = 0
		_scatter_row(work_key, row)
		row += 1
		if row == spans[work_key.z]:
			_commit_tile(work_key)
			work_key = Vector3i(-1, -1, -1)

func _size(level: int) -> float:
	return spans[level] * (far_step if level == 2 else CLOSE_STEP)

func _update_tiles(p: Vector2, altitude: float) -> void:
	eye = p
	eye_altitude = altitude
	wanted.clear()
	queue.clear()
	# Relief can rise ahead of an airborne camera. Keep middle tiles until it
	# is well clear of adjacent hills, then leave the whole-region layer only.
	var above_ground := maxf(0., altitude - float(geo.height(p)))
	var horizon := clampf((3200. if compact else 4600.) + above_ground * 3., 3000., 15650.)
	for level in 3:
		if level < 2 and above_ground > ranges[level].w + 280.:
			continue
		var reach := horizon if level == 2 else ranges[level].w
		var size := _size(level)
		var half_diag := size * .7072
		var radius := reach + half_diag + 45.
		var first := Vector2i(((p - WORLD_MIN - Vector2.ONE * radius) / size).floor()).max(Vector2i.ZERO)
		var last := Vector2i(((p - WORLD_MIN + Vector2.ONE * radius) / size).floor())
		last = last.min(Vector2i((WORLD_SIZE / size).ceil()) - Vector2i.ONE)
		for z in range(first.y, last.y + 1):
			for x in range(first.x, last.x + 1):
				var tile_id := Vector3i(x, z, level)
				var center := WORLD_MIN + (Vector2(x, z) + Vector2(.5, .5)) * size
				var distance_m := p.distance_to(center)
				if distance_m > radius:
					continue
				wanted[tile_id] = true
				if active.has(tile_id) or tile_id == work_key:
					continue
				# Always fill the immediate ground coverage before the horizon.
				var rank := maxf(0., distance_m - half_diag) + level * (28. if level < 2 else 250.)
				queue.append([rank, tile_id])
	for key: Vector3i in active.keys():
		if not wanted.has(key):
			for batch: MultiMeshInstance3D in active[key]:
				batch.visible = false
				batch.multimesh.visible_instance_count = 0
				pool.append(batch)
			active.erase(key)
	if work_key.z >= 0 and not wanted.has(work_key):
		_clear_work()
		work_key = Vector3i(-1, -1, -1)
	queue.sort_custom(func(a, b): return a[0] > b[0])

func _clear_work() -> void:
	for species in 2:
		counts[species] = 0
		lowest[species] = INF
		highest[species] = -INF


class TreePlacement:
	var origin: Vector3
	var scale3: Vector3
	var angle: float
	var species: int
	var pigment: float
	var tint: float

const Volumes = preload("res://scripts/env/tree_volumes.gd")
var templates: Array[Volumes] = [Volumes.new(), Volumes.new()]
var recording: Volumes
var contact_cells: Dictionary = {}

func _tree(ix: int, iz: int, far_tree: bool) -> TreePlacement:
	if ix<0 or iz<0: return null
	var spacing := far_step if far_tree else CLOSE_STEP
	var seed_value := _hash(ix + iz * 16381 + (97315 if far_tree else 0))
	var jitter := Vector2(float(seed_value & 65535), float((seed_value >> 15) & 65535)) / 65535.
	var p := WORLD_MIN + (Vector2(ix, iz) + .08 * Vector2.ONE + jitter * .84) * spacing
	if p.x > WORLD_MIN.x + WORLD_SIZE.x or p.y > WORLD_MIN.y + WORLD_SIZE.y:
		return null
	var elevation := float(geo.height(p))
	var mountain := smoothstep(1700.,3200.,-p.y)*smoothstep(1100.,3200.,-p.x)
	var timberline := 1080.+mountain*290.
	if elevation < (2.8 if far_tree else 1.2) or elevation > timberline:
		return null
	# Leave surveyed paths and the three handcrafted foregrounds legible.
	var forest_local := p - FOREST
	if absf(forest_local.x) < 122. and absf(forest_local.y) < 100.:
		return null
	var shrine_local := p - SHRINE
	if absf(shrine_local.x - 3.) < 66. and absf(shrine_local.y + 9.) < 73.:
		return null
	if p.distance_squared_to(geo.lake_spawn) < 42. * 42.:
		return null
	if p.x > -3700. and p.x < 2350. and p.y > 100. and p.y < 1800.:
		if float(geo.path_distance(p)) < (10.8 if far_tree else 5.8):
			return null
	var patch := woodland.get_noise_2dv(p)
	var relief_patch := breaks.get_noise_2dv(p)
	var forest := float(geo.forest_weight(p))
	# Western wooded slopes, broken central meadows, and lakeside groves.
	var west := smoothstep(500., 3100., -p.x) * smoothstep(-2200., 750., p.y)
	var riparian := 1. - smoothstep(12., 75., elevation)
	var open_east := smoothstep(-1600., 2200., p.x) * (1. - forest)
	var probability := clampf(.32 + .35 * west + .47 * forest + .15 * riparian + patch * 1.05 + relief_patch * .28 - open_east * .18, .015, .98)
	probability *= 1. - smoothstep(640.+mountain*180.,timberline,elevation)
	var noise := _hash(seed_value)
	if float(noise & 65535) / 65535. > probability:
		return null
	if elevation > 180.:
		var slope := absf(float(geo.height(p + Vector2(6., 7.))) - elevation) / 9.22
		if slope > 1.03:
			return null
	var variation := _hash(noise)
	var species := int(float((noise >> 15) & 65535) / 65535. < clampf(.045 + smoothstep(85., 680., elevation) * .71 + maxf(0., -patch) * .23, .045, .85))
	var s := float(variation & 65535) / 65535.
	var h := lerpf(8.7, 17.5, s) + 2.4 * forest
	h *= 1.-.48*mountain*smoothstep(690.,1340.,elevation)
	var width := h * (.85 + .31 * jitter.x)
	if far_tree:
		# A distant mesh describes several adjoining crowns in a stand.
		width = spacing * lerpf(.63, 1.03, s)
	var scale3 := Vector3(width, h * (1.10 if species == 1 else 1.), width * (.86 + .20 * jitter.y))
	var angle := TAU * float((variation >> 15) & 65535) / 65535.
	var tint := clampf(.42 * patch + .38 * s + .46 * relief_patch, -.35, .53)
	# Use the spare instance channel for pigment family, equally at all LODs.
	var pigment := .13
	var grove := patch * .64 + relief_patch * .36
	var valley_crop := (1. - smoothstep(440., 1780., absf(p.y + 340.))) * smoothstep(-4800., -200., p.x)
	if forest > .55 and (s < .65 or grove < -.09):
		pigment = .42
		if grove < -.19 and s > .70: pigment = .96
	elif s < .32 + valley_crop * .25 and grove > -.14:
		pigment = .70
	elif s < .26 or species == 1:
		pigment = .42
	elif species == 0 and s > .92 and grove > .14:
		pigment = .96
	var tree := TreePlacement.new()
	tree.origin = Vector3(p.x,elevation-.22,p.y)
	tree.scale3 = scale3
	tree.angle = angle
	tree.species = species
	tree.tint = tint
	tree.pigment = pigment
	return tree

func nearby_tree(cell: Vector2i) -> TreePlacement:
	if not contact_cells.has(cell):
		if contact_cells.size()>=512: contact_cells.clear()
		contact_cells[cell] = _tree(cell.x,cell.y,false)
	return contact_cells[cell]

func tree_contact(a: Vector3, b: Vector3, radius: float) -> Vector4:
	var best := Volumes.MISS
	if minf(a.y,b.y)>1400. or a.distance_squared_to(b)<1e-12: return best
	var start := Vector2(a.x,a.z)
	var finish := Vector2(b.x,b.z)
	# Largest broadleaf extends under 16 m from its lattice position.
	var margin := Vector2.ONE*(16.+radius)
	var lo := Vector2i(((start.min(finish)-WORLD_MIN-margin)/CLOSE_STEP).floor())
	var hi := Vector2i(((start.max(finish)-WORLD_MIN+margin)/CLOSE_STEP).floor())
	for ix in range(lo.x,hi.x+1):
		for iz in range(lo.y,hi.y+1):
			var tree := nearby_tree(Vector2i(ix,iz))
			if not tree: continue
			if minf(a.y,b.y)>tree.origin.y+tree.scale3.y*1.12+radius or maxf(a.y,b.y)<tree.origin.y-radius-1.: continue
			var yaw := Basis(Vector3.UP,tree.angle)
			var local_a := (a-tree.origin)*yaw/tree.scale3
			var local_b := (b-tree.origin)*yaw/tree.scale3
			var pad := Vector3.ONE*radius/tree.scale3
			var bounds := AABB(Vector3(-.66,-.09,-.66)-pad,Vector3(1.32,1.22,1.32)+pad*2.)
			if not bounds.has_point(local_a) and bounds.intersects_segment(local_a,local_b)==null: continue
			var hit := templates[tree.species].sweep(local_a,local_b-local_a,pad)
			if hit.w < best.w:
				var n := (yaw*(Vector3(hit.x,hit.y,hit.z)/tree.scale3)).normalized()
				best = Vector4(n.x,n.y,n.z,hit.w)
	return best

func _scatter_row(key: Vector3i, local_z: int) -> void:
	var level := key.z
	var span := spans[level]
	var iz := key.y * span + local_z
	var cell_origin := WORLD_MIN + Vector2(key.x, key.y) * _size(level)
	for local_x in span:
		var ix := key.x * span + local_x
		var tree := _tree(ix,iz,level==2)
		if not tree: continue
		var species := tree.species
		var scale3 := tree.scale3
		var angle := tree.angle
		# Godot stores three transform rows followed by four colour components.
		# Packing them while scattering keeps the final renderer submission O(1).
		var buffer := instance_data[species]
		var at := counts[species] * 16
		var co := cos(angle)
		var si := sin(angle)
		buffer[at] = co * scale3.x
		buffer[at + 2] = si * scale3.z
		buffer[at + 3] = tree.origin.x - cell_origin.x
		buffer[at + 5] = scale3.y
		buffer[at + 7] = tree.origin.y
		buffer[at + 8] = -si * scale3.x
		buffer[at + 10] = co * scale3.z
		buffer[at + 11] = tree.origin.z - cell_origin.y
		buffer[at + 12] = .89 + .16 * tree.tint
		buffer[at + 13] = .95 + .055 * tree.tint
		buffer[at + 14] = .89 - .08 * tree.tint
		buffer[at + 15] = tree.pigment
		counts[species] += 1
		lowest[species] = minf(lowest[species], tree.origin.y)
		highest[species] = maxf(highest[species], tree.origin.y)

func _hash(n: int) -> int:
	var k := ((n ^ (n >> 16)) * 73244475) & 0x7fffffff
	k = ((k ^ (k >> 16)) * 73244475) & 0x7fffffff
	return k ^ (k >> 16)

func _commit_tile(key: Vector3i) -> void:
	var nodes: Array[MultiMeshInstance3D] = []
	for species in 2:
		var count := counts[species]
		if count == 0:
			continue
		var batch: MultiMeshInstance3D
		if pool.is_empty():
			batch = MultiMeshInstance3D.new()
			batch.multimesh = MultiMesh.new()
			batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			batch.multimesh.use_colors = true
			add_child(batch)
		else:
			batch = pool.pop_back()
		var mm := batch.multimesh
		mm.mesh = meshes[key.z][species]
		if mm.instance_count < count:
			mm.instance_count = mini(324, nearest_po2(count))
		mm.buffer = instance_data[species].slice(0, mm.instance_count * 16)
		var base2 := WORLD_MIN + Vector2(key.x, key.y) * _size(key.z)
		batch.position = Vector3(base2.x, 0., base2.y)
		var tile := _size(key.z)
		mm.custom_aabb = AABB(Vector3(-36., lowest[species] - 5., -36.), Vector3(tile + 72., highest[species] - lowest[species] + 42., tile + 72.))
		mm.visible_instance_count = count
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if key.z == 0 and not compact else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.visible = true
		nodes.append(batch)
	active[key] = nodes
	_clear_work()

# A shared one-surface mesh per tree, including bark, leaf masses and close
# foliage cutouts. The round broadleaf and layered cedar have distinct skylines.
func _build_mesh(level: int, cedar: bool, material: Material) -> ArrayMesh:
	recording = templates[int(cedar)] if level==0 else null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	if level == 2:
		# Four or five crowns meet unevenly, catching light at different heights.
		for i in 4:
			var a := 2.4 * i + .37
			var center := Vector3(cos(a) * .27, .57 + sin(a * 1.6) * .095, sin(a) * .22)
			if cedar:
				_conifer_skirt(st, center, .235, .52, 5, i, true)
			else:
				_crown(st, center, Vector3(.31, .26, .21), 7, 3, i, DARK, LIT)
		if cedar:
			_conifer_skirt(st, Vector3(0., .63, 0.), .23, .55, 5, 4, true)
		else:
			_crown(st, Vector3(.03, .79, .01), Vector3(.30, .22, .29), 7, 3, 4, DARK, LIT)
	else:
		var near_tree := level == 0
		var root := Vector3(0., -.04, 0.)
		var collar := Vector3(-.014, .12, .009)
		var trunk_sides := 8 if near_tree and not compact else (6 if near_tree else 5)
		if near_tree:
			var flare := .056 if cedar else .069
			_branch(st, root, collar, flare, .040, trunk_sides)
			root = collar
			for i in (4 if compact else 5):
				var theta := .7 + i * TAU / (4. if compact else 5.)
				var reach := .102 + .033 * sin(i * 2.3 + .3)
				var spur := Vector3(cos(theta) * reach, -.017, sin(theta) * reach)
				_branch(st, collar * .68, spur, .025, .005, 4)
		if cedar:
			_branch(st, root, Vector3(.005, .65, -.012), .040, .015, trunk_sides)
			for i in (6 if near_tree else 4):
				var t := float(i) / (5. if near_tree else 3.)
				var c := Vector3(sin(i * 1.8) * .021, lerpf(.24, .84, t), cos(i * 2.8) * .022)
				var edge_sides := 9 if near_tree and not compact else (8 if near_tree else 7)
				_conifer_skirt(st, c, lerpf(.295, .105, t), lerpf(.49, .26, t), edge_sides, i, false, near_tree and not compact and i < 2)
				if near_tree:
					# Fingered branch tips break up the stacked silhouette at close range.
					var tips := 4 if compact else 7
					for j in tips:
						var phi := j*TAU/tips+i*2.4
						var spread := Vector3(cos(phi),0.,sin(phi))
						var tip := c+spread*lerpf(.285,.095,t)+Vector3.UP*lerpf(.13,.058,t)
						_leaf_card(st,tip,(spread+Vector3.UP*.3).normalized(),lerpf(.067,.031,t),FIR_LIT,j%4,phi*.17)
		else:
			var fork := Vector3(.04, .36, -.012)
			var heart := Vector3(.012, .71, .036)
			_branch(st, root, fork, .041, .025, trunk_sides)
			_branch(st, fork, heart, .026, .013, trunk_sides)
			for i in 7:
				var phi := .27 + i * 2.4
				var f := float(i) / 6.
				var direction := Vector3(cos(phi), 0., sin(phi))
				var center := fork.lerp(heart, f) + direction * lerpf(.262, .075, f) + Vector3.UP * lerpf(.19, .16, f)
				if i == 6:
					center = Vector3(.01, .898, .033)
				var radius := Vector3(.222 + .014 * cos(phi), .125 + .015 * f, .19) * (1. + .17 * sin(i * 5.4))
				var tint := LIT.lerp(Color("#afa959"), .08 + .11 * sin(i * 1.2))
				var side_count := 9 if near_tree and not compact else (7 if near_tree else 5)
				var rows := 4 if near_tree and not compact else (3 if near_tree else 2)
				_crown(st, center, radius * (1. if near_tree else 1.06), side_count, rows, i, DARK, tint)
				if near_tree or i % 2 == 0:
					var joint := fork.lerp(heart, f * .64) + direction * .12 + Vector3.UP * .042
					_branch(st, fork.lerp(heart, f * .44), joint, .018, .011, 5 if not compact else 4)
					_branch(st, joint, center - Vector3.UP * radius.y * .25, .011, .004, 4)
					if near_tree and i < (2 if compact else 4):
						var offshoot := center + direction.rotated(Vector3.UP, .77) * .15 + Vector3.DOWN * .033
						_branch(st, joint, offshoot, .007, .0028, 4)
						_crown(st, offshoot, Vector3(.114, .074, .104), 5, 2, i + 7, DARK, tint)
				if near_tree:
					var leaf_count := 8 if compact else 10
					for j in leaf_count:
						var a := j * 2.39996 + phi
						var y := .92 - 1.75 * (j + .5) / leaf_count
						var r := sqrt(1. - y * y)
						var face := Vector3(cos(a) * r, y, sin(a) * r)
						var col := DARK.lerp(tint, .54 + y * .28)
						var n := (face + Vector3.UP * .43).normalized()
						_leaf_card(st, center + radius * face * 1.10, n, .079 + .034 * sin(a), col, (j + i) % 4, a)
	st.index()
	return st.commit()

func _vertex(st: SurfaceTool, p: Vector3, n: Vector3, col: Color, kind: float, uv: Vector2) -> void:
	st.set_color(col)
	st.set_normal(n)
	st.set_uv(uv)
	st.set_uv2(Vector2(kind, 0.))
	st.add_vertex(p)

func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color, kind: float) -> void:
	if (b - a).cross(c - a).dot(n) > 0.:
		_vertex(st, c, n, col, kind, Vector2.ZERO)
		_vertex(st, b, n, col, kind, Vector2.ZERO)
	else:
		_vertex(st, b, n, col, kind, Vector2.ZERO)
		_vertex(st, c, n, col, kind, Vector2.ZERO)
	_vertex(st, a, n, col, kind, Vector2.ZERO)

func _branch(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, sides: int) -> void:
	if recording: recording.add_branch(a,b,maxf(ra,rb))
	var axis := a.direction_to(b)
	var tangent := axis.cross(Vector3.FORWARD if absf(axis.y) > .8 else Vector3.UP).normalized()
	var bitangent := axis.cross(tangent)
	for i in sides:
		var angle := TAU * i / sides
		var end := TAU * (i + 1) / sides
		var u := tangent * cos(angle) + bitangent * sin(angle)
		var v := tangent * cos(end) + bitangent * sin(end)
		var n := (u + v).normalized()
		var col := Color("#5b4d3a").lerp(Color("#89785a"), .53 + .3 * n.x)
		_face(st, a + u * ra, a + v * ra, b + v * rb, n, col, 0.)
		_face(st, a + u * ra, b + v * rb, b + u * rb, n, col, 0.)

func _crown(st: SurfaceTool, center: Vector3, radius: Vector3, sides: int, rows: int, variant: int, dark: Color, lit: Color) -> void:
	if recording: recording.add_crown(center,radius*1.12)
	var pos := PackedVector3Array()
	var norm := PackedVector3Array()
	var colors := PackedColorArray()
	for j in range(rows + 1):
		var t := PI * j / rows
		for i in sides:
			var az := TAU * i / sides + .25 * (j % 2) + variant * .6
			var dir := Vector3(cos(az) * sin(t), cos(t), sin(az) * sin(t))
			var folds := .13 * sin(az * 3. + variant + j * .85) + .06 * cos(az * 2. - variant)
			var rim := sin(t)
			pos.append(center + dir * radius * (1. + folds * rim)
					+ Vector3.UP * (.10 * radius.y * rim * cos(az * 3. + variant)))
			var n := (dir / radius).normalized()
			norm.append((n+Vector3.UP*.31).normalized())
			var index := clampf(.52 + .41 * n.y - .12 * n.x + .08 * n.z + folds, 0., 1.)
			colors.append(dark.lerp(lit, index))
	for j in rows:
		for i in sides:
			var a := j * sides + i
			var b := j * sides + (i + 1) % sides
			var c := b + sides
			var d := a + sides
			# Spherical parametrisation is clockwise when viewed from outside.
			if j > 0:
				for k: int in [a, c, b]:
					_vertex(st, pos[k], norm[k], colors[k], .5, Vector2.ZERO)
			if j + 1 < rows:
				for k: int in [a, d, c]:
					_vertex(st, pos[k], norm[k], colors[k], .5, Vector2.ZERO)

func _conifer_skirt(st: SurfaceTool, base: Vector3, r: float, h: float, sides: int, variant: int, grove: bool, tiered: bool = false) -> void:
	# Layer asymmetrical boughs with rounded shoulders, including in skyline LOD.
	var extent := Vector3(r*1.03,h*.40,r*.90)
	var offset := Vector3(.17*r*cos(variant),h*.36,.19*r*sin(variant))
	_crown(st,base+offset,extent,maxi(6,sides),3,variant,FIR_DARK,FIR_LIT)
	if tiered:
		var spur := Vector3(cos(variant*2.4)*r*.6,h*.32,sin(variant*2.4)*r*.62)
		_crown(st,base+spur,extent*.64,6,3,variant+2,FIR_DARK,FIR_LIT)

func _leaf_card(st: SurfaceTool, c: Vector3, n: Vector3, r: float, col: Color, tile: int, roll: float) -> void:
	var lateral := n.cross(Vector3.UP).normalized()
	if lateral.length_squared() < .1:
		lateral = Vector3.RIGHT
	lateral = lateral.rotated(n, roll) * r
	var up := lateral.normalized().cross(n) * r
	var pos := [c - lateral - up, c + lateral - up, c + lateral + up, c - lateral + up]
	var base := Vector2(tile % 2, tile >> 1) * .5
	var uv := [base + Vector2(.006, .494), base + Vector2(.494, .494), base + Vector2(.494, .006), base + Vector2(.006, .006)]
	for i: int in [0, 1, 2, 0, 2, 3]:
		_vertex(st, pos[i], n, col, 1., uv[i])
