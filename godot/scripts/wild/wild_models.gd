extends RefCounted

const MeshUpload = preload("res://scripts/mobile/mesh_upload.gd")
## Procedural low-poly meshes for the wild yokai and their drops. Models face -Z.
## Vertex colour: r region/15, g sway weight, b lift weight, a outline width.
## Regions: 0 skin, 1 hair, 2 dress, 3 white frill, 4 ribbon, 5 iris, 6 eye light, 7 shoes,
## 8 sunflower disc, 9 petal, 10 leaf, 11 mouth, 12 back petals.
enum Region { SKIN, HAIR, DRESS, FRILL, RIBBON, IRIS, GLINT, SHOE, DISC, PETAL, LEAF, MOUTH, BACK_PETAL }
const TOON := preload("res://shaders/wild/npr_toon.gdshader")
const OUTLINE := preload("res://shaders/wild/npr_outline.gdshader")
const WING := preload("res://shaders/wild/npr_wing.gdshader")
const KEDAMA_CORE := preload("res://shaders/wild/kedama_core.gdshader")
const KEDAMA_FLUFF := preload("res://shaders/wild/kedama_fluff.gdshader")
const PHANTOM := preload("res://shaders/wild/phantom.gdshader")
const LOOT := preload("res://shaders/wild/wild_loot.gdshader")
const PILLAR := preload("res://shaders/wild/wild_pillar.gdshader")
const MOTES := preload("res://shaders/wild/wild_motes.gdshader")
const WING_HINGE := Vector3(.035, .16, .07)
static var _cache: Dictionary = {}

## Collects vertices and fixes triangle winding from the authored normals, so every
## primitive below can list corners in any order and still face outward.
class Builder:
	var st := SurfaceTool.new()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func vert(p: Vector3, n: Vector3, c: Color, uv := Vector2.ZERO, uv2 := Vector2.ZERO) -> int:
		st.set_color(c)
		st.set_normal(n)
		st.set_uv(uv)
		st.set_uv2(uv2)
		st.add_vertex(p)
		points.append(p)
		normals.append(n)
		return points.size() - 1

	func tri(a: int, b: int, c: int) -> void:
		var facing := (points[b] - points[a]).cross(points[c] - points[a])
		# Godot treats clockwise triangles as front faces.
		if facing.dot(normals[a] + normals[b] + normals[c]) > 0.0:
			var swap := b
			b = c
			c = swap
		st.add_index(a)
		st.add_index(b)
		st.add_index(c)

	func quad(a: int, b: int, c: int, d: int) -> void:
		tri(a, b, c)
		tri(a, c, d)

	func commit(into: ArrayMesh = null) -> ArrayMesh:
		return MeshUpload.commit(st, into)

static func paint(region: int, sway := 0.0, lift := 0.0, outline := 1.0) -> Color:
	return Color(region / 15.0, sway, lift, outline)

static func ellipsoid(b: Builder, centre: Vector3, radii: Vector3, colour: Color, rings := 10, segments := 14,
		orient := Basis.IDENTITY, keep := Callable(), shade := Callable()) -> void:
	var start := b.points.size()
	for ring in rings + 1:
		var theta := PI * ring / rings
		for segment in segments + 1:
			var phi := TAU * segment / segments
			var unit := Vector3(sin(theta) * cos(phi), cos(theta), sin(theta) * sin(phi))
			var local := unit * radii
			var n := orient * (unit / radii).normalized()
			var c: Color = colour if not shade.is_valid() else shade.call(local, colour)
			b.vert(centre + orient * local, n.normalized(), c, Vector2(local.x / maxf(radii.x, .001), local.y / maxf(radii.y, .001)))
	for ring in rings:
		for segment in segments:
			var a := start + ring * (segments + 1) + segment
			var below := a + segments + 1
			if keep.is_valid():
				var mid := (b.normals[a] + b.normals[below + 1]).normalized()
				if not keep.call(orient.inverse() * mid):
					continue
			if ring > 0:
				b.tri(a, below, a + 1)
			if ring < rings - 1:
				b.tri(a + 1, below, below + 1)

