extends SceneTree
## Regression test for v0.34.0 fixes:
## 1. 4-skill carry limit, auto-equip-if-room, legacy save trim, teleport shrine requirement
## 2. Theme-matched icons (wind/rainbow/seat) across note/stg/wa, unified sizes, dynamic arc layout, themed book bar
## 3. Android GLES3 quality safety (android_safe_scale caps, deferred scaling_3d_scale, fixed HARD shadows, quality ceiling)
const Inventory := preload("res://scripts/player/flight_inventory.gd")
const World := preload("res://world.tscn")
const Hud := preload("res://scripts/mobile/android_hud.gd")
const Lighting := preload("res://scripts/env/day_lighting.gd")
const Outdoor := preload("res://scripts/patchouli/outdoor.gd")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		errors += 1

func run() -> void:
	# 1. 4-skill carry limit in FlightInventory
	var pack := Inventory.new()
	check(Inventory.MAX_EQUIPPED_SKILLS == 4, "MAX_EQUIPPED_SKILLS == 4")
	check(pack.equipped_skill_count() == 2 and pack.is_skill_equipped("laser") and pack.is_skill_equipped("spark"), "starts with 2/4 skills equipped (laser, spark)")
	check(not pack.set_skill_equipped("ice", true), "cannot equip locked skill")
	pack.amounts[Inventory.CRYSTAL] = 1
	pack.amounts[Inventory.DUSK] = 1
	pack.amounts[Inventory.FEATHER] = 1
	check(pack.craft(Inventory.ICE_RECIPE, "alchemy") and pack.is_skill_equipped("ice") and pack.equipped_skill_count() == 3, "3rd skill auto-equips (3/4)")
	check(pack.craft(Inventory.MOON_RECIPE, "alchemy") and pack.is_skill_equipped("moon") and pack.equipped_skill_count() == 4, "4th skill auto-equips (4/4)")
	check(pack.craft(Inventory.WIND_RECIPE, "alchemy") and not pack.is_skill_equipped("wind") and pack.equipped_skill_count() == 4, "5th skill stays in reserve when 4/4 full")
	check(pack.unlock_rainbow() and not pack.is_skill_equipped("rainbow") and pack.equipped_skill_count() == 4, "6th skill stays in reserve when 4/4 full")
	check(not pack.set_skill_equipped("wind", true) and not pack.set_skill_equipped("rainbow", true), "set_skill_equipped rejects 5th skill")
	check(pack.set_skill_equipped("moon", false) and pack.equipped_skill_count() == 3, "unequipping frees a slot (3/4)")
	check(pack.set_skill_equipped("rainbow", true) and pack.equipped_skill_count() == 4, "can swap in reserve skill after freeing a slot")
	# Legacy save with all 6 equipped gets trimmed to 4
	var legacy := {
		"items": Array(pack.amounts),
		"ice_unlocked": true, "moon_unlocked": true, "wind_unlocked": true, "rainbow_unlocked": true,
		"equipped_skills": {"laser": true, "spark": true, "ice": true, "moon": true, "wind": true, "rainbow": true},
	}
	pack.restore(legacy)
	check(pack.equipped_skill_count() == 4, "legacy 6-skill save trimmed to 4")

	# Teleport shrine requirement in World
	var w: Node = World.instantiate()
	w.audio_enabled = false
	root.add_child(w)
	w.set_process(false)
	w.pack.ice_unlocked = true
	w.pack.set_skill_equipped("ice", false)
	w.pilot.position = Vector3(5000.0, 20.0, 5000.0) # Far from any shrine
	w._command(["toggle_skill", "ice"])
	check(not w.pack.is_skill_equipped("ice"), "toggle_skill rejected away from teleport shrine")
	var first_circle: Dictionary = w.shrines.metadata_list()[0]
	var loc: Vector3 = w.shrines.get_circle(str(first_circle.id)).pos
	w.pilot.position = loc + Vector3.UP * 0.2
	w.pack.activate_circle(str(first_circle.id))
	w._command(["toggle_skill", "ice"])
	check(w.pack.is_skill_equipped("ice"), "toggle_skill succeeds at activated teleport shrine")
	w.pack.set_skill_equipped("ice", false)

	# 2. Themed icons & uniform HUD layout
	for theme: String in ["note", "stg", "wa"]:
		for icon_name: String in ["wind", "rainbow", "seat"]:
			var path := "res://ui/themes/%s/%s.png" % [theme, icon_name]
			check(ResourceLoader.exists(path), "themed icon exists: %s/%s.png" % [theme, icon_name])
	var hud := Hud.new()
	hud.world = w
	root.add_child(hud)
	for theme: String in ["note", "stg", "wa"]:
		hud.ui_theme = theme
		hud._rebuild()
		await process_frame
		check(hud.wind_button.custom_minimum_size == hud.laser_button.custom_minimum_size, "%s: wind matches laser button size" % theme)
		check(hud.rainbow_button.custom_minimum_size == hud.laser_button.custom_minimum_size, "%s: rainbow matches laser button size" % theme)
		check(hud.seat_button.has_node("Art"), "%s: seat_button uses themed icon art" % theme)
		check(hud.cycle_button.text == "换书", "%s: cycle_button removes PC key prefix" % theme)
		# Check 4 visible skills pack cleanly with zero overlap
		hud.combatState(100.0, 0.0, 0.0, 0.0, "idle", true, 3, 3, true, "", 0.0, true, 0.0, -1.0, true, 0.0)
		hud.bossState(false, 100, 100, 1, 3, 0, "", false, 0.0)
		var vis: Array[Button] = []
		for b: Button in [hud.laser_button, hud.spark_button, hud.ice_button, hud.moon_button, hud.wind_button, hud.rainbow_button]:
			if b.visible: vis.append(b)
		check(vis.size() <= 4, "%s: at most 4 skill buttons visible in arc" % theme)
		if theme != "wa":
			for i in vis.size():
				for j in range(i + 1, vis.size()):
					check(vis[i].get_global_rect().get_center().distance_to(vis[j].get_global_rect().get_center()) >= 70.0, "%s: skill arc slot %d/%d clear" % [theme, i, j])
	hud.queue_free()

	# Check outdoor.gd references themed colors and omits K/U on touch UI
	var outdoor_src := FileAccess.get_file_as_string("res://scripts/patchouli/outdoor.gd")
	check(outdoor_src.contains('"note":') and outdoor_src.contains('"wa":') and outdoor_src.contains('"stg":'), "outdoor.gd styles per active theme")
	var outdoor := Outdoor.new()
	root.add_child(outdoor)
	outdoor._init_view()
	var gap := (root.get_visible_rect().size.y - outdoor.card.position.y) / outdoor.scale_ui
	check(outdoor_src.contains('"换书"') and is_equal_approx(gap,116.),"mobile book bar clears the current HUD")
	outdoor.queue_free()

	# 3. Android GLES3 quality safety
	var s0: float = w.android_safe_scale(0, Vector2i(2400, 1080), 1.0)
	var s1: float = w.android_safe_scale(1, Vector2i(2400, 1080), 0.833)
	var s2: float = w.android_safe_scale(2, Vector2i(2400, 1080), 0.667)
	check(s0 > s1 and s1 > s2 and s0 <= 0.85, "android_safe_scale keeps High>Balanced>Smooth within safe FBO cap (%.3f/%.3f/%.3f)" % [s0, s1, s2])
	var previous_scale := root.scaling_3d_scale
	w._update_render_scale()
	check(w._pending_render_scale > 0. and root.scaling_3d_scale == previous_scale, "viewport resize is deferred")
	w._update_render_scale()
	var target: float = w._pending_render_scale
	await process_frame
	check(w._pending_render_scale < 0. and is_equal_approx(root.scaling_3d_scale, target), "coalesced viewport resize")
	var dl_src := FileAccess.get_file_as_string("res://scripts/env/day_lighting.gd")
	check(dl_src.contains("if is_android:") and dl_src.contains("SHADOW_QUALITY_HARD") and dl_src.contains("[0.92, 0.65, 0.3]"), "Android fixed shadow and v0.55 tier strengths")

	w.queue_free()
	await process_frame
	print("TOTAL_ERRORS=%d" % errors)
	quit(errors)
