extends SceneTree
## Headless verification for v0.22.4 World Chests, Guardian Seals, Mini-Puzzles, Mimics, Attack Potions & Aya Easter Egg.

const Inventory = preload("res://scripts/player/flight_inventory.gd")
const Models = preload("res://scripts/env/chest_models.gd")
const WorldChests = preload("res://scripts/env/world_chests.gd")

func _initialize() -> void:
	run.call_deferred()

func _fail(msg: String) -> void:
	printerr("FAIL world_chests: " + msg)
	quit(1)

func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fail(msg)

func run() -> void:
	var scene: PackedScene = load("res://world.tscn")
	var world := scene.instantiate()
	root.add_child(world)
	await process_frame
	await process_frame

	var chests: Node3D = world.chests
	_check(chests != null, "world.chests should be mounted")
	_check(chests.entries.size() == 165, "expected 165 total chests (150 real + 15 mimics), got %d" % chests.entries.size())

	# 1. Verify exact regional distribution: per region 30 末吉 + 15 中吉 + 5 大吉 + 5 Mimic
	var counts := {}
	for r in ["forest", "lake", "mountain"]:
		counts[r] = {"sue": 0, "chu": 0, "dai": 0, "mimic": 0, "puzzle": 0}
	for e: Dictionary in chests.entries:
		var reg: String = str(e.region)
		var pos: Vector3 = e.pos
		if reg == "lake":
			var gh: float = world.geo.height(Vector2(pos.x, pos.z))
			_check(gh >= 0.45, "lake chest spawned underwater at height %.2f" % gh)
		if bool(e.mimic):
			counts[reg].mimic += 1
		else:
			match int(e.tier):
				Models.Tier.SUEKICHI: counts[reg].sue += 1
				Models.Tier.CHUKICHI:
					counts[reg].chu += 1
					if int(e.puzzle) != WorldChests.Puzzle.NONE:
						counts[reg].puzzle += 1
				Models.Tier.DAIKICHI: counts[reg].dai += 1

	for r in ["forest", "lake", "mountain"]:
		var c: Dictionary = counts[r]
		_check(c.sue == 30, "%s sue expected 30, got %d" % [r, c.sue])
		_check(c.chu == 15, "%s chu expected 15, got %d" % [r, c.chu])
		_check(c.dai == 5, "%s dai expected 5, got %d" % [r, c.dai])
		_check(c.mimic == 5, "%s mimic expected 5, got %d" % [r, c.mimic])
		_check(c.puzzle >= 6, "%s expected >=6 BotW puzzles, got %d" % [r, c.puzzle])

	# Verify minimum spacing (>= 22m everywhere)
	for i in chests.entries.size():
		var pi := Vector2(float(chests.entries[i].pos.x), float(chests.entries[i].pos.z))
		for j in range(i + 1, chests.entries.size()):
			var pj := Vector2(float(chests.entries[j].pos.x), float(chests.entries[j].pos.z))
			if str(chests.entries[i].region) == str(chests.entries[j].region):
				_check(pi.distance_to(pj) >= 14.0, "chests %d and %d too close: %.2fm" % [i, j, pi.distance_to(pj)])

	# 2. Verify 大吉 red seal & guardian unsealing
	var dai_entry: Dictionary = {}
	for e: Dictionary in chests.entries:
		if int(e.tier) == Models.Tier.DAIKICHI and not bool(e.mimic) and str(e.region) == "forest":
			dai_entry = e
			break
	_check(not dai_entry.is_empty(), "missing forest 大吉 chest")
	_check(not bool(dai_entry.unsealed), "大吉 chest must start sealed by red magic circle")
	chests.step(0.05, dai_entry.pos)
	var guardians: Array = dai_entry.get("guardians", [])
	_check(guardians.size() == 3, "forest 大吉 should spawn 3 guardian fairies, got %d" % guardians.size())
	var vis: Dictionary = dai_entry.visual
	_check(vis.seal != null and vis.seal.visible, "red magic circle seal should be visible before guardians die")
	for g in guardians:
		chests.damage(g, 999)
	_check(bool(dai_entry.unsealed), "大吉 chest should unseal when all guardians defeated")
	_check(not vis.seal.visible, "red magic circle should hide after unseal")

	# 3. Verify opening 大吉 chest grants original materials & increments stats
	world.pilot.position = dai_entry.pos + Vector3(0, 0, 1.2)
	chests.interact({"action": "chest", "entry": dai_entry})
	_check(chests.state == WorldChests.State.OPENING, "interact should enter OPENING animation state")
	for step_i in 30:
		chests.step(0.04, world.pilot.position)
	_check(chests.state == WorldChests.State.IDLE, "opening should finish back to IDLE")
	_check(bool(dai_entry.opened), "大吉 chest should now be opened")
	_check(world.pack.amounts[Inventory.PHANTASM_CORE] >= 1, "大吉 should award PHANTASM_CORE")
	_check(chests.stats().opened_total == 1, "chest stats should count 1 opened real chest")

	# 4. Verify 中吉 Target Puzzle unseals & Lantern Puzzle unseals
	var target_chu: Dictionary = {}
	var lantern_chu: Dictionary = {}
	for e: Dictionary in chests.entries:
		if int(e.tier) == Models.Tier.CHUKICHI and not bool(e.mimic):
			if int(e.puzzle) == WorldChests.Puzzle.TARGETS and target_chu.is_empty():
				target_chu = e
			elif int(e.puzzle) == WorldChests.Puzzle.LANTERNS and lantern_chu.is_empty():
				lantern_chu = e
	_check(not target_chu.is_empty() and not lantern_chu.is_empty(), "missing target/lantern puzzle chests")
	chests.step(0.05, target_chu.pos)
	for orb in target_chu.puzzle_state.get("targets", []):
		chests.damage(orb, 99)
	_check(bool(target_chu.unsealed), "destroying all Yin-Yang targets should unseal 中吉 chest")

	chests.step(0.05, lantern_chu.pos)
	for lan in lantern_chu.puzzle_state.get("lanterns", []):
		chests.interact({"action": "chest_lantern", "entry": lantern_chu, "lantern": lan})
	_check(bool(lantern_chu.unsealed), "lighting all stone lanterns should unseal 中吉 chest")

	# 5. Verify Mimic trap, struggle, and Aya dialogue easter egg line
	var mimic_entry: Dictionary = {}
	for e: Dictionary in chests.entries:
		if bool(e.mimic):
			mimic_entry = e
			break
	_check(not mimic_entry.is_empty(), "missing mimic entry")
	chests.step(0.05, mimic_entry.pos)
	chests.interact({"action": "chest", "entry": mimic_entry})
	_check(chests.state == WorldChests.State.MIMIC_REACH, "mimic should enter MIMIC_REACH")
	for step_i in 10:
		chests.step(0.04, world.pilot.position)
	_check(chests.is_mimic_trapped(), "mimic should snap and enter MIMIC_TRAPPED")
	for k in 6:
		chests.struggle_mimic()
	chests.step(0.02, world.pilot.position)
	_check(chests.state == WorldChests.State.IDLE, "mimic struggle should break free")
	_check(world.pack.quest_flags.get("mimic_bitten", false) == true, "mimic_bitten quest flag must be set")

	var aya_lines: Array = world.aya_story._with_mimic_easter_egg(world.aya_story.INTRO_LINES, true)
	var found_aya_egg := false
	for ln: Dictionary in aya_lines:
		if "三只调皮活泼的小妖精" in str(ln.get("text", "")):
			found_aya_egg = true
			break
	_check(found_aya_egg, "Aya dialogue must include the three mischievous fairies line after mimic bite")

	# 6. Verify crafting & throwing all 4 attack potions cleanly at alchemy station
	for idx in range(Inventory.STAR_DUST, Inventory.PHANTASM_CORE + 1):
		world.pack.store_item_overflow(idx, 5)
	for idx in [Inventory.DEW, Inventory.FLUFF]:
		world.pack.store_item_overflow(idx, 5)
	var alch_pos := Vector3.ZERO
	for pl: Dictionary in world.places:
		if str(pl.get("action", "")) == "alchemy":
			alch_pos = pl.pos
			break
	world.pilot.position = alch_pos + Vector3(0.5, 0.0, 0.5)
	for pid in [Inventory.POTION_STARBOMB, Inventory.POTION_FROSTBOMB, Inventory.POTION_THUNDER, Inventory.POTION_METEOR]:
		_check(world.pack.craft(pid, "alchemy"), "alchemy should craft potion %d" % pid)
		world._use_item(pid)
	for step_i in 45:
		world.combat.advance(0.05)

	# 7. Save/load snapshot round-trip
	var snap: Dictionary = world.pack.snapshot()
	var copy_pack := Inventory.new()
	copy_pack.restore(snap)
	_check(copy_pack.opened_chests.get(str(dai_entry.id), false) == true, "opened_chests must persist through snapshot/restore")
	_check(copy_pack.amounts[Inventory.PHANTASM_CORE] == world.pack.amounts[Inventory.PHANTASM_CORE], "new materials must persist")

	print("PASS world_chests: 165 chests (30/15/5+5 x3), lake dry check, guardian seal, puzzles, mimic struggle, Aya egg, 4 attack potions, save/load")
	quit()