## A tapered tube along a polyline, capped at both ends. Colour may vary along it.
static func tube(b: Builder, path: Array, radii: Array, colours: Array, sides := 7) -> void:
	var count := path.size()
	var start := b.points.size()
	var reference := Vector3.UP
	for i in count:
		var p: Vector3 = path[i]
		var ahead: Vector3 = (path[mini(i + 1, count - 1)] - path[maxi(i - 1, 0)]).normalized()
		if absf(ahead.dot(reference)) > .92:
			reference = Vector3.FORWARD
		var side := ahead.cross(reference).normalized()
		var up := side.cross(ahead).normalized()
		var r: float = radii[i]
		var c: Color = colours[mini(i, colours.size() - 1)]
		for j in sides:
			var angle := TAU * j / sides
			var n := side * cos(angle) + up * sin(angle)
			b.vert(p + n * r, n, c)
	for i in count - 1:
		for j in sides:
			var a := start + i * sides + j
			var next := start + i * sides + (j + 1) % sides
			b.quad(a, next, next + sides, a + sides)
	for end in 2:
		var ring := start + (0 if end == 0 else (count - 1) * sides)
		var tip: Vector3 = path[0 if end == 0 else count - 1]
		var out: Vector3 = (path[0] - path[1]).normalized() if end == 0 else (path[count - 1] - path[count - 2]).normalized()
		var r_end: float = radii[0 if end == 0 else count - 1]
		var centre := b.vert(tip + out * r_end * .6, out, colours[0 if end == 0 else colours.size() - 1])
		for j in sides:
			b.tri(centre, ring + j, ring + (j + 1) % sides)

## Revolves (radius, height) pairs about local Y. `ruffle` scallops the outline.
static func lathe(b: Builder, centre: Vector3, profile: Array, colours: Array, segments := 20,
		lobes := 0, ruffle := 0.0, sway: Array = [], double := true) -> void:
	for face in (2 if double else 1):
		var start := b.points.size()
		var flip := -1.0 if face == 1 else 1.0
		for i in profile.size():
			var rh: Vector2 = profile[i]
			var t := float(i) / maxf(1.0, profile.size() - 1)
			var prev: Vector2 = profile[maxi(i - 1, 0)]
			var next: Vector2 = profile[mini(i + 1, profile.size() - 1)]
			var slope := next - prev
			var c: Color = colours[mini(i, colours.size() - 1)]
			if not sway.is_empty():
				c.g = sway[mini(i, sway.size() - 1)]
			for j in segments + 1:
				var phi := TAU * j / segments
				var r := rh.x * (1.0 + ruffle * t * t * sin(phi * lobes))
				var radial := Vector3(cos(phi), 0.0, sin(phi))
				var n := (radial * -slope.y + Vector3.UP * slope.x).normalized()
				if n.is_zero_approx():
					n = radial
				if n.dot(radial) < -.01:
					n = -n
				n *= flip
				b.vert(centre + radial * r + Vector3.UP * rh.y, n, c)
		for i in profile.size() - 1:
			for j in segments:
				var a := start + i * (segments + 1) + j
				b.quad(a, a + 1, a + segments + 2, a + segments + 1)

static func flat_quad(b: Builder, origin: Vector3, u: Vector3, v: Vector3, c: Color) -> void:
	var n := u.cross(v).normalized()
	var a := b.vert(origin - v * .5, n, c, Vector2(0, 0))
	var d := b.vert(origin + v * .5, n, c, Vector2(0, 1))
	var e := b.vert(origin + u + v * .5, n, c, Vector2(1, 1))
	var f := b.vert(origin + u - v * .5, n, c, Vector2(1, 0))
	b.quad(a, d, e, f)

static func _cached(key: String, maker: Callable) -> Variant:
	if not _cache.has(key):
		if (OS.has_feature("android") or "--native-ui" in OS.get_cmdline_user_args()) and key.is_valid_filename():
			var path := "res://android_meshes/%s.res" % key
			if ResourceLoader.exists(path, "ArrayMesh"):
				_cache[key] = load(path)
				return _cache[key]
		_cache[key] = maker.call()
	return _cache[key]

