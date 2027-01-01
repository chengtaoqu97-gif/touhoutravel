extends Node3D
## Gensokyo teleportation magic circles:
## Keep the first five IDs and their order stable for old saves.
const Geography = preload("res://scripts/env/landscape.gd")
const CIRCLE_SHADER := preload("res://shaders/boss/boss_magic_circle.gdshader")
const GUIDE_RADIUS := 68.0
const INTERACT_RADIUS := 7.5
const ACTIVATE_DURATION := 2.0

const DEFINITIONS := [
	{"id": "forest", "name": "魔法森林 · 魔法阵", "short": "魔法森林"},
	{"id": "lake", "name": "雾之湖 · 湖畔魔法阵", "short": "雾之湖"},
	{"id": "shrine", "name": "博丽神社 · 参道魔法阵", "short": "博丽神社"},
	{"id": "scarlet_gate", "name": "红魔馆 · 门前魔法阵", "short": "红魔馆"},
	{"id": "mountain", "name": "妖怪之山 · 北岭魔法阵", "short": "妖怪之山北面"},
	{"id": "forest_west", "name": "魔法森林 · 西林深处", "short": "西林深处", "xz": Vector2(-3780, 1050)},
	{"id": "forest_north", "name": "魔法森林 · 北林山口", "short": "北林山口", "xz": Vector2(-3221, 399)},
	{"id": "forest_east", "name": "魔法森林 · 东林小径", "short": "东林小径", "xz": Vector2(-2195, 861)},
	{"id": "lake_west", "name": "雾之湖 · 西岸路口", "short": "西岸路口", "xz": Vector2(-705, 674)},
	{"id": "lake_east", "name": "雾之湖 · 东湖小岛", "short": "东湖小岛", "xz": Vector2(372, 228)},
	{"id": "lake_north", "name": "雾之湖 · 北湖小岛", "short": "北湖小岛", "xz": Vector2(-365, -1512)},
	{"id": "shrine_south", "name": "博丽神社 · 山下参道", "short": "山下参道", "xz": Vector2(2051, 823)},
	{"id": "shrine_west", "name": "博丽神社 · 西山坡", "short": "西山坡", "xz": Vector2(1910, 735)},
	{"id": "shrine_north", "name": "博丽神社 · 神社后山", "short": "神社后山", "xz": Vector2(2080, 519)},
	{"id": "scarlet_shore", "name": "红魔馆 · 湖岸入口", "short": "湖岸入口", "xz": Vector2(234, -1688)},
	{"id": "scarlet_bend", "name": "红魔馆 · 山路转角", "short": "山路转角", "xz": Vector2(309, -1754)},
	{"id": "scarlet_garden", "name": "红魔馆 · 花园外侧", "short": "花园外侧", "xz": Vector2(389, -1843)},
	{"id": "mountain_foot", "name": "妖怪之山 · 山脚入口", "short": "山脚入口", "xz": Vector2(-4097, -2430)},
	{"id": "mountain_pass", "name": "妖怪之山 · 半山风口", "short": "半山风口", "xz": Vector2(-4986, -3330)},
	{"id": "mountain_peak", "name": "妖怪之山 · 峰顶山道", "short": "峰顶山道", "xz": Vector2(-5442, -4525)},
	{"id": "meadow_west", "name": "河谷原野 · 西谷小径", "short": "西谷小径", "xz": Vector2(-1280, 630)},
	{"id": "meadow_east", "name": "河谷原野 · 东谷参道", "short": "东谷参道", "xz": Vector2(1260, 760)},
	{"id": "meadow_north", "name": "河谷原野 · 北谷登山路", "short": "北谷登山路", "xz": Vector2(-3550, -1030)},
	{"id": "village_plaza", "name": "人间之里 · 龙神像广场", "short": "龙神像广场", "xz": Vector2(-2542, -894)},
	{"id": "village_izakaya", "name": "人间之里 · 夜雀食堂", "short": "夜雀食堂", "xz": Vector2(-2400, -974)},
	{"id": "village_bridge", "name": "人间之里 · 南门太鼓桥", "short": "南门太鼓桥", "xz": Vector2(-2520, -478)},
	{"id": "bamboo_entry", "name": "迷途竹林 · 北口", "short": "竹林北口", "xz": Vector2(-647.11,1475.01)},
	{"id": "bamboo_kiln", "name": "迷途竹林 · 炭窑岔路", "short": "炭窑岔路", "xz": Vector2(-172.80,2325.84)},
	{"id": "eientei_gate", "name": "永远亭 · 竹门", "short": "永远亭竹门", "xz": Vector2(-170.53,2363.79)},
	{"id": "myouren_sando", "name": "命莲寺 · 山门前", "short": "山门前", "xz": Vector2(-2295,-1354)},
	{"id": "myouren_hall", "name": "命莲寺 · 本堂西", "short": "本堂西", "xz": Vector2(-2309,-1408)},
	{"id": "sun_pass", "name": "太阳花田 · 北岭", "short": "北岭", "xz": Vector2(-1598, 3562)},
	{"id": "sun_stage", "name": "太阳花田 · 夜会舞台", "short": "夜会舞台", "xz": Vector2(-1595, 3677)},
	{"id": "sun_trail", "name": "太阳花田 · 南径", "short": "南径", "xz": Vector2(-1590, 3788)},
]

