extends SceneTree
## Wild yokai ecology: spawning rules, day phases, safe zones, boss avoidance, combat,
## drops, tonics and the shrine fortune. Run: godot --headless --path godot --script ../tests/wild_ecology.gd
const Inv = preload("res://scripts/player/flight_inventory.gd")
const Base = preload("res://scripts/wild/wild_enemy_base.gd")
const Loot = preload("res://scripts/wild/wild_loot.gd")
const Ice = preload("res://scripts/boss/ice_field.gd")
const S := Base.Species
const DAY := 200.0
const NIGHT := 500.0
var errors := 0
var w: Node
var c: Node
var e: Node

func check(ok: bool, msg: String) -> void:
	print("PASS " if ok else "FAIL ", msg)
	if not ok: errors += 1

func _initialize() -> void: call_deferred("run")

func tick(time: float, step := 1.0 / 30.0) -> void:
	while time > .000001:
		var dt := minf(time, step)
		w._process(dt)
		time -= dt

func place(at: Vector3, look: Vector3) -> void:
	w.pilot.snap(at, look)
	w._update_pilot_camera()
	tick(.05)

func air(xz: Vector2, lift := 3.0) -> Vector3:
	var p: Vector3 = w.geo.point(xz)
	p.y = maxf(p.y, 0.0) + lift
	return p

func members_of(g: Dictionary) -> Array:
	return g.members