## Materials ---------------------------------------------------------------------
static func toon_material(lift := false) -> ShaderMaterial:
	return _cached("toon%d" % int(lift), func() -> ShaderMaterial:
		var outline := ShaderMaterial.new()
		outline.shader = OUTLINE
		outline.set_shader_parameter("lift_mode", lift)
		var body := ShaderMaterial.new()
		body.shader = TOON
		body.set_shader_parameter("lift_mode", lift)
		body.next_pass = outline
		return body)

static func wing_material(elite := false) -> ShaderMaterial:
	return _cached("wing%d" % int(elite), func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = WING
		m.set_shader_parameter("hinge", WING_HINGE)
		m.set_shader_parameter("flap_rate", 6.5 if elite else 24.0)
		m.set_shader_parameter("flap_amp", .34 if elite else .42)
		m.set_shader_parameter("glow", 1.6 if elite else 1.0)
		return m)

static func simple_material(shader: Shader) -> ShaderMaterial:
	return _cached(shader.resource_path, func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = shader
		return m)

## Fairies -------------------------------------------------------------------------
static func fairy() -> ArrayMesh:
	return _cached("fairy", func() -> ArrayMesh: return _fairy_mesh(false))

static func sunflower_fairy() -> ArrayMesh:
	return _cached("sunflower", func() -> ArrayMesh: return _fairy_mesh(true))

