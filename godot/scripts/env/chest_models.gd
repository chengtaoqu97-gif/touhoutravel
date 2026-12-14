extends RefCounted
## Cached procedural 3D meshes & materials for world treasure chests (末吉 / 中吉 / 大吉),
## mimic jaws, red guardian seals, Touhou mini-puzzle props, and golden sparkle particles.

const CIRCLE_SHADER := preload("res://shaders/boss/boss_magic_circle.gdshader")

enum Tier { SUEKICHI = 0, CHUKICHI = 1, DAIKICHI = 2 }

static var _mats: Dictionary = {}
static var _meshes: Dictionary = {}

static func _mat(key: String, color_hex: String, metallic := 0.08, roughness := 0.72, emission := Color.BLACK, emit_energy := 0.0, alpha := 1.0, double_sided := false) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color_hex)
	if alpha < 0.999:
		m.albedo_color.a = alpha
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.metallic = metallic
	m.roughness = roughness
	if emit_energy > 0.001:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emit_energy
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m

static func _box(key: String, size: Vector3) -> BoxMesh:
	if _meshes.has(key):
		return _meshes[key]
	var b := BoxMesh.new()
	b.size = size
	_meshes[key] = b
	return b

static func _cyl(key: String, top_r: float, bot_r: float, h: float, segs := 10) -> CylinderMesh:
	if _meshes.has(key):
		return _meshes[key]
	var c := CylinderMesh.new()
	c.top_radius = top_r
	c.bottom_radius = bot_r
	c.height = h
	c.radial_segments = segs
	c.rings = 0
	_meshes[key] = c
	return c

static func _sphere(key: String, r: float, segs := 12, rings := 6) -> SphereMesh:
	if _meshes.has(key):
		return _meshes[key]
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = rings
	_meshes[key] = s
	return s

static func _torus(key: String, inner_r: float, outer_r: float, rings := 28) -> TorusMesh:
	if _meshes.has(key):
		return _meshes[key]
	var t := TorusMesh.new()
	t.inner_radius = inner_r
	t.outer_radius = outer_r
	t.rings = rings
	t.ring_segments = 6
	_meshes[key] = t
	return t

static func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func tier_scale(tier: int) -> float:
	match tier:
		Tier.CHUKICHI: return 1.08
		Tier.DAIKICHI: return 1.34
		_: return 1.0

