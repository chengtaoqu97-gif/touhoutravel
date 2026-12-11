extends Node3D
## Sparse wild-yokai ecology. At most 6-8 encounter groups exist at once (forest 3, lake 3,
## shrine outskirts 2). Groups appear 45-90 m away outside the camera frustum, vanish past
## 120 m, follow the day phase, avoid the safe zones and give way to boss fights.
const Field = preload("res://scripts/boss/ice_field.gd")
const Base = preload("res://scripts/wild/wild_enemy_base.gd")
const Fairy = preload("res://scripts/wild/wild_fairy.gd")
const Kedama = preload("res://scripts/wild/wild_kedama.gd")
const Sunflower = preload("res://scripts/wild/wild_sunflower.gd")
const Phantom = preload("res://scripts/wild/wild_phantom.gd")
const Models = preload("res://scripts/wild/wild_models.gd")
const Batch = preload("res://scripts/wild/wild_batch.gd")
const Loot = preload("res://scripts/wild/wild_loot.gd")
const Buffs = preload("res://scripts/wild/wild_buffs.gd")
const Inventory = preload("res://scripts/player/flight_inventory.gd")
const Clock = preload("res://scripts/env/day_cycle.gd")
const Geography = preload("res://scripts/env/landscape.gd")
const Pool = preload("res://scripts/combat/combat_pool.gd")
const S := Base.Species
const Trace = preload("res://scripts/combat/combat_trace.gd")
const SPECIES_KEYS := ["fairy", "kedama", "sunflower", "phantom"]
const REGION_CAP := {"forest": 5, "lake": 5, "shrine": 4, "meadow": 4}
const SPAWN_NEAR := 24.0
const SPAWN_FAR := 68.0
const RECYCLE := 115.0
const DISENGAGE := 52.0
const SHRINE_SAFE := 24.0
const ALCHEMY_SAFE := 19.0
const WARMUP := 1.5
const MAX_LIFE := 3
const LIFE_REGEN := 18.0
const MOTE_CAPACITY := 160
const PHASE_DAWN := 0
const PHASE_DAY := 1
const PHASE_DUSK := 2
const PHASE_NIGHT := 3

var stage: Node
var combat: Node
var field := Field.new()
var loot := Loot.new()
var buffs := Buffs.new()
## Read by ice_field.step_enemy() after each strike.
var active := true
var life := MAX_LIFE
var immune := 0.0
var calm := 0.0
var groups: Array[Dictionary] = []
var pools: Dictionary = {}
var defeated := 0
var spawned_groups := 0
var spawn_wait := WARMUP
var unlock_wait := 0.0
var locked := false
var _regen_clock := 0.0
var _last_player := Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _recent: Array[Vector4] = []
var _bodies: Dictionary = {}
var _notice := 0.0
var _journal_wait := 0.0
var _journal_dirty := false
var _field_drawn := false
var _safe_points: Array[Vector3] = []
var _safe_radii: PackedFloat32Array = []
var _motes: Batch
var _mote_pos := PackedVector3Array()
var _mote_vel := PackedVector3Array()
var _mote_age := PackedFloat32Array()
var _mote_life := PackedFloat32Array()
var _mote_kind := PackedByteArray()
var _mote_seed := PackedFloat32Array()
var _mote_count := 0

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_child(field)
	add_child(loot)
	_rng.randomize()
	var sizes := {S.FAIRY: 32, S.KEDAMA: 28, S.SUNFLOWER: 8, S.PHANTOM: 12}
	var scripts := {S.FAIRY: Fairy, S.KEDAMA: Kedama, S.SUNFLOWER: Sunflower, S.PHANTOM: Phantom}
	var meshes := {S.FAIRY: Models.fairy(), S.KEDAMA: Models.kedama(), S.SUNFLOWER: Models.sunflower_fairy(), S.PHANTOM: Models.phantom()}
	for species: int in sizes:
		var list: Array[Base] = []
		var script: GDScript = scripts[species]
		for i in int(sizes[species]):
			var foe: Base = script.new()
			foe.name = "Wild%s%02d" % [SPECIES_KEYS[species].capitalize(), i]
			add_child(foe)
			foe.retire()
			list.append(foe)
		pools[species] = list
		_bodies[species] = Batch.new(self, "Wild%sBodies" % SPECIES_KEYS[species].capitalize(), meshes[species], int(sizes[species]), 2.5)
	_motes = Batch.new(self, "WildMotes", Models.mote(), MOTE_CAPACITY, 1.0)
	_mote_pos.resize(MOTE_CAPACITY)
	_mote_vel.resize(MOTE_CAPACITY)
	_mote_age.resize(MOTE_CAPACITY)
	_mote_life.resize(MOTE_CAPACITY)
	_mote_kind.resize(MOTE_CAPACITY)
	_mote_seed.resize(MOTE_CAPACITY)