var stage: Node
var circles: Array[Dictionary] = []
var _clock := 0.0
var _activating_id := ""
var _activate_age := 0.0
var _guided_cooldown: Dictionary = {}

func setup(world: Node) -> void:
	stage = world
	for child in get_children():
		child.queue_free()
	circles.clear()
	_guided_cooldown.clear()
	_activating_id = ""
	_activate_age = 0.0
	var geo: Geography = world.geo
	var coords: Dictionary = {
		"forest": geo.forest_entry + Vector2(6.5, -5.5),
		"lake": geo.lake_spawn + Vector2(16.0, 6.0),
		"shrine": Geography.SHRINE + Vector2(0.0, 48.0),
		"scarlet_gate": Vector2(393.0, -1795.0),
		"mountain": Vector2(-5370.0, -4960.0),
	}
	for def: Dictionary in DEFINITIONS:
		var id: String = str(def.id)
		var xz: Vector2 = coords.get(id, def.get("xz"))
		var pos: Vector3 = geo.point(xz)
		pos.y = maxf(pos.y, 0.08) + 0.12
		var entry := _build_circle(id, str(def.name), str(def.short), pos)
		entry["region"] = str(def.name).get_slice(" · ", 0)
		if def.has("xz"):
			# Tilt only the ground rune. Beacons and labels stay upright on slopes.
			var dx := geo.height(xz + Vector2.RIGHT * 3.5) - geo.height(xz - Vector2.RIGHT * 3.5)
			var dz := geo.height(xz + Vector2.DOWN * 3.5) - geo.height(xz - Vector2.DOWN * 3.5)
			var normal := Vector3(-dx, 7.0, -dz).normalized()
			entry.disc.basis = Basis(Quaternion(Vector3.UP, normal)) * entry.disc.basis
		circles.append(entry)
	sync_visuals()

func _build_circle(id: String, title: String, short_name: String, pos: Vector3) -> Dictionary:
	var holder := Node3D.new()
	holder.name = "MagicCircle_" + id
	holder.position = pos
	add_child(holder)

	# Ground rune ring
	var disc := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(7.6, 7.6)
	disc.mesh = quad
	disc.rotation.x = -PI * 0.5
	var mat := ShaderMaterial.new()
	mat.shader = CIRCLE_SHADER
	mat.set_shader_parameter("petals", 8.0)
	disc.material_override = mat
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(disc)

	# Rising activation & active light pillar
	var pillar := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.65
	cyl.bottom_radius = 2.45
	cyl.height = 18.0
	cyl.radial_segments = 20
	pillar.mesh = cyl
	pillar.position.y = 9.0
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pmat.albedo_color = Color(0.45, 0.88, 1.0, 0.22)
	pillar.material_override = pmat
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(pillar)

	# Ascending holographic rings during activation animation
	var rings: Array[MeshInstance3D] = []
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 2.65
	ring_mesh.outer_radius = 2.86
	ring_mesh.rings = 32
	ring_mesh.ring_segments = 6
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rmat.albedo_color = Color(1.0, 0.88, 0.45, 0.85)
	for i in 3:
		var ring := MeshInstance3D.new()
		ring.mesh = ring_mesh
		ring.material_override = rmat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.hide()
		holder.add_child(ring)
		rings.append(ring)

	# Floating 3D beacon crystal at center
	var crystal := MeshInstance3D.new()
	crystal.mesh = preload("res://scripts/boss/cirno_pose.gd").crystal()
	crystal.scale = Vector3.ONE * 0.62
	crystal.position.y = 1.85
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color("#9be8ff")
	cmat.emission_enabled = true
	cmat.emission = Color(0.35, 0.80, 1.0)
	cmat.emission_energy_multiplier = 1.4
	crystal.material_override = cmat
	crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(crystal)

	# Floating world label visible when approaching
	var label := Label3D.new()
	label.text = title
	var label_font := FontVariation.new()
	label_font.base_font = preload("res://scripts/mobile/NativeHud.otf")
	label_font.fallbacks = [preload("res://scripts/mobile/Routes.otf")]
	label.font = label_font
	label.font_size = 44
	label.outline_size = 9
	label.pixel_size = 0.011
	label.position.y = 3.25
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color("#ffeeb8")
	label.outline_modulate = Color("#18252d")
	label.hide()
	holder.add_child(label)

	return {
		"id": id,
		"name": title,
		"short": short_name,
		"pos": pos,
		"node": holder,
		"disc": disc,
		"mat": mat,
		"pillar": pillar,
		"pmat": pmat,
		"rings": rings,
		"crystal": crystal,
		"cmat": cmat,
		"label": label,
		"last_active": false,
	}