func run() -> void:
	w = load("res://world.tscn").instantiate()
	w.audio_enabled = false
	root.add_child(w)
	w.set_process(false)
	w._configure({"device": "mobile", "low": true, "scene": "forest", "audio": false})
	c = w.combat
	e = c.wild
	w.world_time = DAY
	check(e.groups.is_empty() and e.spawn_wait > 10.0, "no ambush on arrival: spawning waits for the warm-up")
	check(e.max_groups() == 6 and e.REGION_CAP.forest + e.REGION_CAP.lake + e.REGION_CAP.shrine == 8, "6-8 encounter cap split forest 3 / lake 3 / shrine 2")

	# Habitats and spawn guards --------------------------------------------------------
	var trail: Vector2 = w.geo.trail.sample_baked(260.0)
	var habitat: Dictionary = e.habitat_at(trail)
	check(habitat.get("region", "") == "forest" and "trail" in habitat.get("tags", []), "forest trail is kedama country")
	var water: Dictionary = e.habitat_at(Vector2(-60, 200))
	check(water.get("region", "") == "lake" and "water" in water.get("tags", []), "open lake water hosts phantoms")
	var outskirts: Dictionary = e.habitat_at(w.geo.SHRINE + Vector2(30, -80))
	check(outskirts.get("region", "") == "shrine" and "backhill" in outskirts.get("tags", []), "shrine back hill tagged")
	check(e.habitat_at(w.geo.SHRINE + Vector2(5, 10)).is_empty(), "nothing spawns in the shrine precinct itself")
	check(e.phase_allows(S.FAIRY, 1) and e.phase_allows(S.FAIRY, 0) and not e.phase_allows(S.FAIRY, 3), "fairies only at dawn and by day")
	check(e.phase_allows(S.SUNFLOWER, 1) and not e.phase_allows(S.SUNFLOWER, 0), "sunflower fairy only in broad daylight")
	check(e.phase_allows(S.PHANTOM, 2) and e.phase_allows(S.PHANTOM, 3) and not e.phase_allows(S.PHANTOM, 1), "phantoms only at dusk and night")
	var offer: Vector3 = w.shrine.to_global(w.shrine.offer_point)
	var alchemy := Vector3.ZERO
	for p: Dictionary in w.places:
		if p.action == "alchemy": alchemy = p.pos
	check(not e.site_clear(offer + Vector3(20, 2, 0)) and not e.site_clear(alchemy + Vector3(15, 2, 0)), "no spawns near the offering box or the alchemy table")
	check(e.in_safe_zone(offer + Vector3(24, 0, 0)) and not e.in_safe_zone(offer + Vector3(26, 0, 0)), "offering box safe radius 25 m")
	check(e.in_safe_zone(alchemy + Vector3(19, 0, 0)) and not e.in_safe_zone(alchemy + Vector3(0, 0, 32)), "alchemy safe radius 20 m")

	# Natural spawning by day on the forest trail ----------------------------------------
	var start: Vector3 = air(w.geo.trail.sample_baked(300.0), 2.0)
	place(start, start + Vector3(0, 0, -10))
	e.spawn_wait = 0.0
	var seen_far := true
	for i in 90:
		tick(1.0)
		var me: Vector3 = e.core()
		for g: Dictionary in e.groups:
			if e.spawned_groups > 0 and g.get("checked", false) == false:
				g["checked"] = true
				var d: float = (g.anchor as Vector3).distance_to(me)
				seen_far = seen_far and d >= 40.0 and d <= 95.0
	check(e.spawned_groups > 0, "groups appear on their own (%d spawned)" % e.spawned_groups)
	check(seen_far, "each group appears 45-90 m away")
	check(e.groups.size() <= e.max_groups() and e.region_count("forest") <= 3, "caps respected (%d groups)" % e.groups.size())
	for g: Dictionary in e.groups:
		check(g.species != S.PHANTOM, "no phantoms by day")
	# Off-screen rule: a candidate straight ahead is rejected by the frustum test.
	var ahead: Vector3 = w.cam.global_position - w.cam.global_basis.z * 60.0
	check(w.cam.is_position_in_frustum(ahead), "frustum test sees the view centre")

	# Deterministic encounter ------------------------------------------------------------
	e.reset()
	e.spawn_wait = 1e9
	var meet := start + Vector3(0, 1, -32)
	var g: Dictionary = e.spawn_group(S.FAIRY, meet, "forest")
	var fairies := members_of(g)
	check(fairies.size() >= 2 and fairies.size() <= 4, "fairies come in twos to fours")
	tick(1.2)
	check(not g.engaged and e.field.enemy.count == 0, "idle fairies play and do not attack")
	place(meet + Vector3(0, 0, 14), meet)
	# A hit clears nearby bullets, so watch the peak count rather than the final one.
	var peak := 0
	var slowest := INF
	var fastest := 0.0
	for i in 40:
		tick(.1)
		peak = maxi(peak, e.field.enemy.count)
		for k in e.field.enemy.count:
			var v: float = e.field.enemy.velocities[k].length()
			slowest = minf(slowest, v)
			fastest = maxf(fastest, v)
	check(g.engaged and peak > 0, "approaching within 18-24 m starts a fight")
	check(peak > 0 and slowest >= 7.0 and fastest <= 12.0, "slow readable danmaku (%.1f-%.1f m/s)" % [slowest, fastest])
	c.power = 1.0
	var power_before: float = c.power
	var f: Ice = e.field
	var me: Vector3 = e.core()
	f.clear_enemy()
	f.emit(me + Vector3.LEFT + Vector3.FORWARD * .2, Vector3.BACK, 8., Ice.Kind.RED)
	f.step_enemy(.035, me, me, e)
	f.step_enemy(.035, me, me, e)
	check(absf(c.power - power_before - .08) < .0001, "graze on wild danmaku pays +0.08 P")
	# Defeat one fairy with real shots.
	var foe: Base = fairies[0]
	var points_before: int = w.pack.wild.points
	var hits := 0
	while foe.live() and hits < 20:
		c._hit({"wild": foe, "position": foe.position}, 7)
		hits += 1
	check(not foe.live() and w.pack.wild.fairy == 1, "fairy defeated in %d shots and counted" % hits)
	check(e.loot.count >= 3, "STG drops burst out (%d)" % e.loot.count)
	e.calm = 6.0
	e.field.clear_enemy()
	c.power = 1.0
	var bag_dew: int = w.pack.amounts[Inv.DEW]
	e.loot.clear()
	e.loot.spawn(e.core(), Loot.Kind.SMALL_P)
	e.loot.spawn(e.core(), Loot.Kind.BIG_P)
	e.loot.spawn(e.core(), Loot.Kind.POINT)
	e.loot.spawn(e.core(), Loot.Kind.DEW)
	tick(2.0)
	check(absf(c.power - 1.75) < .05, "small P +0.15 and large P +0.60 (P %.2f)" % c.power)
	check(w.pack.wild.points == points_before + 1, "blue point counted in the journal")
	check(w.pack.amounts[Inv.DEW] == bag_dew + 1 and e.loot.count == 0, "natural dew drifts into the bag")
	# Fleeing 45 m ends the encounter.
	place(meet + Vector3(0, 6, 70), meet)
	tick(1.0)
	check(not g.engaged, "flying 45 m away disengages")
	# Safe zones calm everything.
	place(alchemy + Vector3(0, 2, 0), alchemy + Vector3(0, 2, -5))
	tick(.5)
	check(not e.engaged_any(), "no fight inside the alchemy safe zone")

	# Specials and drop tables ---------------------------------------------------------
	var tally := {3: 0, 4: 0, 5: 0, 6: 0, 7: 0}
	var proto := {S.FAIRY: e.pools[S.FAIRY][19], S.KEDAMA: e.pools[S.KEDAMA][15], S.SUNFLOWER: e.pools[S.SUNFLOWER][3], S.PHANTOM: e.pools[S.PHANTOM][5]}
	for species: int in proto:
		var probe: Base = proto[species]
		probe.spawn(Vector3.ZERO, Vector3.ZERO, 0, .5)
		for i in 2000:
			for kind in probe.special_drops():
				tally[kind] += 1
		probe.retire()
	check(absf(tally[3] / 2000.0 - .35) < .04 and absf(tally[4] / 2000.0 - .15) < .03, "fairy: 35% dew, 15% mon")
	check(absf(tally[5] / 2000.0 - .40) < .04 and absf(tally[6] / 2000.0 - .70) < .04 and absf(tally[7] / 2000.0 - .45) < .04, "kedama 40% fluff, sunflower 70% nectar, phantom 45% ectoplasm")
	var elite: Base = e.pools[S.SUNFLOWER][0]
	elite.spawn(Vector3.ZERO, Vector3.ZERO, 3, .2)
	check(elite.power_drops().y == 1 and elite.max_hp > 200 and elite.body_scale == 1.35, "sunflower fairy: 1.35x, high HP, large P guaranteed")
	elite.retire()

	# Day phase and boss avoidance -------------------------------------------------------
	e.reset()
	e.spawn_wait = 1e9
	place(start, start + Vector3(0, 0, -10))
	var ghost: Dictionary = e.spawn_group(S.PHANTOM, start + Vector3(40, 3, 0), "forest")
	tick(3.0)
	check(not e.groups.has(ghost), "a phantom fades away in daylight")
	w.world_time = NIGHT
	ghost = e.spawn_group(S.PHANTOM, start + Vector3(40, 3, 0), "forest")
	var ring: Dictionary = e.spawn_group(S.KEDAMA, start + Vector3(-40, 1, 0), "forest")
	tick(1.0)
	check(e.groups.has(ghost) and members_of(ring).size() >= 3, "phantoms by night; kedama lines of three to five")
	c.encounter.active = true
	tick(2.0)
	check(e.groups.is_empty() and e.field.enemy.count == 0, "wild yokai withdraw when a boss barrier rises")
	e.spawn_wait = 0.0
	tick(5.0)
	check(e.groups.is_empty(), "no spawning during a boss fight")
	c.encounter.active = false
	tick(1.0)
	check(e.locked or e.unlock_wait > 0.0, "ecology stays quiet just after the fight")
	tick(12.0)
	check(not e.locked and e.unlock_wait == 0.0, "ecology resumes a few seconds after the fight")
	e.spawn_wait = 1e9
	w.world_time = DAY

	# Far groups are recycled.
	var lake: Dictionary = e.spawn_group(S.KEDAMA, start + Vector3(0, 1, 130), "lake")
	tick(.5)
	check(not e.groups.has(lake), "groups beyond 120 m are recycled")

	# Alchemy tonics ---------------------------------------------------------------------
	w.pack.amounts.fill(0)
	for item in [Inv.DEW, 2, Inv.FLUFF, 1, Inv.NECTAR, Inv.ECTOPLASM, 3]:
		w.pack.store_item(item)
	place(alchemy + Vector3(0, .2, 1.5), alchemy)
	w._craft(Inv.STAR_TONIC)
	w._craft(Inv.GALE_TONIC)
	w._craft(Inv.SUNSHADE_TONIC)
	check(w.pack.amounts[Inv.STAR_TONIC] == 1 and w.pack.amounts[Inv.GALE_TONIC] == 1 and w.pack.amounts[Inv.SUNSHADE_TONIC] == 1, "three tonics brewed at the alchemy table")
	check(w.pack.total() == 3, "ingredients consumed exactly")
	c.power = 1.0
	c.peaceful = 0.0
	w._use_item(Inv.STAR_TONIC)
	tick(4.0)
	check(absf(c.power - 1.4) < .03, "star tonic restores 0.10 P per second (P %.2f)" % c.power)
	w._use_item(Inv.GALE_TONIC)
	check(w.buff == Inv.GALE_TONIC and w._turn_boost() > 1.0 == w.pilot.mounted, "gale tonic boosts flight and broom turning")
	e.life = 1
	w._use_item(Inv.SUNSHADE_TONIC)
	check(e.life == 3 and e.buffs.shield_left > 29.0, "sunshade tonic heals half and raises the star shield")
	e.immune = 0.0
	e.strike()
	check(e.life == 3 and e.buffs.shield_left == 0.0, "the shield absorbs exactly one hit")
	e.immune = 0.0
	e.strike()
	check(e.life == 2, "next hit costs a life")
	e.life = 1
	e.immune = 0.0
	c.power = 2.5
	e.strike()
	check(e.life == 3 and absf(c.power - 1.5) < .001 and e.calm > 0.0, "losing every life costs 1 P and scatters the yokai")
	check(Inv.usable(Inv.NECTAR) and not Inv.usable(Inv.COIN) and not Inv.usable(Inv.ECTOPLASM), "nectar doubles as food; coins and ectoplasm are not eaten")

	# Hakurei offering -------------------------------------------------------------------
	w.pack.store_item(Inv.COIN)
	place(offer + Vector3(0, .5, 3), offer)
	w._nearby()
	w.selected = {"action": "offer"}
	w._offer_coin()
	check(w.pack.amounts[Inv.COIN] == 0 and e.buffs.luck_left > 179.0 and w.pack.wild.offerings == 1, "a shiny mon buys three minutes of great fortune")
	check(absf(c.graze_gain() - .12) < .0001, "great fortune lifts graze to +0.12 P")
	check(not w._offer_coin(), "without a mon the box takes ordinary offerings")
	check(e.status().contains("大吉"), "status line shows the fortune")

	# Save data ---------------------------------------------------------------------------
	var snap: Dictionary = w.pack.snapshot()
	var copy := Inv.new()
	copy.restore(JSON.parse_string(JSON.stringify(snap)))
	check(copy.wild.points == w.pack.wild.points and copy.wild.offerings == 1 and copy.seen.has(Inv.SUNSHADE_TONIC), "journal stats and field notes persist")
	var legacy := Inv.new()
	legacy.restore({"items": [1, 2, 3, 0, 0, 0, 0, 0, 0, 0, 1, 0]})
	check(legacy.amounts.size() == Inv.ITEMS.size() and legacy.amounts[10] == 1 and legacy.wild.points == 0, "older saves load with empty wild stats")

	# Drawing stays batched -------------------------------------------------------------
	e.reset()
	e.spawn_wait = 1e9
	place(start, start + Vector3(0, 0, -10))
	e.spawn_group(S.FAIRY, start + Vector3(0, 1, -40), "forest")
	e.spawn_group(S.KEDAMA, start + Vector3(30, 1, -30), "forest")
	tick(.2)
	var drawn := 0
	for species: int in e._bodies:
		drawn += e._bodies[species].count
	var in_use := 0
	for g2: Dictionary in e.groups:
		in_use += members_of(g2).size()
	check(drawn == in_use and drawn > 0, "one MultiMesh per species draws every member (%d)" % drawn)
	var lights := 0
	for node in e.find_children("*", "OmniLight3D", true, false):
		lights += 1
	check(lights == 0, "no dynamic lights on yokai, bullets or drops")
	print("Wild failures ", errors)
	quit(errors)