func configure(world: Node, caster: Node) -> void:
	stage = world
	combat = caster
	field.cancel_sink = combat.pool.cancel_points
	_safe_points.clear()
	_safe_radii.clear()
	for place: Dictionary in stage.places:
		var action := str(place.get("action", ""))
		if action in ["offer", "alchemy", "hotpot"]:
			_safe_points.append(place.pos)
			_safe_radii.append(SHRINE_SAFE if action == "offer" else ALCHEMY_SAFE)
	reset()

func reset() -> void:
	for g in groups:
		for foe: Base in g.members:
			foe.retire()
	groups.clear()
	_recent.clear()
	field.clear_enemy()
	field.friendly.count = 0
	field.friendly.publish_bounds()
	loot.clear()
	_mote_count = 0
	life = MAX_LIFE
	immune = 0.0
	calm = 0.0
	spawn_wait = WARMUP
	unlock_wait = 0.0
	locked = false
	_field_drawn = false
	_render()

func core() -> Vector3:
	return combat.encounter.core()

func max_groups() -> int:
	return 10 if stage.low else 14

## Encounter state ------------------------------------------------------------------
func step(dt: float) -> void:
	if stage == null:
		return
	buffs.advance(dt)
	immune = maxf(0.0, immune - dt)
	calm = maxf(0.0, calm - dt)
	_notice = maxf(0.0, _notice - dt)
	field.nearby_fire = false
	var player := core()
	var frozen: bool = stage.overview or stage.cinematic > 0.0
	var lock := boss_lock()
	if lock and not locked:
		locked = true
		for g in groups:
			_leave(g)
		field.clear_enemy()
	elif not lock and locked:
		locked = false
		unlock_wait = 6.0
	unlock_wait = maxf(0.0, unlock_wait - dt)
	if not frozen:
		_think(dt, player, lock)
		if not lock and unlock_wait <= 0.0:
			_spawn_tick(dt, player)
		if field.enemy.count > 0 or _field_drawn:
			field.step_enemy(dt, _last_player, player, self)
			_field_drawn = field.enemy.count > 0
		_regen(dt)
		loot.advance(dt, player, stage.pilot.velocity, Callable(combat.terrain, "surface"), _collect)
		_step_motes(dt)
	_last_player = player
	_render()
	if _journal_dirty:
		_journal_wait -= dt
		if _journal_wait <= 0.0:
			_journal_dirty = false
			_journal_wait = 2.5
			stage._sync_journal()

func boss_lock() -> bool:
	return combat.rumia.active or combat.encounter.active or combat.rumia.level > .01 or combat.encounter.barrier.level > .01

func clock_time() -> float:
	return combat.rumia.clock_time()

func phase_allows(species: int, phase: int) -> bool:
	match species:
		S.FAIRY: return phase == PHASE_DAWN or phase == PHASE_DAY
		S.SUNFLOWER: return phase == PHASE_DAY
		S.PHANTOM: return phase == PHASE_DUSK or phase == PHASE_NIGHT
	return true

func in_safe_zone(p: Vector3, margin := 0.0) -> bool:
	for i in _safe_points.size():
		var s := _safe_points[i]
		if Vector2(p.x - s.x, p.z - s.z).length() < _safe_radii[i] + margin:
			return true
	return false

func engaged_any() -> bool:
	for g in groups:
		if g.engaged:
			return true
	return false

func _leave(g: Dictionary) -> void:
	g.leaving = true
	g.engaged = false
	for foe: Base in g.members:
		foe.leaving = true
		foe.engaged = false