## Builds a chest root node. Front faces +Z, hinge at -Z.
## Returns {"root": Node3D, "lid_pivot": Node3D, "mimic_maw": Node3D, "lid_maw": Node3D, "gem": MeshInstance3D, "seal": Node3D}
static func build_chest(tier: int, with_mimic_rig := false, with_red_seal := false) -> Dictionary:
	var root := Node3D.new()
	var body_root := Node3D.new()
	body_root.scale = Vector3.ONE * tier_scale(tier)
	root.add_child(body_root)

	var is_sue := tier == Tier.SUEKICHI
	var is_chu := tier == Tier.CHUKICHI
	var is_dai := tier == Tier.DAIKICHI

	var hull_mat := _mat("hull_dai", "#e5ecf3", 0.35, 0.36) if is_dai else (_mat("hull_chu", "#4c3222", 0.14, 0.58) if is_chu else _mat("hull_sue", "#704628", 0.05, 0.84))
	var trim_mat := _mat("trim_gold", "#f4c244", 0.78, 0.24, Color("#f2b632"), 0.28) if is_dai else (_mat("trim_silver_hi", "#d6e2ec", 0.72, 0.28) if is_chu else _mat("trim_silver", "#aeb8c2", 0.52, 0.44))
	var dark_in := _mat("chest_in", "#1f1210", 0.05, 0.90)
	var dirt_mat := _mat("chest_dirt", "#967a54", 0.02, 0.95)
	var ruby_mat := _mat("gem_ruby", "#ff3b58", 0.45, 0.20, Color("#ff2848"), 1.15)
	var gold_gem := _mat("gem_gold", "#ffd859", 0.75, 0.22, Color("#ffcb40"), 0.95)
	var inner_glow := _mat("chest_inner_glow", "#ffe8a4", 0.0, 0.3, Color("#ffcb5c"), 1.35)

	# Lower hull box (width 0.86, height 0.34, depth 0.54)
	_part(body_root, _box("hull", Vector3(0.86, 0.34, 0.54)), hull_mat, Vector3(0.0, 0.17, 0.0))
	_part(body_root, _box("hull_cavity", Vector3(0.76, 0.06, 0.44)), dark_in if with_mimic_rig else inner_glow, Vector3(0.0, 0.325, 0.0))

	# Base rim + corner/vertical metal straps (more armor on 中吉, gold filigree on 大吉)
	_part(body_root, _box("base_rim", Vector3(0.90, 0.055, 0.58)), trim_mat, Vector3(0.0, 0.028, 0.0))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_part(body_root, _box("corner_post", Vector3(0.075 if not is_chu else 0.105, 0.35, 0.075 if not is_chu else 0.105)), trim_mat, Vector3(sx * 0.41, 0.175, sz * 0.25))
		_part(body_root, _box("side_band", Vector3(0.055 if is_sue else 0.085, 0.35, 0.57)), trim_mat, Vector3(sx * 0.23, 0.175, 0.0))

	if is_chu or is_dai:
		# Extra central horizontal silver/gold reinforcement belt & armored front plate
		_part(body_root, _box("mid_belt", Vector3(0.90, 0.065, 0.58)), trim_mat, Vector3(0.0, 0.28, 0.0))
		_part(body_root, _box("side_armor", Vector3(0.91, 0.18, 0.30)), trim_mat, Vector3(0.0, 0.16, 0.0))

	if is_sue:
		# Dusty sand/mud patches clinging to corners and lower seam
		_part(body_root, _box("dirt_a", Vector3(0.24, 0.09, 0.14)), dirt_mat, Vector3(-0.26, 0.05, 0.23), Vector3(0.08, 0.14, -0.06))
		_part(body_root, _box("dirt_b", Vector3(0.20, 0.11, 0.15)), dirt_mat, Vector3(0.29, 0.06, -0.22), Vector3(-0.07, -0.18, 0.05))
		_part(body_root, _box("dirt_c", Vector3(0.32, 0.05, 0.12)), dirt_mat, Vector3(0.06, 0.11, 0.24), Vector3(0.04, 0.06, 0.03))
		_part(body_root, _box("dirt_d", Vector3(0.16, 0.07, 0.22)), dirt_mat, Vector3(-0.39, 0.09, -0.05), Vector3(0.0, 0.08, 0.10))

	# Front clasp & emblem
	_part(body_root, _box("clasp_plate", Vector3(0.16 if not is_dai else 0.22, 0.17 if not is_dai else 0.21, 0.05)), trim_mat, Vector3(0.0, 0.26, 0.285))
	var gem := _part(body_root, _sphere("clasp_gem", 0.046 if not is_dai else 0.062, 10, 6), ruby_mat if is_dai else (gold_gem if is_chu else _mat("clasp_iron", "#8f98a2", 0.5, 0.45)), Vector3(0.0, 0.27, 0.315), Vector3.ZERO, Vector3(1.0, 1.1, 0.55))

	# Hinged Lid Pivot (back edge of lower box -> opens bottom-to-top via negative rotation.x)
	var lid_pivot := Node3D.new()
	lid_pivot.name = "LidPivot"
	lid_pivot.position = Vector3(0.0, 0.34, -0.265)
	body_root.add_child(lid_pivot)

	# Arched top lid relative to hinge at (0, 0, +0.265)
	_part(lid_pivot, _cyl("lid_arch", 0.265, 0.265, 0.85, 10), hull_mat, Vector3(0.0, 0.01, 0.265), Vector3(0.0, 0.0, PI * 0.5))
	_part(lid_pivot, _box("lid_skirt", Vector3(0.87, 0.08, 0.55)), hull_mat, Vector3(0.0, 0.04, 0.265))
	_part(lid_pivot, _box("lid_lip", Vector3(0.90, 0.05, 0.58)), trim_mat, Vector3(0.0, 0.025, 0.265))
	for sx in [-1.0, 1.0]:
		var strap_w := 0.09 if is_sue else 0.135
		_part(lid_pivot, _cyl("lid_strap", 0.278, 0.278, strap_w, 10), trim_mat, Vector3(sx * 0.23, 0.012, 0.265), Vector3(0.0, 0.0, PI * 0.5))
		_part(lid_pivot, _cyl("lid_edge", 0.278, 0.278, 0.065, 10), trim_mat, Vector3(sx * 0.415, 0.012, 0.265), Vector3(0.0, 0.0, PI * 0.5))
	if is_chu:
		# Extra wide central silver spine on 中吉 lid
		_part(lid_pivot, _cyl("lid_chu_spine", 0.282, 0.282, 0.19, 10), trim_mat, Vector3(0.0, 0.014, 0.265), Vector3(0.0, 0.0, PI * 0.5))
	if is_dai:
		# Ornate gilded crown crest on 大吉 lid
		_part(lid_pivot, _cyl("lid_dai_spine", 0.286, 0.286, 0.16, 10), trim_mat, Vector3(0.0, 0.014, 0.265), Vector3(0.0, 0.0, PI * 0.5))
		_part(lid_pivot, _box("crown_bar", Vector3(0.54, 0.08, 0.08)), trim_mat, Vector3(0.0, 0.29, 0.265))
		_part(lid_pivot, _sphere("crown_orb", 0.075, 10, 6), gold_gem, Vector3(0.0, 0.34, 0.265))
	if is_sue:
		_part(lid_pivot, _box("lid_dirt", Vector3(0.28, 0.06, 0.18)), dirt_mat, Vector3(-0.14, 0.25, 0.32), Vector3(0.18, 0.1, -0.05))

	# Front clasp tongue hanging from lid
	_part(lid_pivot, _box("lid_tongue", Vector3(0.13, 0.10, 0.045)), trim_mat, Vector3(0.0, -0.01, 0.555))

	# Hidden Mimic Jaws (only revealed once the trap snaps open)
	var mimic_maw: Node3D = null
	var lid_maw: Node3D = null
	if with_mimic_rig:
		var fang_mat := _mat("mimic_fang", "#fff4ea", 0.0, 0.32, Color("#ffdfcc"), 0.25)
		var maw_mat := _mat("mimic_maw", "#2b0d2c", 0.0, 0.65, Color("#5e144f"), 0.55)
		mimic_maw = Node3D.new()
		mimic_maw.name = "MimicLowerMaw"
		mimic_maw.hide()
		body_root.add_child(mimic_maw)
		_part(mimic_maw, _box("maw_floor", Vector3(0.76, 0.09, 0.44)), maw_mat, Vector3(0.0, 0.35, 0.0))
		for i in 5:
			var tx := (float(i) - 2.0) * 0.155
			_part(mimic_maw, _cyl("fang_bot", 0.0, 0.036, 0.14, 5), fang_mat, Vector3(tx, 0.42, 0.21))
		for i in 3:
			var tz := (float(i) - 1.0) * 0.14
			_part(mimic_maw, _cyl("fang_side_l", 0.0, 0.032, 0.12, 5), fang_mat, Vector3(-0.37, 0.41, tz))
			_part(mimic_maw, _cyl("fang_side_r", 0.0, 0.032, 0.12, 5), fang_mat, Vector3(0.37, 0.41, tz))

		lid_maw = Node3D.new()
		lid_maw.name = "MimicUpperMaw"
		lid_maw.hide()
		lid_pivot.add_child(lid_maw)
		_part(lid_maw, _box("maw_roof", Vector3(0.76, 0.08, 0.44)), maw_mat, Vector3(0.0, 0.02, 0.265))
		for i in 5:
			var tx := (float(i) - 2.0) * 0.155
			_part(lid_maw, _cyl("fang_top", 0.036, 0.0, 0.15, 5), fang_mat, Vector3(tx, -0.04, 0.49))

	# Crimson Guardian Magic Seal (for 大吉 chests until guardians fall)
	var seal: Node3D = null
	if with_red_seal:
		seal = build_red_seal()
		root.add_child(seal)

	return {
		"root": root,
		"lid_pivot": lid_pivot,
		"mimic_maw": mimic_maw,
		"lid_maw": lid_maw,
		"gem": gem,
		"seal": seal,
	}