func get_circle(id: String) -> Dictionary:
	for c in circles:
		if str(c.id) == id:
			return c
	return {}

func nearest_interactable(player_pos: Vector3) -> Dictionary:
	var best_d := INTERACT_RADIUS * INTERACT_RADIUS
	var found := {}
	for c in circles:
		var d2: float = Vector2(player_pos.x - c.pos.x, player_pos.z - c.pos.z).length_squared()
		var dy: float = absf(player_pos.y - c.pos.y)
		if d2 <= best_d and dy <= 9.0:
			best_d = d2
			found = c
	return found

func near_activated(player_pos: Vector3) -> bool:
	var c := nearest_interactable(player_pos)
	if c.is_empty():
		return false
	return is_activated(str(c.id))

func is_activated(id: String) -> bool:
	return stage != null and stage.pack.activated_circles.get(id, false) == true

func begin_activation(id: String) -> void:
	if is_activated(id) or not _activating_id.is_empty():
		return
	var c := get_circle(id)
	if c.is_empty():
		return
	_activating_id = id
	_activate_age = 0.0
	stage.combat._sound("shrine_activate")
	stage.combat.shake(0.08, 2.2)
	stage.combat.pool.burst(c.pos + Vector3.UP * 1.4, false, true)
	if stage.api:
		stage.api.message("✦ 正在共鸣激活「%s」……" % str(c.name))

func sync_visuals() -> void:
	for c in circles:
		var active := is_activated(str(c.id))
		c["last_active"] = active
		var mat: ShaderMaterial = c.mat
		var pmat: StandardMaterial3D = c.pmat
		var cmat: StandardMaterial3D = c.cmat
		if active:
			mat.set_shader_parameter("primary_color", Color(1.0, 0.82, 0.36))
			mat.set_shader_parameter("accent_color", Color(0.55, 0.96, 1.0))
			mat.set_shader_parameter("intensity", 1.35)
			pmat.albedo_color = Color(1.0, 0.86, 0.45, 0.16)
			c.pillar.scale = Vector3(0.55, 1.0, 0.55)
			cmat.albedo_color = Color("#ffebb0")
			cmat.emission = Color(1.0, 0.82, 0.32)
			cmat.emission_energy_multiplier = 2.2
			c.label.text = "✦ " + str(c.name) + "（已激活）"
		else:
			mat.set_shader_parameter("primary_color", Color(0.32, 0.72, 0.96))
			mat.set_shader_parameter("accent_color", Color(0.75, 0.92, 1.0))
			mat.set_shader_parameter("intensity", 0.55)
			pmat.albedo_color = Color(0.32, 0.76, 1.0, 0.08)
			c.pillar.scale = Vector3(0.32, 0.55, 0.32)
			cmat.albedo_color = Color("#7db8d8")
			cmat.emission = Color(0.24, 0.62, 0.92)
			cmat.emission_energy_multiplier = 0.9
			c.label.text = "◇ " + str(c.name) + "（未激活）"