func _think(dt: float, player: Vector3, lock: bool) -> void:
	var phase := Clock.phase_at(clock_time())
	var safe := in_safe_zone(player)
	for gi in range(groups.size() - 1, -1, -1):
		var g: Dictionary = groups[gi]
		var members: Array = g.members
		if lock or (not g.engaged and not phase_allows(int(g.species), phase)):
			if not g.leaving:
				_leave(g)
		var nearest := INF
		for foe: Base in members:
			if foe.live():
				nearest = minf(nearest, foe.position.distance_to(player))
		if not g.leaving and not safe and calm <= 0.0 and not g.engaged:
			for foe: Base in members:
				if foe.live() and foe.position.distance_to(player) <= foe.aggro_radius:
					g.engaged = true
					break
		# Flying 45 m clear of the nearest member, or into a safe zone, ends the encounter.
		if g.engaged and (nearest > DISENGAGE or safe or calm > 0.0):
			g.engaged = false
		for foe: Base in members:
			foe.engaged = g.engaged
			foe.advance(dt, player, field, calm > 0.0)
			var bloom := foe as Sunflower
			if bloom and bloom.motes_due:
				bloom.motes_due = false
				var ahead := Vector3(-sin(bloom.yaw), 0, -cos(bloom.yaw))
				_burst_motes(bloom.position + ahead * .4 + Vector3.UP * .1, 0, 14, 2.2)
		for i in range(members.size() - 1, -1, -1):
			var foe: Base = members[i]
			if foe.gone():
				foe.retire()
				members.remove_at(i)
		var anchor: Vector3 = g.anchor
		var far := anchor.distance_to(player) > RECYCLE and (nearest > RECYCLE * .85)
		if members.is_empty() or (far and not g.engaged):
			_remember(anchor)
			for foe: Base in members:
				foe.retire()
			groups.remove_at(gi)

func _remember(at: Vector3) -> void:
	_recent.append(Vector4(at.x, at.y, at.z, 14.0))
	if _recent.size() > 16:
		_recent.remove_at(0)

func _regen(dt: float) -> void:
	if life >= MAX_LIFE or engaged_any():
		_regen_clock = 0.0
		return
	_regen_clock += dt
	if _regen_clock >= LIFE_REGEN:
		_regen_clock = 0.0
		life += 1

func heal(hearts: int) -> void:
	life = mini(MAX_LIFE, life + hearts)

## Spawning ---------------------------------------------------------------------------
func _spawn_tick(dt: float, player: Vector3) -> void:
	for i in range(_recent.size() - 1, -1, -1):
		var memory := _recent[i]
		memory.w -= dt
		if memory.w <= 0.0:
			_recent.remove_at(i)
		else:
			_recent[i] = memory
	spawn_wait -= dt
	if spawn_wait > 0.0:
		return
	spawn_wait = 0.55
	if groups.size() >= max_groups():
		return
	var phase := Clock.phase_at(clock_time())
	var spawned_this_tick := 0
	var burst_limit := 2 if groups.size() < 4 else 1
	for attempt in 14:
		var angle := _rng.randf() * TAU
		var xz := Vector2(player.x, player.z) + Vector2(cos(angle), sin(angle)) * _rng.randf_range(SPAWN_NEAR + 2.0, SPAWN_FAR - 4.0)
		var habitat := habitat_at(xz)
		if habitat.is_empty():
			continue
		var region := str(habitat.region)
		if region_count(region) >= int(REGION_CAP.get(region, 4)):
			continue
		var tags: Array = habitat.tags
		var species := _choose(tags, phase)
		if species < 0:
			continue
		var anchor := anchor_at(xz, species, tags)
		var distance := anchor.distance_to(player)
		if distance < SPAWN_NEAR or distance > SPAWN_FAR:
			continue
		if (distance < 36.0 and stage.cam.is_position_in_frustum(anchor)) or not site_clear(anchor):
			continue
		if not spawn_group(species, anchor, region).is_empty():
			spawned_this_tick += 1
			if spawned_this_tick >= burst_limit or groups.size() >= max_groups():
				break
	if spawned_this_tick > 0:
		spawn_wait = 0.65 if groups.size() < 4 else 1.55

func region_count(region: String) -> int:
	var n := 0
	for g in groups:
		if g.region == region and not g.leaving:
			n += 1
	return n