static func build_red_seal() -> Node3D:
	var holder := Node3D.new()
	holder.name = "CrimsonChestSeal"

	var circle := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(4.4, 4.4)
	circle.mesh = quad
	circle.rotation.x = -PI * 0.5
	circle.position.y = 0.04
	var cmat := ShaderMaterial.new()
	cmat.shader = CIRCLE_SHADER
	cmat.set_shader_parameter("petals", 8.0)
	cmat.set_shader_parameter("primary_color", Color(1.0, 0.14, 0.20))
	cmat.set_shader_parameter("accent_color", Color(1.0, 0.52, 0.18))
	cmat.set_shader_parameter("intensity", 1.5)
	circle.material_override = cmat
	circle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(circle)

	var dome := MeshInstance3D.new()
	dome.mesh = _sphere("seal_dome", 1.25, 16, 10)
	var dmat := _mat("seal_dome_mat", "#ff1630", 0.0, 0.25, Color("#e81228"), 0.7, 0.24, true)
	dome.material_override = dmat
	dome.position.y = 0.48
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(dome)

	var ring := MeshInstance3D.new()
	ring.mesh = _torus("seal_ring", 1.24, 1.32, 28)
	ring.material_override = _mat("seal_ring_mat", "#ff4a5e", 0.0, 0.2, Color("#ff3048"), 1.6, 0.82, true)
	ring.position.y = 0.55
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(ring)

	return holder