static func _fairy_mesh(elite: bool) -> ArrayMesh:
	var b := Builder.new()
	var skin := paint(Region.SKIN)
	var hair := paint(Region.HAIR)
	var frill := paint(Region.FRILL)
	var dress := paint(Region.DRESS)
	var ribbon := paint(Region.RIBBON)
	# Head, face and hair. The cap leaves a window for the face.
	ellipsoid(b, Vector3(0, .30, 0), Vector3(.135, .136, .128), skin, 12, 16)
	for s in [-1.0, 1.0]:
		var turn := Basis(Vector3.UP, -s * .36)
		ellipsoid(b, Vector3(s * .048, .287, -.110), Vector3(.025, .036, .011), paint(Region.IRIS, 0, 0, 0), 6, 8, turn)
		ellipsoid(b, Vector3(s * .043, .300, -.121), Vector3(.008, .010, .004), paint(Region.GLINT, 0, 0, 0), 4, 6, turn)
	ellipsoid(b, Vector3(0, .232, -.121), Vector3(.012, .0045, .004), paint(Region.MOUTH, 0, 0, 0), 4, 6)
	var cap_keep := func(n: Vector3) -> bool: return not (n.z < -.30 and n.y < .34 and absf(n.x) < .80)
	ellipsoid(b, Vector3(0, .318, .008), Vector3(.150, .152, .147), hair, 12, 18, Basis.IDENTITY, cap_keep)
	for i in 6:
		var x := -.095 + i * .038
		var drop := .315 + .012 * sin(i * 2.7)
		tube(b, [Vector3(x * .9, .415, -.105), Vector3(x * 1.04, .365, -.138), Vector3(x * 1.12, drop, -.141)],
			[.034, .026, .007], [paint(Region.HAIR, .15)], 6)
	var hair_drop := .02 if elite else .12
	for i in 9:
		var angle := lerpf(-1.2, 1.2, i / 8.0)
		var root := Vector3(sin(angle) * .13, .30, cos(angle) * .12 + .01)
		var out := Vector3(sin(angle), 0, cos(angle))
		var lock := [root, root + out * .035 + Vector3(0, -.09, 0), root + out * .05 + Vector3(0, -.19 + hair_drop * .5, .01)]
		if elite:
			lock.append(root + out * .045 + Vector3(.02 * sin(i * 2.1), -.26, .02))
			lock.append(root + out * .06 + Vector3(-.02 * sin(i * 2.1), -.33, .03))
		var widths := [.045, .040, .026, .018, .010] if elite else [.045, .036, .012]
		var tones := []
		for k in lock.size():
			tones.append(paint(Region.HAIR, float(k) / (lock.size() - 1)))
		tube(b, lock, widths.slice(0, lock.size()), tones, 6)
	for s in [-1.0, 1.0]:
		tube(b, [Vector3(s * .118, .33, -.055), Vector3(s * .132, .24, -.072), Vector3(s * .128, .16 - hair_drop * .3, -.064)],
			[.030, .024, .010], [paint(Region.HAIR, .1), paint(Region.HAIR, .45)], 6)
	# Hair bow (common fairy) or a leaf-green ribbon (sunflower fairy).
	var knot := Vector3(-.095, .425, .03)
	ellipsoid(b, knot, Vector3(.022, .020, .018), ribbon, 5, 8)
	for s in [-1.0, 1.0]:
		var loop_basis := Basis(Vector3.FORWARD, s * .5) * Basis(Vector3.UP, .4)
		ellipsoid(b, knot + Vector3(s * .052, .018, .0), Vector3(.050, .030, .016), ribbon, 6, 10, loop_basis)
	# Torso: white under-blouse, sleeveless dress bodice, puffed white shoulders.
	tube(b, [Vector3(0, .19, 0), Vector3(0, .15, 0)], [.027, .030], [skin], 7)
	ellipsoid(b, Vector3(0, .095, 0), Vector3(.080, .082, .064), frill, 9, 12)
	ellipsoid(b, Vector3(0, .062, .002), Vector3(.087, .066, .070), dress, 9, 12)
	lathe(b, Vector3(0, .15, 0), [Vector2(.040, .012), Vector2(.066, -.004), Vector2(.074, -.018)], [frill], 14, 9, .22, [], false)
	for s in [-1.0, 1.0]:
		ellipsoid(b, Vector3(s * .093, .128, 0), Vector3(.042, .036, .040), frill, 6, 9)
	# Skirt with a ruffled white hem. Sway weight rises towards the hem.
	var hem := -.15 if elite else -.19
	lathe(b, Vector3.ZERO, [Vector2(.083, .035), Vector2(.10, -.02), Vector2(.135, -.085), Vector2(.172, hem + .03), Vector2(.195, hem)],
		[dress], 22, 9, .07, [0., .15, .45, .8, 1.])
	if elite:
		lathe(b, Vector3.ZERO, [Vector2(.090, .0), Vector2(.15, -.10), Vector2(.205, -.19), Vector2(.225, -.225)],
			[frill], 22, 11, .08, [0., .4, .85, 1.])
		lathe(b, Vector3.ZERO, [Vector2(.224, -.222), Vector2(.238, -.248)], [frill], 22, 15, .12, [1., 1.])
		lathe(b, Vector3(0, .03, 0), [Vector2(.090, .012), Vector2(.092, -.012)], [ribbon], 16, 0, 0., [], false)
		for s in [-1.0, 1.0]:
			ellipsoid(b, Vector3(s * .05, .03, .095), Vector3(.060, .022, .012), ribbon, 5, 9, Basis(Vector3.FORWARD, s * .5))
	else:
		lathe(b, Vector3.ZERO, [Vector2(.193, hem + .004), Vector2(.212, hem - .028)], [frill], 22, 14, .12, [1., 1.])
		for s in [-1.0, 1.0]:
			ellipsoid(b, Vector3(s * .040, .045, .088), Vector3(.040, .024, .012), ribbon, 5, 8, Basis(Vector3.FORWARD, s * .55))
	# Arms. The sunflower fairy holds hers forward around the stem.
	for s in [-1.0, 1.0]:
		var shoulder := Vector3(s * .098, .118, 0)
		var elbow := Vector3(s * .135, .02, -.015) if not elite else Vector3(s * .13, .01, -.08)
		var wrist := Vector3(s * .128, -.062, -.045) if not elite else Vector3(s * .06, -.075, -.165)
		var lift := [0., .4, 1.] if elite else [0., 0., 0.]
		tube(b, [shoulder, elbow, wrist], [.026, .021, .018],
			[paint(Region.SKIN, 0, lift[0]), paint(Region.SKIN, 0, lift[1]), paint(Region.SKIN, 0, lift[2])], 6)
		ellipsoid(b, wrist + (wrist - elbow).normalized() * .022, Vector3(.022, .026, .020), paint(Region.SKIN, 0, lift[2]), 5, 7)
	# Legs, dangling a little behind while she floats.
	for s in [-1.0, 1.0]:
		var hip := Vector3(s * .045, -.11, 0)
		var knee := Vector3(s * .050, -.265, .035)
		var ankle := Vector3(s * .050, -.385, .078)
		tube(b, [hip, knee, ankle], [.030, .025, .020], [skin, frill, frill], 6)
		ellipsoid(b, ankle + Vector3(0, -.022, -.006), Vector3(.030, .026, .048), paint(Region.SHOE), 5, 8, Basis(Vector3.RIGHT, -.45))
	if elite:
		_sunflower(b)
	var mesh := b.commit()
	mesh.surface_set_material(0, toon_material(elite))
	# Gauze wings live on their own transparent surface.
	var w := Builder.new()
	var grow := 1.28 if elite else 1.0
	for side in [0.0, 1.0]:
		var s := 1.0 if side > .5 else -1.0
		var hinge := Vector3(WING_HINGE.x * s, WING_HINGE.y, WING_HINGE.z)
		var upper := Vector3(s, .55, .34).normalized() * .37 * grow
		var lower := Vector3(s, -.48, .30).normalized() * .26 * grow
		flat_quad(w, hinge, upper, Vector3(0, 0, 1).cross(upper).normalized() * .22 * grow, Color(side, 0, 0, 0))
		flat_quad(w, hinge + Vector3(0, -.02, 0), lower, Vector3(0, 0, 1).cross(lower).normalized() * .15 * grow, Color(side, 1, 0, 0))
	w.commit(mesh)
	mesh.surface_set_material(1, wing_material(elite))
	return mesh

