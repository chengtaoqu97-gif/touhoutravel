extends Node3D
## Open-world treasure chests (150 real: 30 末吉 + 15 中吉 + 5 大吉 per region; plus 15 Mimics),
## Guardian Fairy seals, BotW-style Touhou mini-puzzles, crouch lid-open & mimic struggle states.

const Geography = preload("res://scripts/env/landscape.gd")
const Inventory = preload("res://scripts/player/flight_inventory.gd")
const Models = preload("res://scripts/env/chest_models.gd")
const WildModels = preload("res://scripts/wild/wild_models.gd")
const WildBatch = preload("res://scripts/wild/wild_batch.gd")
const Pool = preload("res://scripts/combat/combat_pool.gd")
const Trace = preload("res://scripts/combat/combat_trace.gd")

const REGIONS := ["forest", "lake", "mountain"]
const STREAM_IN_DIST := 115.0
const STREAM_OUT_DIST := 135.0
const MAX_SPARKLES := 320
const MAX_GUARDIANS := 40

enum Puzzle { NONE = 0, TARGETS = 1, LANTERNS = 2, RINGS = 3, WISP = 4 }
enum State { IDLE = 0, OPENING = 1, MIMIC_REACH = 2, MIMIC_TRAPPED = 3 }

class GuardianTarget extends Node3D:
	var chest_id := ""
	var max_hp := 36
	var hp := 36
	var seed_val := 0.0
	var age := 0.0
	var hit_age := 9.0
	var orbit_angle := 0.0
	var orbit_radius := 3.6
	var fire_cd := 1.8
	var anchor := Vector3.ZERO
	var velocity := Vector3.ZERO
	var yaw := 0.0
	var dead := false

class PuzzleTarget extends Node3D:
	var chest_id := ""
	var orb_index := 0
	var max_hp := 12
	var hp := 12
	var orbit_r := 6.5
	var phase := 0.0
	var anchor := Vector3.ZERO
	var hit_done := false

var stage: Node
var entries: Array[Dictionary] = []
var _by_id: Dictionary = {}
var _rng := RandomNumberGenerator.new()

# Pooled rendering batches
var _sparkle_mm: MultiMesh
var _sparkle_node: MultiMeshInstance3D
var _guardian_batch: WildBatch
var _guardian_nodes: Array[GuardianTarget] = []
var _puzzle_orb_nodes: Array[PuzzleTarget] = []

# Active interaction state (opening chest or bitten by mimic)
var state := State.IDLE
var active_entry: Dictionary = {}
var _state_time := 0.0
var _mimic_progress := 0.0
var _mimic_clock := 0.0
var _kick_boost := 0.0
var _was_mounted_before := false
var _lock_origin := Vector3.ZERO
var _lock_facing := 0.0
var _clock := 0.0
var _ring_trial_id := ""
var _ring_trial_left := 0.0

func _ready() -> void:
	name = "WorldChests"
	var smesh := Models.golden_sparkle_mesh()
	_sparkle_mm = MultiMesh.new()
	_sparkle_mm.transform_format = MultiMesh.TRANSFORM_3D
	_sparkle_mm.use_colors = false
	_sparkle_mm.mesh = smesh
	_sparkle_mm.instance_count = MAX_SPARKLES
	_sparkle_mm.visible_instance_count = 0
	_sparkle_node = MultiMeshInstance3D.new()
	_sparkle_node.name = "ChestGoldenMotes"
	_sparkle_node.multimesh = _sparkle_mm
	_sparkle_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sparkle_node)

	_guardian_batch = WildBatch.new(self, "ChestGuardianFairies", WildModels.fairy(), MAX_GUARDIANS, 2.2)

func setup(world: Node) -> void:
	stage = world
	_clear_active_nodes()
	entries.clear()
	_by_id.clear()
	state = State.IDLE
	active_entry = {}
	_mimic_progress = 0.0
	_ring_trial_id = ""
	_ring_trial_left = 0.0
	_generate_layout()
	sync_from_pack()

func _clear_active_nodes() -> void:
	for e in entries:
		_unload_entry_visuals(e)
	_guardian_nodes.clear()
	_puzzle_orb_nodes.clear()
	if _sparkle_mm:
		_sparkle_mm.visible_instance_count = 0
	if _guardian_batch:
		_guardian_batch.begin()
		_guardian_batch.finish()