## Habitat tags: forest trail/woods/edge/deep/glade, lake shore/slope/water/trail,
## shrine outskirts/backhill. Empty when nothing lives here.
func habitat_at(xz: Vector2) -> Dictionary:
	var geo = stage.geo
	var tags: Array[String] = []
	var region := ""
	var to_shrine := xz.distance_to(Geography.SHRINE)
	var road: bool = geo.path_distance(xz) < 7.0
	if to_shrine < 175.0:
		if to_shrine > 34.0:
			region = "shrine"
			tags.append("outskirts")
			if xz.y < Geography.SHRINE.y - 20.0:
				tags.append("backhill")
			if road:
				tags.append("trail")
	elif geo.forest_weight(xz) > .16:
		region = "forest"
		var w: float = geo.forest_weight(xz)
		if road: tags.append("trail")
		elif w > .42: tags.append("woods")
		if w < .64: tags.append("edge")
		if w > .72: tags.append("deep")
		if w > .38 and _open_ground(xz): tags.append("glade")
	else:
		var coast: float = geo.coast(xz)
		var h: float = geo.atlas_height(xz)
		if coast < 280.0 and xz.x > -1200.0 and xz.y > -2300.0 and xz.y < 1400.0:
			region = "lake"
			if h < -1.2 and coast < -20.0:
				tags.append("water")
				if coast > -150.0:
					tags.append("edge")
			elif h >= -1.2 and h < 32.0 and coast < 180.0:
				tags.append("shore")
				if h > 1.2: tags.append("slope")
		if road:
			region = "lake"
			tags.append("trail")
	if tags.is_empty():
		region = "meadow"
		tags.append("edge")
		tags.append("woods")
		tags.append("slope")
	return {"region": region, "tags": tags}

func _choose(tags: Array, phase: int) -> int:
	var options: Array[int] = []
	var weights: Array[float] = []
	var homes := {S.FAIRY: ["shore", "outskirts", "edge"], S.KEDAMA: ["trail", "woods"],
		S.SUNFLOWER: ["glade", "slope"], S.PHANTOM: ["water", "deep", "backhill"]}
	var rarity := {S.FAIRY: 1.0, S.KEDAMA: 1.0, S.SUNFLOWER: .22, S.PHANTOM: .9}
	for species: int in homes:
		if not phase_allows(species, phase):
			continue
		for tag: String in homes[species]:
			if tag in tags:
				options.append(species)
				weights.append(rarity[species])
				break
	if options.is_empty():
		return -1
	var total := 0.0
	for w in weights:
		total += w
	var pick := _rng.randf() * total
	for i in options.size():
		pick -= weights[i]
		if pick <= 0.0:
			return options[i]
	return options[-1]

func anchor_at(xz: Vector2, species: int, tags: Array) -> Vector3:
	var ground: float = stage._camera_floor(Vector3(xz.x, 0.0, xz.y))
	var lift := {S.FAIRY: 2.4, S.KEDAMA: 1.7, S.SUNFLOWER: 3.0, S.PHANTOM: 2.6}
	var height: float = lift[species]
	if "water" in tags:
		height = 2.2
	return Vector3(xz.x, ground + height, xz.y)

func site_clear(anchor: Vector3) -> bool:
	if in_safe_zone(anchor, 8.0) or stage._solid_scenery(anchor):
		return false
	if anchor.distance_to(combat.encounter.home) < 45.0:
		return false
	var routine = combat.rumia.routine
	if anchor.distance_to(routine.shore) < 28.0 or anchor.distance_to(routine.forest) < 42.0:
		return false
	for r in _recent:
		if Vector3(r.x, r.y, r.z).distance_to(anchor) < 26.0:
			return false
	for g in groups:
		if (g.anchor as Vector3).distance_to(anchor) < 18.0:
			return false
	for axis: Vector3 in [Vector3(3.2, 0, 0), Vector3(0, 0, 3.2), Vector3(0, 1.4, 0)]:
		if not combat.terrain.solid_hit(anchor - axis, anchor + axis).is_empty():
			return false
	return true

func _open_ground(xz: Vector2) -> bool:
	var y: float = stage.geo.height(xz) + 3.0
	for axis: Vector3 in [Vector3(8, 0, 0), Vector3(0, 0, 8)]:
		var c := Vector3(xz.x, y, xz.y)
		if not combat.terrain.solid_hit(c - axis, c + axis).is_empty():
			return false
	return true

func _acquire(species: int) -> Base:
	for foe: Base in pools[species]:
		if not foe.in_use:
			return foe
	return null