static func _sunflower(b: Builder) -> void:
	var face := Vector3(0, .26, -1).normalized()
	var orient := Basis.looking_at(-face, Vector3.UP)
	var centre := Vector3(.035, -.045, -.255)
	var leaf := paint(Region.LEAF, 0, 1)
	tube(b, [centre + Vector3(0, -.03, .03), Vector3(.02, -.09, -.20), Vector3(.01, -.20, -.19), Vector3(0, -.36, -.15)],
		[.017, .016, .015, .012], [leaf], 6)
	for s in [-1.0, 1.0]:
		var base := Vector3(.01, -.17 - .06 * (s + 1), -.19)
		ellipsoid(b, base + Vector3(s * .06, .01, 0), Vector3(.065, .012, .030), leaf, 5, 9, Basis(Vector3.FORWARD, s * .45))
	# The disc's UV is its local face coordinate, used for the seed spiral.
	ellipsoid(b, centre, Vector3(.118, .118, .036), paint(Region.DISC, 0, 1), 8, 18, orient)
	for layer in 2:
		var count := 18
		for i in count:
			var angle := TAU * (i + .5 * layer) / count
			var radial := orient * Vector3(cos(angle), sin(angle), 0)
			var tilt := Basis(orient * Vector3(-sin(angle), cos(angle), 0), .18 + .22 * layer)
			var petal_basis := tilt * Basis(radial.cross(orient.z).normalized(), radial, orient.z)
			var reach := .178 - .012 * layer
			ellipsoid(b, centre + radial * reach + orient.z * (.004 + .016 * layer), Vector3(.030, .076, .010),
				paint(Region.BACK_PETAL if layer == 1 else Region.PETAL, 0, 1, .8), 4, 7, petal_basis)

## Kedama: an opaque soft core plus three additive fur shells (COLOR.r = shell).
static func kedama() -> ArrayMesh:
	return _cached("kedama", func() -> ArrayMesh:
		var core := Builder.new()
		ellipsoid(core, Vector3.ZERO, Vector3(.34, .33, .34), Color(0, 0, 0, 1), 12, 20)
		var mesh := core.commit()
		mesh.surface_set_material(0, simple_material(KEDAMA_CORE))
		var shells := Builder.new()
		for layer in 3:
			var r := .355 + .032 * layer
			ellipsoid(shells, Vector3.ZERO, Vector3(r, r * .97, r), Color((layer + 1) / 3.0, 0, 0, 1), 14, 26)
		shells.commit(mesh)
		mesh.surface_set_material(1, simple_material(KEDAMA_FLUFF))
		return mesh)

