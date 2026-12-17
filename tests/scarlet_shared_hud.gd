extends SceneTree
## Record the same three callbacks used by the JS shell and Android. No display,
## JS runtime, external files or save slots needed; the world and fight are real.
const World := preload("res://world.tscn")
var failures := 0
var checks := 0

class Shell:
	extends RefCounted
	var mode := "outside"
	var meta: Dictionary
	var stats: Array
	var boss: Array
	var updates := 0
	var sequence := ""
	func indoorHud(id: String, data: String) -> void:
		mode = id
		meta = JSON.parse_string(data)
		updates += 1
		sequence = "mode"
	func combatState(power, remaining, laser, spark, cast, on, hp, maximum, auto, target, frozen, wind, wind_cd, mimic, rainbow, rainbow_cd):
		stats = [power, remaining, laser, spark, cast, on, hp, maximum, auto, target, frozen, wind, wind_cd, mimic, rainbow, rainbow_cd]
		sequence += " combat"
	func bossState(live, hp, maximum, phase, life, grazes, label, ice, ice_cd, title, moon, moon_cd):
		boss = [live, hp, maximum, phase, life, grazes, label, ice, ice_cd, title, moon, moon_cd]
		sequence += " boss"
	func combatEvent(_event, _amount): pass
	func interior_mode(_active): pass
	func scarletRoom(_room): pass
	func progress(_snapshot): pass
	func hint(_s): pass
	func photoMode(_v): pass
	func graphicsTier(_n): pass

func _initialize() -> void:
	_run.call_deferred()

func check(v: bool, label: String) -> void:
	checks += 1
	if not v:
		failures += 1
		push_error(label)
	else: print("PASS ", label)

func steps(n: int) -> void:
	for i in n: await physics_frame

func _run() -> void:
	var world := World.instantiate()
	world.audio_enabled = false
	root.add_child(world)
	world.set_process(false)
	var api := Shell.new()
	world.api = api
	world.pack.mark_quest_flag("meiling_defeated")
	world.pack.rainbow_unlocked = true
	world.pack.set_skill_equipped("rainbow", true)
	world.pack.ice_unlocked = true
	world.pack.set_skill_equipped("ice", true)
	world.pack.wind_unlocked = true
	world.pack.set_skill_equipped("wind", false)
	world.pack.study.learned = 3
	world.pack.study.selected = 0
	world.combat.hp = 2
	world.combat.power = 180.
	world.combat.auto_fire = false
	world._enter_mansion()
	var room: Node = world.mansion_visit
	check(room.shared_hud.enabled and api.mode == "peace" and api.meta.room == "mansion", "opt-in same HUD in foyer")
	check(api.sequence == "mode combat boss" and not api.stats[5] and api.stats[6] == 2 and api.stats[0] == 180., "peace keeps real HP/P and disables combat")
	check(api.stats[14] and not api.stats[11] and api.boss[7] and not api.boss[0], "equipment and unlock rules")
	check(api.meta.radar.size() >= 3 and api.meta.radar[0][2] == 5, "local exit and door pins")
	await steps(12)
	var updates := api.updates
	await steps(24)
	check(api.updates == updates, "no redundant idle bridge calls")
	room.set_clock(510.)
	await steps(8)
	check(api.meta.phase == 3 and room.door_open, "clock follows the same phase as the night lock")
	room.enter_annex("feast")
	check(api.mode == "peace" and api.meta.room == "feast" and api.meta.radar.size() == 1, "banquet hall switches local pins")
	room.leave_annex()
	room._ask()
	await steps(2)
	check(api.mode == "modal", "fog prompt owns controls")
	room._decide(true)
	var encounter: Node = room.encounter
	check(api.mode == "modal" and api.meta.room == "library" and encounter.state == "comic", "comic owns controls")
	for i in 4: encounter.select("next")
	await steps(26)
	check(api.mode == "reading" and api.stats[5] and not api.boss[0] and api.meta.radar.back()[2] == 7, "reading enables attack and marks reader")
	world._command(["combat","press"])
	await steps(2)
	check(api.mode == "modal" and encounter.trigger == "noise" and not api.stats[5], "standard shoot starts dialogue")
	for i in 7: encounter._advance_line()
	await steps(2)
	check(api.mode == "fight" and api.boss[0] and api.boss[9] == "帕秋莉·诺蕾姬" and api.meta.radar.back()[2] == 2, "fight switches to shared target and radar")
	check(api.boss[1] == 1560 and api.boss[2] == 1560 and api.boss[3] == 1 and api.meta.prep > 0., "six-segment HP and prep")
	var battle: Node = encounter.battle
	battle.change(2)
	battle.health -= 40
	battle.prep = 0.
	battle.wait = 100.
	battle.invincible = 20.
	await steps(9)
	check(api.boss[1] == 1000 and api.boss[3] == 3 and api.boss[6] == battle.TITLES[2], "continuous boss HP and phase caption")
	world._command(["combat","heal"])
	world._command(["combat","spark"])
	await steps(9)
	check(api.stats[6] == 3 and api.stats[0] == 30. and api.stats[3] > 3. and api.boss[8] == api.stats[3], "real heal and Spark reflected once with shared cooldown")
	world._command(["combat","cycle"])
	world._command(["combat","book"])
	await steps(8)
	check(api.meta.book.selected == 1 and api.meta.book.cd > 0. and api.meta.book.cost == 10 and api.stats[0] == 20., "book switch, spend and independent cooldown")
	world._command(["combat","press"])
	check(battle.firing, "hold to fire")
	world._command(["pause",true])
	check(not battle.firing, "pause releases shooting")
	world._command(["pause",false])
	world._leave_mansion(false)
	check(api.mode == "outside" and not api.boss[0] and api.meta.is_empty(), "exit clears stale boss and room metadata")
	check(world.combat._previous_hud.is_empty() and world.combat.encounter.hud.is_empty(), "outside eligible for fresh full HUD")
	world.api = null
	world._enter_mansion()
	check(not world.mansion_visit.shared_hud.enabled, "desktop retains standalone controls without frontend")
	world._leave_mansion(false)
	world.queue_free()
	await process_frame
	print("SCARLET SHARED HUD ", checks - failures, "/", checks, " passed")
	quit(1 if failures else 0)