func step(dt: float, player_pos: Vector3) -> void:
	if stage == null:
		return
	_clock += dt
	for key: String in _guided_cooldown.keys():
		_guided_cooldown[key] = maxf(0.0, float(_guided_cooldown[key]) - dt)

	for c in circles:
		var id: String = str(c.id)
		var nearby := player_pos.distance_squared_to(c.pos) <= 240.0 * 240.0 or id == _activating_id
		c.node.visible = nearby
		if not nearby:
			continue
		var active := is_activated(id)
		if active != bool(c.get("last_active", false)):
			sync_visuals()
		var is_activating := id == _activating_id
		var dist := Vector2(player_pos.x - c.pos.x, player_pos.z - c.pos.z).length()
		var mat: ShaderMaterial = c.mat
		mat.set_shader_parameter("clock_time", _clock * (3.4 if is_activating else (1.05 if active else 0.45)))

		# Crystal levitation & spin
		var crystal: MeshInstance3D = c.crystal
		crystal.rotation.y += dt * (4.8 if is_activating else (1.6 if active else 0.7))
		crystal.position.y = (1.85 if not is_activating else 1.85 + smoothstep(0.0, 1.0, _activate_age / ACTIVATE_DURATION) * 2.2) + 0.18 * sin(_clock * 2.3)

		# Only show guidance & floating label when player approaches within GUIDE_RADIUS
		var near_guide := dist <= GUIDE_RADIUS
		var label: Label3D = c.label
		label.visible = near_guide and dist > 2.2
		if near_guide and not active and not is_activating and float(_guided_cooldown.get(id, 0.0)) <= 0.0:
			_guided_cooldown[id] = 35.0
			if stage.api:
				stage.api.message("✦ 感应到附近的「%s」（约 %d 米），靠近即可激活！" % [str(c.name), roundi(dist)])

		if is_activating:
			_activate_age += dt
			var p := clampf(_activate_age / ACTIVATE_DURATION, 0.0, 1.0)
			var flare := sin(p * PI)
			mat.set_shader_parameter("primary_color", Color(1.0, 0.90, 0.48))
			mat.set_shader_parameter("accent_color", Color(0.75, 1.0, 1.0))
			mat.set_shader_parameter("intensity", 1.2 + flare * 2.6)
			var pillar: MeshInstance3D = c.pillar
			pillar.scale = Vector3(0.45 + flare * 1.45, 0.6 + p * 2.2, 0.45 + flare * 1.45)
			var pmat: StandardMaterial3D = c.pmat
			pmat.albedo_color = Color(1.0, 0.92, 0.58, 0.25 + flare * 0.65)
			var rings: Array = c.rings
			for i in rings.size():
				var ring: MeshInstance3D = rings[i]
				ring.show()
				var rp := fposmod(p * 1.6 + float(i) / 3.0, 1.0)
				ring.position.y = 0.25 + rp * 11.5
				ring.rotation.y = _clock * (3.5 + i * 1.2)
				ring.scale = Vector3.ONE * (0.45 + (1.0 - rp) * 1.15)
			if int(_activate_age * 12.0) != int((_activate_age - dt) * 12.0):
				stage.combat.pool.burst(c.pos + Vector3.UP * (0.6 + p * 4.5), false, true)
			if _activate_age >= ACTIVATE_DURATION:
				for ring: MeshInstance3D in rings:
					ring.hide()
				_activating_id = ""
				stage.pack.activate_circle(id)
				sync_visuals()
				stage.combat.pool.flare(c.pos + Vector3.UP * 1.8, stage.combat.pool.Flare.BREAK, 6.2, 0.85)
				stage.combat.shake(0.16, 3.8)
				stage.combat._sound("break")
				stage._sync_journal()
				if stage.api:
					stage.api.message("✦ 激活成功！「%s」已点亮并设为复活点！" % str(c.name))
					stage.api.station("circle:" + id)

func radar_entries(player_pos: Vector3) -> Array:
	var out: Array = []
	for c in circles:
		var id: String = str(c.id)
		var active := is_activated(id)
		var dist := Vector2(player_pos.x - c.pos.x, player_pos.z - c.pos.z).length()
		if active or dist <= (900.0 if id.begins_with("mountain") or id == "meadow_north" else 350.0):
			out.append([roundi(c.pos.x), roundi(c.pos.z), 4 if active else 3])
	return out

func metadata_list() -> Array:
	var out: Array = []
	for c in circles:
		var id: String = str(c.id)
		out.append({
			"id": id,
			"name": str(c.name),
			"short": str(c.short),
			"region": str(c.region),
			"x": roundi(c.pos.x),
			"z": roundi(c.pos.z),
			"active": is_activated(id),
		})
	return out

func respawn_position() -> Dictionary:
	var target_id: String = stage.pack.last_circle
	if target_id.is_empty() or not is_activated(target_id):
		target_id = "forest"
	var c := get_circle(target_id)
	if c.is_empty():
		return {"pos": stage.geo.point(stage.geo.forest_entry), "name": "魔法森林 · 魔法阵"}
	return {"pos": c.pos + Vector3(0.0, 0.25, 2.2), "look": c.pos, "name": str(c.name)}