## Phantom: a round spirit core trailing a long tail along +Z, with orbiting motes.
static func phantom() -> ArrayMesh:
	return _cached("phantom", func() -> ArrayMesh:
		var b := Builder.new()
		var HEAD := .34
		var TAIL := 1.85
		var RINGS := 30
		var SEG := 16
		var start := b.points.size()
		for i in RINGS + 1:
			var s := float(i) / RINGS
			var z := lerpf(-HEAD, TAIL, s)
			var r: float
			var dr: float
			if z < 0.0:
				r = sqrt(maxf(0.0, HEAD * HEAD - z * z))
				dr = -z / maxf(r, .02)
			else:
				var u := z / TAIL
				r = HEAD * pow(1.0 - u, 1.7) * (1.0 + .25 * sin(u * PI) * (1.0 - u))
				dr = -1.7 * HEAD / TAIL * pow(maxf(1.0 - u, .001), .7)
			for j in SEG + 1:
				var phi := TAU * j / SEG
				var radial := Vector3(cos(phi), sin(phi), 0)
				var n := (radial - Vector3(0, 0, 1) * dr).normalized()
				if i == 0:
					n = Vector3(0, 0, -1)
				b.vert(Vector3(radial.x * r, radial.y * r, z), n, Color(0, 0, 0, 1), Vector2(float(j) / SEG, s))
		for i in RINGS:
			for j in SEG:
				var a := start + i * (SEG + 1) + j
				b.quad(a, a + 1, a + SEG + 2, a + SEG + 1)
		for k in 7:
			var angle := TAU * k / 7.0
			var centre := Vector3(cos(angle) * (.52 + .12 * sin(k * 2.3)), sin(angle) * (.44 + .1 * cos(k * 1.7)), -.04 + .18 * sin(k * 1.9))
			var c := Color(0, k / 7.0, 1, 0)
			var corners := []
			for corner in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:
				corners.append(b.vert(centre, Vector3(0, 0, -1), c, Vector2(.5, 0), corner))
			b.st.add_index(corners[0]); b.st.add_index(corners[1]); b.st.add_index(corners[2])
			b.st.add_index(corners[0]); b.st.add_index(corners[2]); b.st.add_index(corners[3])
		var mesh := b.commit()
		mesh.surface_set_material(0, simple_material(PHANTOM))
		return mesh)

## Drops ---------------------------------------------------------------------------
## Thin square STG tile. Both faces carry a readable glyph; the rim has UV (-1, -1).
static func tile() -> ArrayMesh:
	return _cached("tile", func() -> ArrayMesh:
		var b := Builder.new()
		var h := .5
		var t := .09
		for face in 2:
			var z := -t if face == 0 else t
			var n := Vector3(0, 0, -1 if face == 0 else 1)
			var flip := -1.0 if face == 0 else 1.0
			var ids := []
			for corner in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				var uv := Vector2(.5 + corner.x * .5 * flip, .5 - corner.y * .5)
				ids.append(b.vert(Vector3(corner.x * h, corner.y * h, z), n, Color.WHITE, uv))
			b.quad(ids[0], ids[1], ids[2], ids[3])
		var edges := [[Vector3(-h, h, 0), Vector3(h, h, 0), Vector3.UP], [Vector3(h, h, 0), Vector3(h, -h, 0), Vector3.RIGHT],
			[Vector3(h, -h, 0), Vector3(-h, -h, 0), Vector3.DOWN], [Vector3(-h, -h, 0), Vector3(-h, h, 0), Vector3.LEFT]]
		for edge in edges:
			var rim := Vector2(-1, -1)
			var a := b.vert(edge[0] + Vector3(0, 0, -t), edge[2], Color.WHITE, rim)
			var c := b.vert(edge[1] + Vector3(0, 0, -t), edge[2], Color.WHITE, rim)
			var d := b.vert(edge[1] + Vector3(0, 0, t), edge[2], Color.WHITE, rim)
			var e := b.vert(edge[0] + Vector3(0, 0, t), edge[2], Color.WHITE, rim)
			b.quad(a, c, d, e)
		var mesh := b.commit()
		mesh.surface_set_material(0, simple_material(LOOT))
		return mesh)