func _generate_layout() -> void:
	if stage == null or stage.geo == null:
		return
	var geo: Geography = stage.geo
	_rng.seed = 20260422
	var placed_xz: Array[Vector2] = []
	# Avoid spawn camps, shrine core, teleport circles, boss arenas
	var exclusions := [
		Vector2(geo.forest_entry.x, geo.forest_entry.y),
		Geography.FOREST + Vector2(12.0, -17.0),
		Geography.SHRINE,
		Vector2(-30.0, geo.shore_z(-30.0) + 12.0),
		geo.forest_entry + Vector2(6.5, -5.5),
		geo.lake_spawn + Vector2(16.0, 6.0),
		Geography.SHRINE + Vector2(0.0, 48.0),
		Vector2(-5370.0, -4960.0),
		Vector2(-5322.0, -4924.0),
	]

	# Seed 4 varied discovery chests within 42..145m of Forest spawn so players encounter every mechanic organically
	var spawn_xz := geo.forest_entry
	var starter_offsets := [
		{"tier": Models.Tier.SUEKICHI, "mimic": false, "pz": Puzzle.NONE, "dx": 42.0, "dz": -24.0},
		{"tier": Models.Tier.CHUKICHI, "mimic": false, "pz": Puzzle.TARGETS, "dx": -68.0, "dz": -48.0},
		{"tier": Models.Tier.DAIKICHI, "mimic": false, "pz": Puzzle.NONE, "dx": 108.0, "dz": 54.0},
		{"tier": Models.Tier.SUEKICHI, "mimic": true, "pz": Puzzle.NONE, "dx": -118.0, "dz": 66.0},
	]
	var region_counts := {
		"forest": {"sue": 30, "chu": 15, "dai": 5, "mimic": 5},
		"lake": {"sue": 30, "chu": 15, "dai": 5, "mimic": 5},
		"mountain": {"sue": 30, "chu": 15, "dai": 5, "mimic": 5},
	}
	var forest_pre_sue := 0
	var forest_pre_chu := 0
	var forest_pre_dai := 0
	var forest_pre_mimic := 0

	var id_counter := 0
	for st in starter_offsets:
		var cand := _snap_valid_xz("forest", spawn_xz + Vector2(float(st.dx), float(st.dz)), placed_xz, exclusions, 26.0, geo)
		if cand.x > -90000.0:
			placed_xz.append(cand)
			var e := _make_entry(id_counter, "forest", int(st.tier), bool(st.mimic), int(st.pz), geo, cand)
			entries.append(e)
			_by_id[e.id] = e
			id_counter += 1
			if bool(st.mimic): forest_pre_mimic += 1
			elif int(st.tier) == Models.Tier.SUEKICHI: forest_pre_sue += 1
			elif int(st.tier) == Models.Tier.CHUKICHI: forest_pre_chu += 1
			else: forest_pre_dai += 1

	for region in REGIONS:
		var plan: Array[Dictionary] = []
		var counts: Dictionary = region_counts[region]
		var n_dai := int(counts.dai) - (forest_pre_dai if region == "forest" else 0)
		var n_chu := int(counts.chu) - (forest_pre_chu if region == "forest" else 0)
		var n_sue := int(counts.sue) - (forest_pre_sue if region == "forest" else 0)
		var n_mim := int(counts.mimic) - (forest_pre_mimic if region == "forest" else 0)

		for i in n_dai:
			plan.append({"tier": Models.Tier.DAIKICHI, "mimic": false, "pz": Puzzle.NONE})
		var total_chu_pz := 7 - (1 if region == "forest" and forest_pre_chu > 0 else 0)
		var pz_cycle := [Puzzle.TARGETS, Puzzle.LANTERNS, Puzzle.RINGS, Puzzle.WISP]
		for i in n_chu:
			var pz := int(pz_cycle[i % pz_cycle.size()]) if i < total_chu_pz else Puzzle.NONE
			plan.append({"tier": Models.Tier.CHUKICHI, "mimic": false, "pz": pz})
		for i in n_mim:
			plan.append({"tier": Models.Tier.SUEKICHI if (i % 3 != 0) else Models.Tier.CHUKICHI, "mimic": true, "pz": Puzzle.NONE})
		for i in n_sue:
			plan.append({"tier": Models.Tier.SUEKICHI, "mimic": false, "pz": Puzzle.NONE})

		var sep := 38.0 if region == "forest" else (46.0 if region == "lake" else 68.0)
		var region_slots := _sample_region_points(region, plan.size(), placed_xz, exclusions, sep, geo)
		for idx in plan.size():
			var spec := plan[idx]
			var xz: Vector2 = region_slots[idx]
			placed_xz.append(xz)
			var e := _make_entry(id_counter, region, int(spec.tier), bool(spec.mimic), int(spec.pz), geo, xz)
			entries.append(e)
			_by_id[e.id] = e
			id_counter += 1