static func make_target_orb() -> Node3D:
	var n := Node3D.new()
	var orb := _part(n, _sphere("yy_orb", 0.48, 12, 8), _mat("yy_core", "#ff4252", 0.2, 0.2, Color("#ff2e44"), 1.45), Vector3.ZERO)
	var ring := _part(n, _torus("yy_ring", 0.66, 0.74, 24), _mat("yy_rim", "#ffe28a", 0.5, 0.2, Color("#ffd15c"), 1.2, 0.9, true), Vector3.ZERO)
	ring.rotation.x = 0.7
	n.set_meta("ring", ring)
	n.set_meta("orb", orb)
	return n

static func make_lantern() -> Dictionary:
	var n := Node3D.new()
	var stone := _mat("shrine_stone", "#798087", 0.02, 0.92)
	var unlit := _mat("lantern_off", "#38414a", 0.1, 0.7)
	var lit := StandardMaterial3D.new()
	lit.albedo_color = Color("#ffeb9e")
	lit.emission_enabled = true
	lit.emission = Color("#ffae3b")
	lit.emission_energy_multiplier = 2.0
	_part(n, _box("lan_base", Vector3(0.56, 0.22, 0.56)), stone, Vector3(0.0, 0.11, 0.0))
	_part(n, _cyl("lan_post", 0.13, 0.16, 1.05, 8), stone, Vector3(0.0, 0.72, 0.0))
	var firebox := _part(n, _box("lan_box", Vector3(0.38, 0.36, 0.38)), unlit, Vector3(0.0, 1.40, 0.0))
	_part(n, _cyl("lan_roof", 0.06, 0.44, 0.32, 4), stone, Vector3(0.0, 1.72, 0.0), Vector3(0.0, PI * 0.25, 0.0))
	return {"node": n, "firebox": firebox, "off": unlit, "on": lit}

static func make_star_ring() -> Node3D:
	var n := Node3D.new()
	var mat := _mat("star_ring_mat", "#ffcf3a", 0.3, 0.25, Color("#ffb820"), 1.2, 0.90, true)
	_part(n, _torus("puzzle_star_ring", 2.05, 2.30, 32), mat, Vector3.ZERO, Vector3(PI * 0.5, 0.0, 0.0))
	return n

static func make_wisp() -> Node3D:
	var n := Node3D.new()
	_part(n, _sphere("wisp_core", 0.32, 10, 6), _mat("wisp_mat", "#92f6ff", 0.0, 0.2, Color("#56e8ff"), 2.2), Vector3.ZERO)
	_part(n, _torus("wisp_halo", 0.44, 0.50, 20), _mat("wisp_halo_mat", "#ffe786", 0.0, 0.2, Color("#ffd44e"), 1.4, 0.8, true), Vector3.ZERO)
	return n

static func golden_sparkle_mesh() -> ArrayMesh:
	if _meshes.has("golden_sparkle"):
		return _meshes["golden_sparkle"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := [
		Vector3(0.0, 0.11, 0.0),
		Vector3(0.07, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.07),
		Vector3(-0.07, 0.0, 0.0),
		Vector3(0.0, 0.0, -0.07),
		Vector3(0.0, -0.11, 0.0),
	]
	for i in 4:
		var a: int = 1 + i
		var b: int = 1 + ((i + 1) % 4)
		st.set_color(Color(1.0, 0.90, 0.42))
		st.add_vertex(pts[0]); st.add_vertex(pts[a]); st.add_vertex(pts[b])
		st.set_color(Color(1.0, 0.78, 0.24))
		st.add_vertex(pts[5]); st.add_vertex(pts[b]); st.add_vertex(pts[a])
	st.generate_normals()
	var m := st.commit()
	var sm := _mat("sparkle_mote", "#ffce2e", 0.0, 0.2, Color("#ffbf1a"), 1.35, 0.94, true)
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.surface_set_material(0, sm)
	_meshes["golden_sparkle"] = m
	return m