static func drop(kind: int) -> ArrayMesh:
	return _cached("drop%d" % kind, func() -> ArrayMesh:
		var b := Builder.new()
		var white := Color.WHITE
		match kind:
			3, 6:
				# Dew drop or nectar: a lathed teardrop.
				var size := 1.0 if kind == 3 else 1.25
				var profile := []
				for i in 11:
					var t := float(i) / 10.0
					var y := lerpf(.13, -.10, t) * size
					var r := sin(PI * pow(t, .75)) * .085 * size * (.35 + .65 * t)
					profile.append(Vector2(maxf(r, .002), y))
				lathe(b, Vector3.ZERO, profile, [white], 12, 0, 0., [], false)
			4:
				_coin(b)
			5:
				ellipsoid(b, Vector3.ZERO, Vector3(.12, .11, .12), white, 8, 12)
				for i in 7:
					var dir := Vector3(sin(i * 2.4), cos(i * 1.7) * .7, cos(i * 2.4)).normalized()
					ellipsoid(b, dir * .10, Vector3.ONE * .05, white, 4, 6)
			_:
				# Ectoplasm: an elongated six-sided bipyramid.
				var top := b.vert(Vector3(0, .17, 0), Vector3.UP, white)
				var bottom := b.vert(Vector3(0, -.13, 0), Vector3.DOWN, white)
				var ring := []
				for j in 6:
					var a := TAU * j / 6.0
					var p := Vector3(cos(a) * .075, .0, sin(a) * .075)
					ring.append(b.vert(p, p.normalized(), white))
				for j in 6:
					b.tri(top, ring[j], ring[(j + 1) % 6])
					b.tri(bottom, ring[(j + 1) % 6], ring[j])
		var mesh := b.commit()
		mesh.surface_set_material(0, simple_material(LOOT))
		return mesh)

## Square-holed copper coin.
static func _coin(b: Builder) -> void:
	const SEG := 24
	var outer := .12
	var hole := .032
	var t := .014
	for face in 2:
		var z := -t if face == 0 else t
		var n := Vector3(0, 0, -1 if face == 0 else 1)
		var start := b.points.size()
		for j in SEG:
			var a := TAU * j / SEG
			var dir := Vector2(cos(a), sin(a))
			var square := dir / maxf(absf(dir.x), absf(dir.y)) * hole
			b.vert(Vector3(dir.x * outer, dir.y * outer, z), n, Color.WHITE)
			b.vert(Vector3(square.x, square.y, z), n, Color.WHITE)
		for j in SEG:
			var a := start + j * 2
			var c := start + ((j + 1) % SEG) * 2
			b.quad(a, c, c + 1, a + 1)
	for inner in 2:
		var r := hole if inner == 1 else outer
		for j in SEG:
			var a0 := TAU * j / SEG
			var a1 := TAU * (j + 1) / SEG
			var d0 := Vector2(cos(a0), sin(a0))
			var d1 := Vector2(cos(a1), sin(a1))
			if inner == 1:
				d0 = d0 / maxf(absf(d0.x), absf(d0.y))
				d1 = d1 / maxf(absf(d1.x), absf(d1.y))
			var n := Vector3((d0 + d1).x, (d0 + d1).y, 0).normalized() * (-1.0 if inner == 1 else 1.0)
			var p := b.vert(Vector3(d0.x * r, d0.y * r, -t), n, Color.WHITE)
			var q := b.vert(Vector3(d1.x * r, d1.y * r, -t), n, Color.WHITE)
			var u := b.vert(Vector3(d1.x * r, d1.y * r, t), n, Color.WHITE)
			var v := b.vert(Vector3(d0.x * r, d0.y * r, t), n, Color.WHITE)
			b.quad(p, q, u, v)

static func pillar() -> ArrayMesh:
	return _cached("pillar", func() -> ArrayMesh:
		var b := Builder.new()
		var ids := []
		for corner in [Vector2(-.5, 0), Vector2(.5, 0), Vector2(.5, 1), Vector2(-.5, 1)]:
			ids.append(b.vert(Vector3(corner.x, corner.y, 0), Vector3.BACK, Color.WHITE, Vector2(corner.x + .5, corner.y)))
		for i in [0, 1, 2, 0, 2, 3]:
			b.st.add_index(ids[i])
		var mesh := b.commit()
		mesh.surface_set_material(0, simple_material(PILLAR))
		return mesh)

static func mote() -> ArrayMesh:
	return _cached("mote", func() -> ArrayMesh:
		var quad := QuadMesh.new()
		quad.size = Vector2(2, 2)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, quad.get_mesh_arrays())
		mesh.surface_set_material(0, simple_material(MOTES))
		return mesh)
