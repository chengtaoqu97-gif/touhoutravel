extends SceneTree
## Regression test for v0.33.0 fixes:
## 1. Indoor Marisa lighting, ACES grading, genso_indoor global, and mounted lift
## 2. Removed ice/moon skill cut-ins and shortened cut-in duration
## 3. Portable/Android high-quality safety (no fullscreen post pass / HDR glow / MSAA_2X)
## 4. Genshin-style zoom bounds (1.45..8.5), outdoors/indoors camera_zoom, and pinch gesture
const Lighting := preload("res://scripts/env/day_lighting.gd")
const Scarlet := preload("res://scripts/interior/scarlet_visit.gd")
const Flight := preload("res://scripts/player/broom_flight.gd")
const Galgame := preload("res://scripts/mobile/galgame_dialogue.gd")
const AndroidHUD := preload("res://scripts/mobile/android_hud.gd")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		errors += 1

func run() -> void:
	# 1. Indoor Marisa parity
	var packed := load(Scarlet.SCENE_PATH) as PackedScene
	check(packed != null, "scarlet interior scene loads")
	var visit := Scarlet.new()
	root.add_child(visit)
	var built := visit.build(packed, null)
	check(built, "scarlet visit builds standalone")
	if built:
		var dir_lights := visit.viewport.find_children("*", "DirectionalLight3D", true, false)
		check(not dir_lights.is_empty(), "indoor DirectionalLight3D present")
		if not dir_lights.is_empty():
			var d := dir_lights[0] as DirectionalLight3D
			check(d.rotation_degrees.x < -30.0, "indoor DirectionalLight3D shines downward (neg X pitch)")
			check(is_equal_approx(d.light_energy, 1.05), "indoor DirectionalLight3D energy matches 1.05")
		check(is_equal_approx(visit.environment.tonemap_white, 4.2), "indoor tonemap_white matches outdoor 4.2")
		check(is_equal_approx(visit.environment.tonemap_exposure, 0.96), "indoor tonemap_exposure matches outdoor 0.96")
		check(is_equal_approx(visit.environment.ambient_light_energy, 0.44), "indoor foyer ambient_light_energy tuned to 0.44")
		var indoor_val: Variant = RenderingServer.global_shader_parameter_get("genso_indoor")
		check(ProjectSettings.has_setting("shader_globals/genso_indoor") and (indoor_val == null or is_equal_approx(float(indoor_val), 1.0)), "genso_indoor registered (1.0 when renderer active)")
		check(visit._shadow_disc != null and visit._shadow_disc.get_parent() == visit.walker, "indoor contact shadow disc attached")
		visit.set_mounted(true, false)
		check(is_equal_approx(visit.rider.position.y, Scarlet.SUMMON_RISE), "indoor mounted rider lifted to SUMMON_RISE")
		check(is_equal_approx(visit.broom_pivot.position.y, Scarlet.SUMMON_RISE), "indoor mounted broom_pivot lifted to SUMMON_RISE")
		check(is_equal_approx(visit.core_position().y - visit.walker.position.y, 0.95), "indoor mounted core_position height 0.95")
		visit.set_mounted(false, false)
		check(is_equal_approx(visit.rider.position.y, 0.0), "indoor dismounted rider returns to y=0")
		# Indoor camera_zoom bounds
		visit.set_chase_distance(4.35, true)
		visit.zoom_by(-10.0)
		check(is_equal_approx(visit.chase_distance, 1.45), "indoor zoom_by clamps to MIN_CHASE 1.45")
		visit.zoom_by(20.0)
		check(is_equal_approx(visit.chase_distance, 8.5), "indoor zoom_by clamps to MAX_CHASE 8.5")
		# Close-up head cull
		visit.set_chase_distance(1.45, true)
		var cam := visit.camera
		check(cam.get_cull_mask_value(4) or cam.position.length() <= 1.6, "indoor close-up camera stays valid")
		# Portable/tier quality guard inside mansion
		visit.apply_quality(2)
		check(not visit.environment.glow_enabled, "indoor glow disabled on tier 2")
	visit.queue_free()
	await process_frame
	var indoor_after: Variant = RenderingServer.global_shader_parameter_get("genso_indoor")
	check(indoor_after == null or is_equal_approx(float(indoor_after), 0.0), "genso_indoor resets to 0.0 on _exit_tree")

	# 2. Cut-in cleanup and shortened timing
	var combat_src := FileAccess.get_file_as_string("res://scripts/combat/marisa_combat.gd")
	check(combat_src.count("spellCutin(") == 1, "marisa_combat.gd keeps only spark spellCutin")
	check(combat_src.contains('spellCutin("marisa", "恋符「极限火花」")'), "spark spellCutin preserved")
	check(not combat_src.contains('spellCutin("cirno"') and not combat_src.contains('spellCutin("rumia"'), "cirno/rumia skill cut-ins removed")
	var dlg := Galgame.new()
	root.add_child(dlg)
	dlg.show_cutin("marisa", "恋符「极限火花」")
	check(dlg._cutin_timer.wait_time <= 0.85, "cut-in hold timer <= 0.85s (got %.2f)" % dlg._cutin_timer.wait_time)
	check(dlg._cutin_band.get_anchor(SIDE_BOTTOM) - dlg._cutin_band.get_anchor(SIDE_TOP) <= 0.25, "normal cut-in band height compact (<=25% screen)")
	dlg.queue_free()

	# 3. Portable/Android high-quality crash prevention
	var light := Lighting.new()
	root.add_child(light)
	light.portable = true
	for t in [0, 1, 2, 0]:
		light.set_perf_tier(t)
		check(not light.frame.visible, "portable tier %d disables fullscreen film finish pass" % t)
		check(not light.atmosphere.glow_enabled, "portable tier %d disables RGBA16F glow" % t)
		check(not light.rim.visible, "portable tier %d disables rim light" % t)
		check(not bool(light.film.get_shader_parameter("edge_filter")), "portable tier %d disables edge_filter" % t)
	light.portable = false
	light.set_perf_tier(0)
	check(light.frame.visible and light.atmosphere.glow_enabled, "desktop tier 0 retains film finish and glow")
	light.queue_free()

	var world_src := FileAccess.get_file_as_string("res://scripts/world.gd")
	check(world_src.contains("android_recovery = false") or world_src.contains("android_recovery=false"), "manual quality switch clears android_recovery")
	check(world_src.contains('OS.has_feature("android")'), "world.gd guards MSAA_2X on Android")

	# 4. Outdoor Genshin camera zoom & smooth damping + native two-finger pinch
	var pilot := Flight.new()
	root.add_child(pilot)
	check(is_equal_approx(Flight.MIN_CHASE_DISTANCE, 1.45) and is_equal_approx(Flight.MAX_CHASE_DISTANCE, 8.5), "outdoor chase distance range 1.45..8.5")
	pilot.set_chase_distance(4.35, true)
	pilot.zoom_by(-10.0)
	check(is_equal_approx(pilot.chase_distance, 1.45), "outdoor zoom_by clamps to 1.45")
	pilot.zoom_by(20.0)
	check(is_equal_approx(pilot.chase_distance, 8.5), "outdoor zoom_by clamps to 8.5")
	var test_cam := Camera3D.new()
	root.add_child(test_cam)
	pilot.position = Vector3(0.0, 5.0, 0.0)
	pilot.set_chase_distance(4.0, true)
	pilot.zoom_by(2.0)
	pilot.camera_transform(test_cam, func(_p): return 0.0, func(_p): return false, 0.05)
	check(pilot._smooth_distance > 4.0 and pilot._smooth_distance < 6.0, "outdoor smooth zoom damps gradually with dt > 0")
	pilot.camera_transform(test_cam, func(_p): return 0.0, func(_p): return false, 0.0)
	check(is_equal_approx(pilot._smooth_distance, 6.0), "outdoor zoom snaps cleanly when dt == 0")
	# Combat aim shoulder offset vs centered exploration
	pilot.yaw = 0.0
	pilot.pitch = 0.0
	pilot.combat_aim_weight = 0.0
	pilot.camera_transform(test_cam, func(_p): return 0.0, func(_p): return false, 0.0)
	var explore_x := test_cam.position.x
	pilot.combat_aim_weight = 1.0
	pilot.camera_transform(test_cam, func(_p): return 0.0, func(_p): return false, 0.0)
	check(absf(explore_x) < 0.05 and absf(test_cam.position.x - 0.24) < 0.05, "centered exploration vs 0.24m combat shoulder offset")
	test_cam.queue_free()
	pilot.queue_free()

	# Two-finger pinch gesture in android_hud.gd
	var hud := AndroidHUD.new()
	hud.root = Control.new()
	hud.root.size = Vector2(1280, 720)
	hud.root.visible = true
	hud.bag = PanelContainer.new()
	hud.bag.visible = false
	hud.menu_panel = PanelContainer.new()
	hud.menu_panel.visible = false
	hud.stick = TextureRect.new()
	var zoom_cmds: Array = []
	var mock_world := _MockWorld.new(zoom_cmds)
	hud.world = mock_world
	var t1 := InputEventScreenTouch.new()
	t1.index = 0
	t1.pressed = true
	t1.position = Vector2(800, 360)
	var t2 := InputEventScreenTouch.new()
	t2.index = 1
	t2.pressed = true
	t2.position = Vector2(900, 360)
	hud._unhandled_input(t1)
	hud._unhandled_input(t2)
	var d2 := InputEventScreenDrag.new()
	d2.index = 1
	d2.position = Vector2(1000, 360) # span 100 -> 200 (spread out = zoom in = negative delta)
	hud._unhandled_input(d2)
	check(hud.pinch_finger == 1 and not zoom_cmds.is_empty() and float(zoom_cmds[-1]) < 0.0, "two-finger pinch out emits negative camera_zoom")
	var u2 := InputEventScreenTouch.new()
	u2.index = 1
	u2.pressed = false
	u2.position = Vector2(1000, 360)
	hud._input(u2)
	check(hud.pinch_finger == -1, "pinch finger cleared on release")
	hud.bag.free()
	hud.menu_panel.free()
	hud.stick.free()
	hud.root.free()
	hud.free()
	mock_world.free()

	await process_frame
	print("TOTAL_ERRORS=%d" % errors)
	quit(errors)

class _MockWorld extends Node:
	var cmds: Array
	func _init(c: Array) -> void:
		cmds = c
	func _command(args: Array) -> void:
		if args.size() >= 2 and args[0] == "camera_zoom":
			cmds.append(args[1])