func _sample_region_points(region: String, needed: int, existing: Array[Vector2], exclusions: Array, min_sep: float, geo: Geography) -> Array[Vector2]:
	var chosen: Array[Vector2] = []
	var sep_cur := min_sep
	# Stratified grid sectors ensure even coverage rather than central clumping
	var cols := 8
	var rows := 7
	var rect := _region_bounds(region)
	var cw := rect.size.x / float(cols)
	var ch := rect.size.y / float(rows)
	var sector_order: Array[int] = []
	for s in cols * rows:
		sector_order.append(s)
	for pass_idx in 4:
		if chosen.size() >= needed:
			break
		# Shuffle sectors deterministically
		for i in range(sector_order.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var tmp := sector_order[i]
			sector_order[i] = sector_order[j]
			sector_order[j] = tmp
		for sector in sector_order:
			if chosen.size() >= needed:
				break
			var gx := sector % cols
			var gz := sector / cols
			for trial in 16:
				var x := rect.position.x + (float(gx) + _rng.randf_range(0.08, 0.92)) * cw
				var z := rect.position.y + (float(gz) + _rng.randf_range(0.08, 0.92)) * ch
				var cand := Vector2(x, z)
				if _valid_region_point(region, cand, existing, chosen, exclusions, sep_cur, geo):
					chosen.append(cand)
					break
		sep_cur *= 0.72
	# Emergency fill within valid region bounds if any sector was water/cliff
	var guard := 0
	while chosen.size() < needed and guard < 1800:
		guard += 1
		var cand := Vector2(
			_rng.randf_range(rect.position.x, rect.end.x),
			_rng.randf_range(rect.position.y, rect.end.y)
		)
		if _valid_region_point(region, cand, existing, chosen, exclusions, maxf(14.0, sep_cur * 0.6), geo):
			chosen.append(cand)
	return chosen

func _region_bounds(region: String) -> Rect2:
	match region:
		"forest":
			return Rect2(Geography.FOREST.x - 860.0, Geography.FOREST.y - 680.0, 1720.0, 1360.0)
		"lake":
			return Rect2(-1020.0, -1980.0, 1920.0, 3260.0)
		_:
			return Rect2(-7200.0, -5400.0, 4800.0, 3200.0)

func _valid_region_point(region: String, p: Vector2, existing: Array[Vector2], local_list: Array[Vector2], exclusions: Array, min_sep: float, geo: Geography) -> bool:
	if not Rect2(Geography.MIN_BOUND + Vector2(80, 80), Geography.MAX_BOUND - Geography.MIN_BOUND - Vector2(160, 160)).has_point(p):
		return false
	if geo.path_distance(p) < 3.2:
		return false
	if Geography.Village.excludes_tree(p, 6.0):
		return false
	for ex: Vector2 in exclusions:
		if p.distance_squared_to(ex) < 22.0 * 22.0:
			return false
	var h := geo.height(p)
	match region:
		"forest":
			if geo.forest_weight(p) < 0.23 or h < 0.5:
				return false
		"lake":
			if h < 0.48 or h > 160.0:
				return false
			if geo.coast(p) > 360.0:
				return false
		"mountain":
			if p.y > -2050.0 or h < 12.0:
				return false
			var grad := absf(geo.atlas_height(p + Vector2(4.0, 0.0)) - geo.atlas_height(p - Vector2(4.0, 0.0))) \
				+ absf(geo.atlas_height(p + Vector2(0.0, 4.0)) - geo.atlas_height(p - Vector2(0.0, 4.0)))
			if grad > 12.0:
				return false
	var sep_sq := min_sep * min_sep
	for o: Vector2 in existing:
		if p.distance_squared_to(o) < sep_sq:
			return false
	for o: Vector2 in local_list:
		if p.distance_squared_to(o) < sep_sq:
			return false
	return true

func _snap_valid_xz(region: String, guess: Vector2, existing: Array[Vector2], exclusions: Array, min_sep: float, geo: Geography) -> Vector2:
	if _valid_region_point(region, guess, existing, [], exclusions, min_sep, geo):
		return guess
	for ring in 8:
		var r := float(ring + 1) * 5.0
		for k in 8:
			var ang := TAU * float(k) / 8.0
			var cand := guess + Vector2(cos(ang), sin(ang)) * r
			if _valid_region_point(region, cand, existing, [], exclusions, min_sep, geo):
				return cand
	return Vector2(-99999.0, -99999.0)

func _make_entry(idx: int, region: String, tier: int, is_mimic: bool, puzzle: int, geo: Geography, xz: Vector2) -> Dictionary:
	var id := "chest_%s_%03d" % [region, idx]
	var y := geo.height(xz)
	var pos := Vector3(xz.x, maxf(y, 0.25), xz.y)
	var yaw := _rng.randf() * TAU
	# Face roughly toward regional landmarks / trails so chests feel intentional
	var toward := (Geography.FOREST if region == "forest" else (Vector2.ZERO if region == "lake" else Vector2(-5370.0, -4960.0))) - xz
	if toward.length_squared() > 4.0:
		yaw = atan2(toward.x, toward.y) + _rng.randf_range(-0.65, 0.65)
	var guardians_n := 0
	if tier == Models.Tier.DAIKICHI and not is_mimic:
		guardians_n = 4 if region == "mountain" else 3
	return {
		"id": id,
		"region": region,
		"tier": tier,
		"mimic": is_mimic,
		"puzzle": puzzle,
		"pos": pos,
		"yaw": yaw,
		"scale": Models.tier_scale(tier),
		"opened": false,
		"unsealed": (tier != Models.Tier.DAIKICHI and puzzle == Puzzle.NONE) or is_mimic,
		"guardians_total": guardians_n,
		"guardians_alive": guardians_n,
		"puzzle_state": {},
		"visual": null,
		"guardians": [],
		"puzzle_nodes": [],
	}

func sync_from_pack() -> void:
	if stage == null or stage.pack == null:
		return
	var oc: Dictionary = stage.pack.opened_chests
	var uc: Dictionary = stage.pack.unsealed_chests
	for e in entries:
		var id: String = str(e.id)
		e.opened = oc.get(id, false) == true
		if e.opened or uc.get(id, false) == true:
			e.unsealed = true
			e.guardians_alive = 0
		elif int(e.tier) == Models.Tier.DAIKICHI and not bool(e.mimic):
			e.unsealed = false
			e.guardians_alive = int(e.guardians_total)
		elif int(e.puzzle) != Puzzle.NONE and not bool(e.mimic):
			e.unsealed = false
		_sync_visual_state(e)

func _sync_visual_state(e: Dictionary) -> void:
	var vis: Variant = e.get("visual")
	if vis == null:
		return
	var seal: Variant = vis.get("seal")
	if seal != null and is_instance_valid(seal):
		seal.visible = not bool(e.unsealed) and not bool(e.opened)
	var lid: Variant = vis.get("lid_pivot")
	if lid != null and is_instance_valid(lid):
		if bool(e.opened):
			lid.rotation.x = -0.38 if bool(e.mimic) else -1.85
		elif state != State.IDLE and active_entry.get("id", "") == e.id:
			pass
		else:
			lid.rotation.x = 0.0

func _tier_label(e: Dictionary) -> String:
	match int(e.tier):
		Models.Tier.DAIKICHI: return "大吉宝箱"
		Models.Tier.CHUKICHI: return "中吉宝箱"
		_: return "末吉宝箱"

func _load_entry_visuals(e: Dictionary) -> void:
	if e.get("visual") != null:
		return
	var need_seal: bool = (int(e.tier) == Models.Tier.DAIKICHI or int(e.puzzle) != Puzzle.NONE) and not bool(e.mimic)
	var built := Models.build_chest(int(e.tier), bool(e.mimic), need_seal)
	var root: Node3D = built.root
	root.position = e.pos
	root.rotation.y = float(e.yaw)
	add_child(root)
	e["visual"] = built
	_sync_visual_state(e)

	if bool(e.opened):
		return

	# Spawn guardian fairies if 大吉 & still sealed
	if int(e.tier) == Models.Tier.DAIKICHI and not bool(e.mimic) and not bool(e.unsealed):
		var g_list: Array = []
		var count: int = int(e.guardians_total)
		for i in count:
			var g := GuardianTarget.new()
			g.chest_id = str(e.id)
			g.anchor = e.pos + Vector3(0.0, 2.35 + 0.3 * float(i % 2), 0.0)
			g.orbit_angle = TAU * float(i) / float(maxi(1, count))
			g.orbit_radius = 3.4 + 0.6 * float(i % 2)
			g.seed_val = float(i) * 0.37 + float(e.yaw)
			g.max_hp = 42 if str(e.region) == "mountain" else 34
			g.hp = g.max_hp
			g.fire_cd = 1.4 + 0.45 * float(i)
			g.position = g.anchor + Vector3(cos(g.orbit_angle) * g.orbit_radius, 0.0, sin(g.orbit_angle) * g.orbit_radius)
			add_child(g)
			g_list.append(g)
			_guardian_nodes.append(g)
		e["guardians"] = g_list
		e["guardians_alive"] = count

	# Spawn mini-puzzle props if 中吉 puzzle & not yet solved
	var pz := int(e.puzzle)
	if pz != Puzzle.NONE and not bool(e.unsealed) and not bool(e.mimic):
		_setup_puzzle_nodes(e, pz)

func _setup_puzzle_nodes(e: Dictionary, pz: int) -> void:
	var pnodes: Array = []
	var pstate: Dictionary = {}
	var base: Vector3 = e.pos
	var geo: Geography = stage.geo
	match pz:
		Puzzle.TARGETS:
			var list: Array = []
			for i in 3:
				var orb_t := PuzzleTarget.new()
				orb_t.chest_id = str(e.id)
				orb_t.orb_index = i
				orb_t.orbit_r = 5.5 + 1.8 * float(i)
				orb_t.phase = TAU * float(i) / 3.0
				orb_t.anchor = base + Vector3(0.0, 2.4 + 0.7 * float(i % 2), 0.0)
				orb_t.position = orb_t.anchor + Vector3(cos(orb_t.phase) * orb_t.orbit_r, 0.0, sin(orb_t.phase) * orb_t.orbit_r)
				var mesh := Models.make_target_orb()
				orb_t.add_child(mesh)
				add_child(orb_t)
				pnodes.append(orb_t)
				_puzzle_orb_nodes.append(orb_t)
				list.append(orb_t)
			pstate = {"targets": list, "left": 3}
		Puzzle.LANTERNS:
			var lanterns: Array = []
			for i in 3:
				var ang := float(e.yaw) + (float(i) - 1.0) * 1.15
				var offset := Vector2(sin(ang), cos(ang)) * 5.8
				var xz := Vector2(base.x, base.z) + offset
				var lp := Vector3(xz.x, maxf(geo.height(xz), 0.25), xz.y)
				var built_l := Models.make_lantern()
				var lnode: Node3D = built_l.node
				lnode.position = lp
				add_child(lnode)
				pnodes.append(lnode)
				lanterns.append({"node": lnode, "pos": lp, "firebox": built_l.firebox, "off": built_l.off, "on": built_l.on, "lit": false})
			pstate = {"lanterns": lanterns, "lit_count": 0}
		Puzzle.RINGS:
			var ring_list: Array = []
			var forward := Vector3(sin(float(e.yaw)), 0.0, cos(float(e.yaw))).normalized()
			var right := Vector3(forward.z, 0.0, -forward.x)
			for i in 3:
				var rpos := base + forward * (8.5 + float(i) * 9.5) + right * sin(float(i) * 1.4) * 5.5 + Vector3.UP * (2.6 + float(i) * 1.3)
				var rnode := Models.make_star_ring()
				rnode.position = rpos
				rnode.look_at(rpos + forward, Vector3.UP)
				rnode.visible = false
				add_child(rnode)
				pnodes.append(rnode)
				ring_list.append({"node": rnode, "pos": rpos, "cleared": false})
			pstate = {"rings": ring_list, "cleared_count": 0, "started": false}
		Puzzle.WISP:
			var wnode := Models.make_wisp()
			var wp := base + Vector3(0.0, 1.5, 0.0)
			wnode.position = wp
			add_child(wnode)
			pnodes.append(wnode)
			pstate = {"wisp": wnode, "step": 0, "target_pos": wp, "cooldown": 0.0}
	e["puzzle_nodes"] = pnodes
	e["puzzle_state"] = pstate

func _unload_entry_visuals(e: Dictionary) -> void:
	var vis: Variant = e.get("visual")
	if vis != null:
		var root: Variant = vis.get("root")
		if root != null and is_instance_valid(root):
			root.queue_free()
		e["visual"] = null
	var g_list: Array = e.get("guardians", [])
	for g in g_list:
		if is_instance_valid(g):
			_guardian_nodes.erase(g)
			g.queue_free()
	g_list.clear()
	var pnodes: Array = e.get("puzzle_nodes", [])
	for n in pnodes:
		if is_instance_valid(n):
			if n is PuzzleTarget:
				_puzzle_orb_nodes.erase(n)
			n.queue_free()
	pnodes.clear()
	e["puzzle_state"] = {}

func is_locking_player() -> bool:
	return state != State.IDLE

func is_mimic_trapped() -> bool:
	return state == State.MIMIC_TRAPPED

func mimic_progress() -> float:
	return _mimic_progress if state == State.MIMIC_TRAPPED else -1.0

func step(dt: float, player_pos: Vector3) -> void:
	if stage == null:
		return
	_clock += dt
	var in_sq := STREAM_IN_DIST * STREAM_IN_DIST
	var out_sq := STREAM_OUT_DIST * STREAM_OUT_DIST

	# 1. Stream chest visuals in/out based on horizontal distance
	for e in entries:
		var dx: float = float(e.pos.x) - player_pos.x
		var dz: float = float(e.pos.z) - player_pos.z
		var dsq := dx * dx + dz * dz
		var loaded: bool = e.get("visual") != null
		var keep_locked: bool = state != State.IDLE and str(active_entry.get("id", "")) == str(e.id)
		if not loaded and dsq <= in_sq:
			_load_entry_visuals(e)
		elif loaded and not keep_locked and dsq >= out_sq:
			_unload_entry_visuals(e)

	# 2. Update golden motes, seals, guardian fairies, and mini-puzzles for loaded chests
	var sparkle_idx := 0
	_guardian_batch.begin()
	var combat: Node = stage.combat
	var boss_busy: bool = combat != null and combat.current_boss().active
	for e in entries:
		var vis: Variant = e.get("visual")
		if vis == null:
			continue
		var tier: int = int(e.tier)
		var is_open: bool = bool(e.opened)
		# Golden particles around 中吉 (subtle) & 大吉 (abundant) unopened chests
		if not is_open and tier >= Models.Tier.CHUKICHI:
			var count := 6 if tier == Models.Tier.CHUKICHI else 22
			var rad := 1.15 if tier == Models.Tier.CHUKICHI else 2.25
			for k in count:
				if sparkle_idx >= MAX_SPARKLES:
					break
				var a := _clock * (1.2 + 0.25 * float(k % 3)) + TAU * float(k) / float(count) + float(e.yaw)
				var h := 0.28 + fposmod(_clock * 0.65 + float(k) * 0.29, 1.35 if tier == Models.Tier.CHUKICHI else 2.25)
				var r := rad * (0.65 + 0.35 * sin(_clock * 1.7 + float(k)))
				var pos := Vector3(e.pos.x + cos(a) * r, e.pos.y + h, e.pos.z + sin(a) * r)
				var scl := (0.72 if tier == Models.Tier.CHUKICHI else 1.15) * (0.65 + 0.35 * sin(_clock * 3.1 + float(k)))
				var xf := Transform3D(Basis.from_euler(Vector3(0.0, a * 2.0, 0.0)).scaled(Vector3.ONE * scl), pos)
				_sparkle_mm.set_instance_transform(sparkle_idx, xf)
				sparkle_idx += 1

		var seal: Variant = vis.get("seal")
		if seal != null and is_instance_valid(seal) and seal.visible:
			seal.rotation.y += dt * 0.65
			var disc := seal.get_child(0) as MeshInstance3D
			if disc and disc.material_override is ShaderMaterial:
				(disc.material_override as ShaderMaterial).set_shader_parameter("clock_time", _clock * 1.4)

		# Update Guardian Fairies
		var g_list: Array = e.get("guardians", [])
		for g: GuardianTarget in g_list:
			if not is_instance_valid(g) or g.dead:
				continue
			g.age += dt
			g.hit_age += dt
			var ang := g.orbit_angle + g.age * 0.72
			var goal := g.anchor + Vector3(cos(ang) * g.orbit_radius, 0.35 * sin(g.age * 2.1 + g.seed_val), sin(ang) * g.orbit_radius)
			var prior := g.position
			g.position = g.position.lerp(goal, 1.0 - exp(-dt * 4.5))
			g.velocity = (g.position - prior) / maxf(dt, 0.001)
			var to_p := player_pos - g.position
			if Vector2(to_p.x, to_p.z).length_squared() > 0.04:
				g.yaw = lerp_angle(g.yaw, atan2(-to_p.x, -to_p.z), 1.0 - exp(-dt * 6.0))
			var flash := clampf(1.0 - g.hit_age / 0.16, 0.0, 0.99)
			var xf := Transform3D(Basis(Vector3.UP, g.yaw).scaled(Vector3.ONE * 1.08), g.position)
			_guardian_batch.push(xf, Color(0.0 + flash, g.seed_val, 1.0, 0.0))

			# Fire sparse crimson/gold fairy shots when player challenges within 26m (and not during Boss fights)
			if not boss_busy and state == State.IDLE and g.position.distance_squared_to(player_pos) <= 26.0 * 26.0:
				g.fire_cd -= dt
				if g.fire_cd <= 0.0 and combat != null and combat.wild != null:
					g.fire_cd = 2.4 + 0.5 * fmod(g.seed_val, 1.0)
					var dir := (player_pos + Vector3.UP * 0.65 - g.position).normalized()
					for s in 3:
						var aim := dir.rotated(Vector3.UP, (float(s) - 1.0) * 0.24)
						combat.wild.field.emit(g.position + Vector3.UP * 0.2, aim, 9.8, 6, 0.0)

		# Update mini-puzzle props
		if not is_open and not bool(e.unsealed) and int(e.puzzle) != Puzzle.NONE:
			_step_puzzle(e, dt, player_pos)

	_sparkle_mm.visible_instance_count = sparkle_idx
	if sparkle_idx > 0:
		_sparkle_mm.custom_aabb = AABB(player_pos - Vector3(STREAM_OUT_DIST, 60, STREAM_OUT_DIST), Vector3(STREAM_OUT_DIST * 2.0, 140, STREAM_OUT_DIST * 2.0))
	_guardian_batch.finish()

	if not _ring_trial_id.is_empty():
		_ring_trial_left -= dt
		if _ring_trial_left <= 0.0:
			var te: Dictionary = _by_id.get(_ring_trial_id, {})
			_ring_trial_id = ""
			if not te.is_empty() and not bool(te.unsealed):
				var ps: Dictionary = te.get("puzzle_state", {})
				ps["started"] = false
				ps["cleared_count"] = 0
				for r: Dictionary in ps.get("rings", []):
					r.cleared = false
					if is_instance_valid(r.node):
						r.node.visible = false
				if stage.api:
					stage.api.message("时间到 · 回到中吉宝箱前即可重新挑战金星穿越环")

	# 3. Step active chest opening / mimic struggle cutscene
	_step_active_interaction(dt)

func _step_puzzle(e: Dictionary, dt: float, player_pos: Vector3) -> void:
	var ps: Dictionary = e.get("puzzle_state", {})
	match int(e.puzzle):
		Puzzle.TARGETS:
			for orb_t: PuzzleTarget in ps.get("targets", []):
				if not is_instance_valid(orb_t) or orb_t.hit_done:
					continue
				orb_t.phase += dt * 0.95
				orb_t.position = orb_t.anchor + Vector3(cos(orb_t.phase) * orb_t.orbit_r, 0.45 * sin(orb_t.phase * 1.8), sin(orb_t.phase) * orb_t.orbit_r)
				var visual_orb := orb_t.get_child(0)
				if visual_orb != null:
					var r: Variant = visual_orb.get_meta("ring", null)
					if r != null and is_instance_valid(r):
						(r as Node3D).rotation.y += dt * 2.4
		Puzzle.LANTERNS:
			for lan: Dictionary in ps.get("lanterns", []):
				if not bool(lan.lit) and lan.pos.distance_squared_to(player_pos) <= 2.6 * 2.6:
					_light_lantern(e, lan)
		Puzzle.RINGS:
			if bool(ps.get("started", false)):
				for r: Dictionary in ps.get("rings", []):
					if bool(r.cleared) or not is_instance_valid(r.node):
						continue
					r.node.rotate_z(dt * 1.5)
					if (r.pos as Vector3).distance_to(player_pos + Vector3.UP * 0.7) <= 3.1:
						r.cleared = true
						r.node.visible = false
						ps["cleared_count"] = int(ps.get("cleared_count", 0)) + 1
						stage.combat._sound("pickup")
						if int(ps.cleared_count) >= ps.rings.size():
							_ring_trial_id = ""
							_unseal_chest(e, "✦ 穿环试炼完成 · 中吉宝箱封印解除！")
						elif stage.api:
							stage.api.message("穿过金星环 (%d/%d) · 剩余 %.0f 秒" % [int(ps.cleared_count), ps.rings.size(), maxf(1.0, _ring_trial_left)])
						break
		Puzzle.WISP:
			var wnode: Variant = ps.get("wisp")
			if wnode != null and is_instance_valid(wnode):
				ps["cooldown"] = maxf(0.0, float(ps.get("cooldown", 0.0)) - dt)
				var goal: Vector3 = ps.get("target_pos", e.pos + Vector3.UP * 1.5)
				wnode.position = (wnode.position as Vector3).lerp(goal, 1.0 - exp(-dt * 5.2))
				wnode.position.y += 0.008 * sin(_clock * 4.5)
				wnode.rotation.y += dt * 2.2
				if float(ps.cooldown) <= 0.0 and (wnode.position as Vector3).distance_to(player_pos + Vector3.UP * 0.8) <= 3.0:
					var st: int = int(ps.get("step", 0))
					if st < 2:
						ps["step"] = st + 1
						ps["cooldown"] = 0.65
						var ang := float(e.yaw) + float(st + 1) * 1.85
						var xz := Vector2(e.pos.x + cos(ang) * (8.5 + float(st) * 4.5), e.pos.z + sin(ang) * (8.5 + float(st) * 4.5))
						ps["target_pos"] = Vector3(xz.x, maxf(stage.geo.height(xz), 0.35) + 1.8, xz.y)
						stage.combat._sound("graze")
						if stage.api:
							stage.api.message("✦ 调皮光灵溜走了！追上去触碰它 (%d/3)" % [st + 1])
					else:
						wnode.queue_free()
						ps["wisp"] = null
						_unseal_chest(e, "✦ 抓到调皮光灵了！中吉宝箱封印解除！")

func _light_lantern(e: Dictionary, lan: Dictionary) -> void:
	if bool(lan.lit):
		return
	lan.lit = true
	var fb: MeshInstance3D = lan.firebox
	if is_instance_valid(fb):
		fb.material_override = lan.on
	var ps: Dictionary = e.get("puzzle_state", {})
	ps["lit_count"] = int(ps.get("lit_count", 0)) + 1
	stage.combat.pool.burst(lan.pos + Vector3.UP * 1.4, false, false)
	stage.combat._sound("pickup")
	var total := (ps.get("lanterns", []) as Array).size()
	if int(ps.lit_count) >= total:
		_unseal_chest(e, "✦ 石灯笼全部点亮 · 中吉宝箱封印解除！")
	elif stage.api:
		stage.api.message("点亮灵灯 (%d/%d)" % [int(ps.lit_count), total])

func _unseal_chest(e: Dictionary, notice: String) -> void:
	e.unsealed = true
	if stage != null and stage.pack != null:
		stage.pack.mark_chest_unsealed(str(e.id))
	_sync_visual_state(e)
	if stage != null and stage.combat != null:
		stage.combat.pool.burst(e.pos + Vector3.UP * 0.6, false, true)
		stage.combat.pool.flare(e.pos + Vector3.UP * 0.6, Pool.Flare.BREAK, 3.8, 0.55)
		stage.combat._sound("break")
		if stage.api and not notice.is_empty():
			stage.api.message(notice)

## Combat targeting & hit interface for Guardian Fairies, Yin-Yang Targets & Stone Lanterns
func live_targets() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for g in _guardian_nodes:
		if is_instance_valid(g) and not g.dead:
			out.append(g)
	for o in _puzzle_orb_nodes:
		if is_instance_valid(o) and not o.hit_done:
			out.append(o)
	return out

func trace(a: Vector3, delta: Vector3, best: float) -> Dictionary:
	var found := {}
	for g in _guardian_nodes:
		if not is_instance_valid(g) or g.dead:
			continue
		var t := Trace.ellipsoid_fraction(a, delta, g.position, Vector3.ONE / 0.68)
		if t < best:
			best = t
			found = {"t": t, "chest_target": g}
	for o in _puzzle_orb_nodes:
		if not is_instance_valid(o) or o.hit_done:
			continue
		var t := Trace.ellipsoid_fraction(a, delta, o.position, Vector3.ONE / 0.72)
		if t < best:
			best = t
			found = {"t": t, "chest_target": o}
	return found

func damage(node: Node3D, amount: int) -> bool:
	if node is GuardianTarget:
		var g := node as GuardianTarget
		if g.dead or amount <= 0:
			return false
		g.hp = maxi(0, g.hp - amount)
		g.hit_age = 0.0
		if g.hp <= 0:
			g.dead = true
			if stage and stage.combat:
				stage.combat.pool.burst(g.position, false, true)
				stage.combat.pool.flare(g.position, Pool.Flare.BREAK, 1.8, 0.35)
				stage.combat._sound("retreat")
			var e: Dictionary = _by_id.get(g.chest_id, {})
			if not e.is_empty():
				e.guardians_alive = maxi(0, int(e.guardians_alive) - 1)
				if int(e.guardians_alive) <= 0 and not bool(e.unsealed):
					_unseal_chest(e, "✦ 守护妖精全数击退 · 大吉宝箱的红色魔法阵解除了！")
			return true
		return false
	elif node is PuzzleTarget:
		var orb := node as PuzzleTarget
		if orb.hit_done or amount <= 0:
			return false
		orb.hp = maxi(0, orb.hp - amount)
		if orb.hp <= 0:
			orb.hit_done = true
			orb.hide()
			if stage and stage.combat:
				stage.combat.pool.burst(orb.position, false, true)
				stage.combat._sound("shatter")
			var e: Dictionary = _by_id.get(orb.chest_id, {})
			if not e.is_empty():
				var ps: Dictionary = e.get("puzzle_state", {})
				ps["left"] = maxi(0, int(ps.get("left", 1)) - 1)
				if int(ps.left) <= 0 and not bool(e.unsealed):
					_unseal_chest(e, "✦ 封印阴阳靶全破 · 中吉宝箱封印解除！")
				elif stage and stage.api:
					stage.api.message("击破封印阴阳靶 · 剩余 %d 枚" % int(ps.left))
			return true
	return false

## Interaction & Opening / Mimic Struggle
func nearest_interactable(player_pos: Vector3) -> Dictionary:
	if state != State.IDLE:
		return {}
	var best_d2 := 4.4 * 4.4
	var found := {}
	for e in entries:
		if bool(e.opened):
			continue
		var d2 := (e.pos as Vector3).distance_squared_to(player_pos)
		if d2 <= best_d2:
			best_d2 = d2
			found = e
			continue
		# Check nearby unlit stone lantern interaction
		if int(e.puzzle) == Puzzle.LANTERNS and not bool(e.unsealed):
			var ps: Dictionary = e.get("puzzle_state", {})
			for lan: Dictionary in ps.get("lanterns", []):
				if not bool(lan.lit) and (lan.pos as Vector3).distance_squared_to(player_pos) <= 3.6 * 3.6:
					return {"action": "chest_lantern", "entry": e, "lantern": lan, "text": "点亮灵灯"}
	if not found.is_empty():
		var tier_txt := _tier_label(found)
		var label := "开启" + tier_txt
		if not bool(found.unsealed):
			if int(found.tier) == Models.Tier.DAIKICHI:
				label = "查看封印 · 需击败守护妖精"
			else:
				label = "触发机关 · " + _puzzle_name(int(found.puzzle))
		return {"action": "chest", "entry": found, "text": label}
	return {}

func _puzzle_name(pz: int) -> String:
	match pz:
		Puzzle.TARGETS: return "击破周围阴阳靶"
		Puzzle.LANTERNS: return "点亮三盏石灯笼"
		Puzzle.RINGS: return "挑战金星穿越环"
		Puzzle.WISP: return "追捕调皮光灵"
		_: return "机关"

func interact(info: Dictionary) -> void:
	if state != State.IDLE or stage == null:
		return
	if str(info.get("action", "")) == "chest_lantern":
		_light_lantern(info.entry, info.lantern)
		return
	var e: Dictionary = info.get("entry", {})
	if e.is_empty() or bool(e.opened):
		return
	_load_entry_visuals(e)
	if not bool(e.unsealed):
		if int(e.tier) == Models.Tier.DAIKICHI:
			if stage.api:
				stage.api.message("❖ 红色魔法阵封锁中 · 请先击败周围的 %d 只守护妖精！" % int(e.guardians_alive))
			stage.combat._sound("shatter")
			return
		var pz := int(e.puzzle)
		if pz == Puzzle.RINGS:
			var ps: Dictionary = e.get("puzzle_state", {})
			ps["started"] = true
			ps["cleared_count"] = 0
			for r: Dictionary in ps.get("rings", []):
				r.cleared = false
				if is_instance_valid(r.node):
					r.node.visible = true
			_ring_trial_id = str(e.id)
			_ring_trial_left = 24.0
			stage.combat._sound("pickup")
			if stage.api:
				stage.api.message("✦ 金星穿越环已展开！24 秒内穿过 3 道金环即可解锁中吉宝箱！")
		elif stage.api:
			stage.api.message("❖ 中吉宝箱机关封印中：%s" % _puzzle_name(pz))
		return

	# Dismount Marisa cleanly in front of chest (+Z of chest)
	active_entry = e
	_was_mounted_before = bool(stage.pilot.mounted)
	if stage.pilot.mounted:
		stage._set_mount(false, false)
	var fwd := Vector3(sin(float(e.yaw)), 0.0, cos(float(e.yaw))).normalized()
	var stand_dist := 0.275 * float(e.scale) + 0.42
	var seat: Vector3 = e.pos + fwd * stand_dist
	seat.y = maxf(stage._camera_floor(seat), float(e.pos.y))
	_lock_origin = seat
	_lock_facing = wrapf(atan2(fwd.x, fwd.z), -PI, PI) # face -fwd (toward chest)
	stage.pilot.snap(seat, e.pos + Vector3(0.0, 0.45 * float(e.scale), 0.0))
	stage.pilot.yaw = _lock_facing
	stage.pilot.ground_heading = _lock_facing
	stage.pilot.view_pivot.rotation = Vector3(0.0, _lock_facing, 0.0)
	_state_time = 0.0
	_kick_boost = 0.0
	if bool(e.mimic):
		state = State.MIMIC_REACH
		_mimic_progress = 0.0
		_mimic_clock = 0.0
	else:
		state = State.OPENING
		stage.combat._sound("pickup")

func struggle_mimic() -> void:
	if state != State.MIMIC_TRAPPED:
		return
	_mimic_progress = minf(1.0, _mimic_progress + 0.19)
	_kick_boost = 1.0
	if stage and stage.combat:
		stage.combat._sound("hit")
		stage.combat.shake(0.08, 7.0)
		stage.combat._notify()

func _step_active_interaction(dt: float) -> void:
	if state == State.IDLE or active_entry.is_empty():
		return
	var vis: Variant = active_entry.get("visual")
	var lid: Node3D = vis.get("lid_pivot") if vis != null else null
	var cs: float = float(active_entry.scale)
	var fwd := Vector3(sin(float(active_entry.yaw)), 0.0, cos(float(active_entry.yaw))).normalized()

	if state == State.OPENING:
		_state_time += dt
		var dur := 1.05
		var p := clampf(_state_time / dur, 0.0, 1.0)
		if lid != null and is_instance_valid(lid):
			lid.rotation.x = -1.92 * smoothstep(0.32, 0.78, p)
		stage.pilot.position = _lock_origin
		stage.pilot.view_pivot.rotation = Vector3(0.0, _lock_facing, 0.0)
		if stage.pilot.rider_visual and stage.pilot.rider_visual.has_method("pose_chest_open"):
			stage.pilot.rider_visual.pose_chest_open(dt, p, cs)
		if p >= 1.0:
			_complete_real_open(active_entry)
			_end_lock(false)
	elif state == State.MIMIC_REACH:
		_state_time += dt
		var p := clampf(_state_time / 0.26, 0.0, 1.0)
		if lid != null and is_instance_valid(lid):
			lid.rotation.x = -1.35 * smoothstep(0.25, 1.0, p)
		stage.pilot.position = _lock_origin.lerp(active_entry.pos + fwd * 0.54, p * 0.45)
		stage.pilot.view_pivot.rotation = Vector3(0.0, _lock_facing, 0.0)
		if stage.pilot.rider_visual and stage.pilot.rider_visual.has_method("pose_chest_open"):
			stage.pilot.rider_visual.pose_chest_open(dt, p * 0.45, cs)
		if p >= 1.0:
			# SNAP! Reveal mimic teeth and chomp Marisa's upper body
			state = State.MIMIC_TRAPPED
			_state_time = 0.0
			if vis != null:
				var lm: Variant = vis.get("mimic_maw")
				var um: Variant = vis.get("lid_maw")
				if lm != null and is_instance_valid(lm): lm.visible = true
				if um != null and is_instance_valid(um): um.visible = true
			if stage.combat:
				stage.combat._sound("pichuun")
				stage.combat.shake(0.22, 4.0)
				stage.combat._notify()
			if stage.api:
				stage.api.message("💢 哎呀，被假宝箱咬住了！连按按键/狂点画面挣脱！")
	elif state == State.MIMIC_TRAPPED:
		_mimic_clock += dt
		_kick_boost = move_toward(_kick_boost, 0.0, dt * 3.2)
		_mimic_progress = minf(1.0, _mimic_progress + dt * 0.04)
		var chomp := -1.06 + 0.16 * absf(sin(_mimic_clock * 14.0))
		if lid != null and is_instance_valid(lid):
			lid.rotation.x = chomp
		stage.pilot.position = active_entry.pos + fwd * (0.62 * cs + 0.04 * sin(_mimic_clock * 16.0))
		stage.pilot.position.y = maxf(stage._camera_floor(stage.pilot.position), float(active_entry.pos.y))
		stage.pilot.view_pivot.rotation = Vector3(0.0, _lock_facing, 0.0)
		if stage.pilot.rider_visual and stage.pilot.rider_visual.has_method("pose_mimic_struggle"):
			stage.pilot.rider_visual.pose_mimic_struggle(dt, _mimic_clock, _kick_boost)
		if _mimic_progress >= 1.0:
			_complete_mimic_escape(active_entry, fwd)

func _complete_real_open(e: Dictionary) -> void:
	e.opened = true
	stage.pack.mark_chest_opened(str(e.id))
	var tier := int(e.tier)
	var reward := _roll_rewards(e)
	for pair: Array in reward.items:
		stage.pack.store_item_overflow(int(pair[0]), int(pair[1]))
	stage.pack.add_points(int(reward.points))
	stage.combat.add_power(float(reward.power))
	stage.combat.pool.burst(e.pos + Vector3.UP * 0.7, false, true)
	stage.combat.pool.flare(e.pos + Vector3.UP * 0.7, Pool.Flare.BREAK, 2.2 + float(tier) * 1.1, 0.55)
	stage.combat._sound("pickup")
	if stage.get("face") != null:
		stage.face.trigger_celebrate(2.8)
	stage._sync_journal()
	if stage.api:
		var parts: Array[String] = []
		for pair: Array in reward.items:
			parts.append("%s×%d" % [Inventory.ITEMS[int(pair[0])], int(pair[1])])
		if int(reward.power) > 0:
			parts.append("灵力+%d" % int(reward.power))
		stage.api.message("✦ 开启%s：%s" % [_tier_label(e), "、".join(parts)])

func _roll_rewards(e: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(e.id)) ^ 0x51F3A
	var items_out: Array = []
	var tier := int(e.tier)
	var reg := str(e.region)
	var base_mat := Inventory.STAR_DUST if reg == "forest" else (Inventory.FROST_ESSENCE if reg == "lake" else Inventory.TENGU_SPARK)
	match tier:
		Models.Tier.SUEKICHI:
			var alt := Inventory.SCARLET_PEPPER if rng.randf() < 0.55 else Inventory.DEW
			items_out.append([base_mat, rng.randi_range(1, 2)])
			if rng.randf() < 0.65:
				items_out.append([alt, 1])
			return {"items": items_out, "power": 8, "points": 2}
		Models.Tier.CHUKICHI:
			items_out.append([base_mat, 2])
			items_out.append([Inventory.SCARLET_PEPPER if reg != "forest" else Inventory.FROST_ESSENCE, 1])
			items_out.append([Inventory.HOURAI_DEW if rng.randf() < 0.5 else Inventory.TENGU_SPARK, 1])
			return {"items": items_out, "power": 20, "points": 6}
		_:
			items_out.append([Inventory.PHANTASM_CORE, 1])
			items_out.append([Inventory.HOURAI_DEW, 1])
			items_out.append([base_mat, 3])
			var bonus_potion := Inventory.POTION_METEOR if reg == "mountain" else (Inventory.POTION_FROSTBOMB if reg == "lake" else Inventory.POTION_STARBOMB)
			items_out.append([bonus_potion, 1])
			return {"items": items_out, "power": 45, "points": 15}

func _complete_mimic_escape(e: Dictionary, fwd: Vector3) -> void:
	e.opened = true
	e.unsealed = true
	stage.pack.mark_chest_opened(str(e.id))
	stage.pack.mark_chest_unsealed(str(e.id))
	stage.pack.mark_quest_flag("mimic_bitten")
	stage.pack.store_item_overflow(Inventory.SCARLET_PEPPER, 1)
	stage.combat.pool.burst(e.pos + Vector3.UP * 0.8, false, true)
	stage.combat.pool.flare(e.pos + Vector3.UP * 0.8, Pool.Flare.CANCEL, 3.2, 0.5)
	stage.combat._sound("break")
	var out_pos: Vector3 = e.pos + fwd * 1.45
	out_pos.y = maxf(stage._camera_floor(out_pos), float(e.pos.y))
	stage.pilot.snap(out_pos, e.pos + Vector3.UP * 0.45)
	_end_lock(true)
	stage._sync_journal()
	stage.start_dialogue("mimic_prank", [
		{"side": "left", "char": "marisa", "name": "雾雨魔理莎", "expr": "speechless", "text": "这是谁的恶作剧……居然是个假宝箱。"},
	])

func _end_lock(mimic_escaped: bool) -> void:
	var vis: Variant = active_entry.get("visual") if not active_entry.is_empty() else null
	if mimic_escaped and vis != null:
		var lid: Variant = vis.get("lid_pivot")
		if lid != null and is_instance_valid(lid):
			lid.rotation.x = -0.38
	state = State.IDLE
	active_entry = {}
	_mimic_progress = -1.0
	if stage != null and stage.combat != null:
		stage.combat._notify()
	if _was_mounted_before and not mimic_escaped and stage != null:
		stage._set_mount(true, false)
	if stage != null and stage.pilot != null and stage.pilot.rider_visual:
		stage.pilot.rider_visual.pose_ground(0.016, 0.0, 0.0, false, false, 0.0)
	if stage != null:
		stage._update_pilot_camera()

func update_camera(cam: Camera3D) -> void:
	if state == State.IDLE or active_entry.is_empty() or cam == null:
		return
	var target: Vector3 = (active_entry.pos as Vector3).lerp(stage.pilot.position + Vector3.UP * 0.65, 0.5)
	var fwd := Vector3(sin(float(active_entry.yaw)), 0.0, cos(float(active_entry.yaw))).normalized()
	var right := Vector3(fwd.z, 0.0, -fwd.x)
	var cam_pos := target + right * 2.55 + fwd * 2.25 + Vector3.UP * 1.25
	cam.global_position = cam_pos
	cam.look_at(target + Vector3.UP * 0.12, Vector3.UP)

## Debug / automated screenshot helper
func prepare_demo(mode: String) -> Vector3:
	if entries.is_empty():
		return Vector3.ZERO
	var picked: Dictionary = {}
	match mode:
		"daikichi":
			for e in entries:
				if int(e.tier) == Models.Tier.DAIKICHI and not bool(e.mimic):
					picked = e; break
		"chukichi":
			for e in entries:
				if int(e.tier) == Models.Tier.CHUKICHI and not bool(e.mimic) and int(e.puzzle) != Puzzle.NONE:
					picked = e; break
		"mimic":
			for e in entries:
				if bool(e.mimic):
					picked = e; break
		_:
			for e in entries:
				if int(e.tier) == Models.Tier.SUEKICHI and not bool(e.mimic):
					picked = e; break
	if picked.is_empty():
		picked = entries[0]
	_load_entry_visuals(picked)
	return picked.pos

func radar_entries(player_pos: Vector3) -> Array:
	var out: Array = []
	for e in entries:
		if bool(e.opened):
			continue
		var d2 := (Vector2(float(e.pos.x), float(e.pos.z)) - Vector2(player_pos.x, player_pos.z)).length_squared()
		var max_r := 38.0 if (int(e.tier) == Models.Tier.DAIKICHI and not bool(e.unsealed)) else 28.0
		if d2 <= max_r * max_r:
			out.append([roundi(float(e.pos.x)), roundi(float(e.pos.z)), 6])
			if out.size() >= 10:
				break
	return out

func stats() -> Dictionary:
	var opened_total := 0
	var real_total := 0
	var forest_open := 0
	var lake_open := 0
	var mountain_open := 0
	var mimic_open := 0
	for e in entries:
		if bool(e.mimic):
			if bool(e.opened):
				mimic_open += 1
			continue
		real_total += 1
		if bool(e.opened):
			opened_total += 1
			match str(e.region):
				"forest": forest_open += 1
				"lake": lake_open += 1
				"mountain": mountain_open += 1
	return {
		"opened_total": opened_total,
		"total": real_total,
		"forest_opened": forest_open,
		"lake_opened": lake_open,
		"mountain_opened": mountain_open,
		"mimics_opened": mimic_open,
	}