func spawn_group(species: int, anchor: Vector3, region: String) -> Dictionary:
	var g := {"species": species, "anchor": anchor, "region": region, "members": [], "engaged": false, "leaving": false}
	var plan: Array = []
	match species:
		S.FAIRY:
			var n := _rng.randi_range(2, 4)
			for i in n:
				var a := TAU * i / n + _rng.randf_range(-.3, .3)
				plan.append([S.FAIRY, Vector3(cos(a), 0, sin(a)) * 2.4, _rng.randi_range(0, 2)])
		S.KEDAMA:
			var n := _rng.randi_range(3, 5)
			var heading := _rng.randf() * TAU
			var side := Vector3(cos(heading), 0, sin(heading))
			for i in n:
				var jitter := Vector3(_rng.randf_range(-.4, .4), _rng.randf_range(-.3, .3), _rng.randf_range(-.4, .4))
				plan.append([S.KEDAMA, side * (i - (n - 1) * .5) * 1.7 + jitter, _rng.randi_range(0, 2)])
		S.SUNFLOWER:
			plan.append([S.SUNFLOWER, Vector3.ZERO, 3])
			if _rng.randf() < .5:
				for i in _rng.randi_range(1, 2):
					var s := -1.0 if i == 0 else 1.0
					plan.append([S.FAIRY, Vector3(s * 3.2, -.4, 1.2), _rng.randi_range(0, 2)])
		S.PHANTOM:
			plan.append([S.PHANTOM, Vector3.ZERO, 0])
			if _rng.randf() < .25:
				var a := _rng.randf() * TAU
				plan.append([S.PHANTOM, Vector3(cos(a), .3, sin(a)) * 12.0, 0])
	for entry: Array in plan:
		var foe := _acquire(int(entry[0]))
		if foe == null:
			continue
		foe.spawn(anchor, entry[1], int(entry[2]), _rng.randf())
		g.members.append(foe)
	if g.members.is_empty():
		return {}
	groups.append(g)
	spawned_groups += 1
	return g

## Combat interface ----------------------------------------------------------------------
func live_targets() -> Array[Node3D]:
	var live: Array[Node3D] = []
	for g in groups:
		for foe: Base in g.members:
			if foe.live():
				live.append(foe)
	return live

## Nearest wild hit along a segment, as {"t": fraction, "foe": node}, or {} when none is closer than `best`.
func trace(a: Vector3, delta: Vector3, best: float) -> Dictionary:
	var found := {}
	for g in groups:
		for foe: Base in g.members:
			if not foe.live():
				continue
			var t := Trace.ellipsoid_fraction(a, delta, foe.position, Vector3.ONE / (foe.hit_radius + .14))
			if t < best:
				best = t
				found = {"t": t, "foe": foe}
	return found

func provoke(foe: Base) -> void:
	for g in groups:
		if foe in g.members and not g.leaving:
			g.engaged = true
			for member: Base in g.members:
				member.engaged = true
			return

## Applies damage; returns true when the hit defeats it.
func damage(foe: Base, amount: int) -> bool:
	if not foe.live():
		return false
	provoke(foe)
	if foe.hit(amount):
		_defeat(foe)
		return true
	return false

func _defeat(foe: Base) -> void:
	var at := foe.position
	var drops := foe.power_drops()
	for i in drops.x:
		loot.spawn(at, Loot.Kind.SMALL_P)
	for i in drops.y:
		loot.spawn(at, Loot.Kind.BIG_P)
	for i in drops.z:
		loot.spawn(at, Loot.Kind.POINT)
	for kind in foe.special_drops():
		loot.spawn(at, kind)
	defeated += 1
	stage.pack.record_defeat(SPECIES_KEYS[foe.species])
	_journal_dirty = true
	var mote_kind: int = [1, 3, 0, 2][foe.species]
	_burst_motes(at, mote_kind, 16 if foe.species == S.SUNFLOWER else 9, 2.8)
	combat._sound("retreat")
	combat.pool.burst(at, false, true)
	combat.pool.flare(at, Pool.Flare.BREAK, 1.6 * foe.body_scale, .4)
	combat.shake(.09 if foe.species == S.SUNFLOWER else .045, 9.0)

## ice_field callbacks
func strike() -> void:
	if immune > 0.0:
		return
	var at := core()
	if buffs.absorb():
		immune = 1.0
		field.request_cancel(at, 10.0)
		combat.pool.flare(at, Pool.Flare.CANCEL, 5.0, .5)
		_burst_motes(at, 1, 12, 3.0)
		combat._sound("shatter")
		announce("星光护盾挡下了一发弹幕")
		return
	life -= 1
	immune = 1.6
	_regen_clock = 0.0
	combat.pool.burst(at, true, true)
	combat.player_hit(field)
	if life <= 0:
		# Gentle failure: lose a power level, the yokai lose interest, and Marisa recovers.
		life = MAX_LIFE
		combat.power = maxf(0.0, combat.power - 1.0)
		calm = 8.0
		for g in groups:
			g.engaged = false
		field.clear_enemy()
		announce("被弹过多 · 失去 1.00 P，妖怪们一哄而散")
	else:
		announce("被弹 · 生命 %d/%d" % [life, MAX_LIFE])

func graze() -> void:
	combat.power = minf(4.0, combat.power + combat.graze_gain())
	combat.pool.burst(core(), true)
	combat._sound("graze")

func absorb_boss_hit(boss_field: Node) -> bool:
	if not buffs.absorb():
		return false
	var at := core()
	boss_field.request_cancel(at, 10.0)
	combat.pool.flare(at, Pool.Flare.CANCEL, 5.0, .5)
	_burst_motes(at, 1, 12, 3.0)
	combat._sound("shatter")
	announce("星光护盾挡下了一发弹幕")
	return true

func announce(text: String) -> void:
	if stage and stage.api:
		stage.api.message(text)

func status() -> String:
	var parts := PackedStringArray()
	if life < MAX_LIFE or engaged_any():
		parts.append("生命 %d/%d" % [life, MAX_LIFE])
	var blessing := buffs.summary()
	if not blessing.is_empty():
		parts.append(blessing)
	return " · ".join(parts)

## Drops -----------------------------------------------------------------------------
func _collect(kind: int) -> bool:
	match kind:
		Loot.Kind.SMALL_P:
			combat.power = minf(4.0, combat.power + .15)
		Loot.Kind.BIG_P:
			combat.power = minf(4.0, combat.power + .60)
		Loot.Kind.POINT:
			stage.pack.add_points(1)
			_journal_dirty = true
		_:
			var item: int = Loot.ITEM_OF[kind]
			if not stage.pack.store_item(item):
				if _notice <= 0.0:
					_notice = 4.0
					announce("背包已满 · 腾出位置即可拾取" + Inventory.ITEMS[item])
				return false
			announce("获得 · " + Inventory.ITEMS[item])
			_journal_dirty = false
			stage._sync_journal()
	combat._sound("pickup")
	return true

## Motes and drawing ---------------------------------------------------------------------
func _burst_motes(at: Vector3, kind: int, amount: int, speed: float) -> void:
	for i in amount:
		if _mote_count >= MOTE_CAPACITY:
			return
		var k := _mote_count
		_mote_count += 1
		var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-.2, 1), _rng.randf_range(-1, 1)).normalized()
		_mote_pos[k] = at
		_mote_vel[k] = dir * speed * _rng.randf_range(.4, 1.0)
		_mote_age[k] = 0.0
		_mote_life[k] = _rng.randf_range(.5, .95)
		_mote_kind[k] = kind
		_mote_seed[k] = _rng.randf()

func _step_motes(dt: float) -> void:
	for i in range(_mote_count - 1, -1, -1):
		_mote_age[i] += dt
		if _mote_age[i] >= _mote_life[i]:
			_mote_count -= 1
			_mote_pos[i] = _mote_pos[_mote_count]
			_mote_vel[i] = _mote_vel[_mote_count]
			_mote_age[i] = _mote_age[_mote_count]
			_mote_life[i] = _mote_life[_mote_count]
			_mote_kind[i] = _mote_kind[_mote_count]
			_mote_seed[i] = _mote_seed[_mote_count]
			continue
		_mote_vel[i] = _mote_vel[i] * exp(-2.2 * dt) + Vector3.UP * (.6 if _mote_kind[i] != 0 else -.4) * dt
		_mote_pos[i] += _mote_vel[i] * dt

func _render() -> void:
	for species: int in pools:
		var batch: Batch = _bodies[species]
		batch.begin()
		for foe: Base in pools[species]:
			if foe.in_use:
				batch.push(foe.render_transform(), foe.render_custom())
		batch.finish()
	_motes.begin()
	for i in _mote_count:
		var t := _mote_age[i] / _mote_life[i]
		var size := (.07 if _mote_kind[i] == 0 else .05) * (1.0 - .4 * t)
		_motes.push(Transform3D(Basis.from_scale(Vector3.ONE * size), _mote_pos[i]), Color(_mote_kind[i], _mote_seed[i], t, 0))
	_motes.finish()
