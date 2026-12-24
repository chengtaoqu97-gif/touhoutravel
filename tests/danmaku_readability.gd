extends SceneTree
## Verification suite for 3D Touhou Danmaku Sight-Reading System:
##   godot --headless --path godot --script ../tests/danmaku_readability.gd
const Guide = preload("res://scripts/combat/danmaku_guide.gd")
const Field = preload("res://scripts/boss/ice_field.gd")
const MeilingBarrage = preload("res://scripts/boss/meiling_barrage.gd")
const AyaWind = preload("res://scripts/boss/aya_wind.gd")
const OrbPool = preload("res://scripts/patchouli/orb_pool.gd")
const Pilot = preload("res://scripts/player/broom_flight.gd")
const CirnoPatterns = preload("res://scripts/boss/ice_patterns.gd")

var failures := 0
var checks := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	print("PASS " if ok else "FAIL ", msg)
	if not ok:
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func _test_guide_math_and_pools() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	root.add_child(vp)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.position = Vector3(0.0, 6.0, 6.0)
	cam.look_at(Vector3(0.0, 5.0, -16.0))
	cam.current = true

	var guide := Guide.new()
	vp.add_child(guide)
	var waist := Vector3(0.0, 5.0, 0.0)
	var boss_pos := Vector3(0.0, 5.0, -20.0)

	# 1. IceField: direct-hit bullet + corridor bullet + overhead hail + behind-camera blind-spot threat.
	var ice := Field.new()
	vp.add_child(ice)
	ice.emit(Vector3(0.0, 5.0, -10.0), Vector3.BACK, 10.0, Field.Kind.LANCE) # direct hit in 1.0 s
	ice.emit(Vector3(2.2, 5.0, -10.0), Vector3.BACK, 10.0, Field.Kind.FLAKE) # corridor miss (2.2 m)
	ice.emit(Vector3(0.3, 14.0, 0.2), Vector3.DOWN, 12.0, Field.Kind.HAIL)   # steep overhead hail in 0.75 s
	ice.emit(Vector3(0.0, 5.0, 12.0), Vector3.FORWARD, 12.0, Field.Kind.RED) # behind camera heading at waist in 1.0 s!
	var beams := [{
		"origin": boss_pos,
		"dir": Vector3.BACK,
		"length": 60.0,
		"radius": 0.58,
		"color": Color(0.45, 0.94, 1.0),
		"hot": true,
	}]
	guide.update_guide(cam, waist, boss_pos, true, 1.0, true, 0.016, [ice], beams)
	check(guide.reticle_count == 4, "IceField projects all 4 threatening bullets (direct, corridor, hail, behind)")
	check(guide.direct_threat_count >= 2, "Direct collision threats counted accurately (%d)" % guide.direct_threat_count)
	check(absf(guide.nearest_direct_ttc - 0.75) < 0.08, "Nearest TTC matches overhead hail 0.75s (got %.3f)" % guide.nearest_direct_ttc)
	check(guide.thread_count >= 2, "Urgent direct-hit and overhead hail emit trajectory laser-threads (%d)" % guide.thread_count)
	check(guide.blind_threats.size() >= 1, "Behind-camera incoming bullet emits blind-spot directional threat (%d)" % guide.blind_threats.size())
	check(ice.threat_weights[0] > 0.78, "Direct-hit IceField bullet receives high shader threat weight (%.2f)" % ice.threat_weights[0])

	# 2. Grounded altitude filter: high overhead horizontal bullets must NOT clutter Marisa's floor reading plane.
	ice.clear_enemy()
	ice.emit(Vector3(0.0, 8.2, -8.0), Vector3.BACK, 10.0, Field.Kind.RED) # 3.2 m over Marisa's head
	ice.emit(Vector3(0.4, 5.1, -8.0), Vector3.BACK, 10.0, Field.Kind.GOLD) # waist level
	guide.update_guide(cam, waist, boss_pos, false, 0.8, true, 0.016, [ice])
	check(guide.reticle_count == 1, "Grounded mode filters out safe overhead bullets (reticles=%d)" % guide.reticle_count)

	# 3. Curved trajectory prediction accuracy (midpoint integration).
	var p_curve := Guide.predict_position(Vector3(0, 0, -10), Vector3(0, 0, 10), 0.3, -2.0, 1.0)
	check(p_curve.x > 1.0 and p_curve.y < -0.9, "Curved + gravity bullet prediction bends in X and drops in Y")

	# 4. MeilingBarrage, AyaWind, and Patchouli OrbPool adapters all project cleanly.
	var meiling := MeilingBarrage.new()
	vp.add_child(meiling)
	meiling.prepare(boss_pos, null, false, 0)
	meiling.fire(Vector3(0.1, 5.0, -9.0), Vector3(0.0, 0.0, 12.0), 0, MeilingBarrage.Kind.PETAL)
	guide.update_guide(cam, waist, boss_pos, true, 0.5, true, 0.016, [meiling])
	check(guide.reticle_count == 1 and guide.direct_threat_count == 1, "MeilingBarrage projects direct threat onto reading plane")

	var aya := AyaWind.new()
	vp.add_child(aya)
	aya.prepare(boss_pos, null, false, 0)
	aya.fire(Vector3(-0.2, 5.0, -11.0), Vector3(0.0, 0.0, 14.0), AyaWind.SLASH)
	guide.update_guide(cam, waist, boss_pos, true, 0.5, true, 0.016, [aya])
	check(guide.reticle_count == 1 and guide.direct_threat_count == 1, "AyaWind projects wind slash threat onto reading plane")

	var patchouli_pool := OrbPool.new()
	vp.add_child(patchouli_pool)
	patchouli_pool.init_pool(16)
	patchouli_pool.launch(Vector3(0.0, 5.0, -7.0), Vector3(0.0, 0.0, 8.0), Color("#ff6643"), 3.0, 0.16)
	guide.update_guide(cam, waist, boss_pos, false, 1.0, true, 0.016, [patchouli_pool])
	check(guide.reticle_count == 1 and guide.direct_threat_count == 1, "Patchouli OrbPool projects horizontal threat onto library floor plane")

	vp.queue_free()

func _test_focus_physics_and_camera() -> void:
	var pilot := Pilot.new()
	root.add_child(pilot)
	var cam := Camera3D.new()
	root.add_child(cam)
	pilot.set_mounted(true)
	pilot.snap(Vector3(0, 10, 0), Vector3(0, 10, -20))

	# Compare normal medium flight speed (53 m/s) vs Focus Mode precision speed (~5.2 m/s).
	pilot.focus_weight = 0.0
	for _i in 30:
		pilot.step(1.0 / 60.0, Vector2(1.0, 0.0), 0.0, 1, false, 1.0, 1.0, 0.0)
	var normal_speed := Vector2(pilot.velocity.x, pilot.velocity.z).length()

	pilot.velocity = Vector3.ZERO
	pilot.focus_weight = 1.0
	for _i in 30:
		pilot.step(1.0 / 60.0, Vector2(1.0, 0.0), 0.0, 1, true, 1.0, 1.0, 0.0) # even with boost=true!
	var focus_speed := Vector2(pilot.velocity.x, pilot.velocity.z).length()
	check(normal_speed > 20.0 and focus_speed >= 4.8 and focus_speed <= 5.6,
		"Focus Mode caps flight dodge to crisp ~5.2 m/s precision (normal=%.1f, focus=%.2f)" % [normal_speed, focus_speed])

	# Instant Touhou braking when releasing stick in Focus Mode.
	for _i in 10:
		pilot.step(1.0 / 60.0, Vector2.ZERO, 0.0, 1, false, 1.0, 1.0, 0.0)
	check(Vector2(pilot.velocity.x, pilot.velocity.z).length() < 0.25,
		"Focus Mode halts immediately on stick release (residual=%.3f)" % Vector2(pilot.velocity.x, pilot.velocity.z).length())

	# Tactical reading camera elevates cleanly above Marisa's hat in Focus Mode.
	var flat_floor := func(_p: Vector3) -> float: return 0.0
	pilot.combat_aim_weight = 0.0
	pilot.focus_weight = 0.0
	pilot.camera_transform(cam, flat_floor, Callable(), 0.0)
	var cam_normal_y := cam.global_position.y
	var cam_normal_dist := cam.global_position.distance_to(pilot.eye_anchor())

	pilot.combat_aim_weight = 1.0
	pilot.focus_weight = 1.0
	pilot.camera_transform(cam, flat_floor, Callable(), 0.0)
	var cam_focus_y := cam.global_position.y
	var cam_focus_dist := cam.global_position.distance_to(pilot.eye_anchor())
	check(cam_focus_y > cam_normal_y + 0.8 and cam_focus_dist > cam_normal_dist + 1.2,
		"Tactical reading camera elevates & pulls back in Focus Mode (dy=+%.2f, ddist=+%.2f)" % [cam_focus_y - cam_normal_y, cam_focus_dist - cam_normal_dist])

	pilot.queue_free()
	cam.queue_free()

func _test_pattern_readability_metrics() -> void:
	# Verify Cirno Phase 6 Hail spawns visibly in FRONT of Marisa along boss sightline, not directly overhead blind-spot.
	var field := Field.new()
	root.add_child(field)
	var patt := CirnoPatterns.new()
	patt.field = field
	var player := Vector3(0.0, 5.0, 0.0)
	var boss := Vector3(0.0, 8.0, -22.0)
	patt.reset()
	patt.advance(0.26, 6, boss, player)
	var hail_count := 0
	var forward_hail := 0
	for i in field.enemy.count:
		if field.enemy.kinds[i] == Field.Kind.HAIL:
			hail_count += 1
			if field.enemy.positions[i].z < player.z:
				forward_hail += 1
	check(hail_count == 18 and forward_hail >= 12,
		"Cirno Phase 6 Hail cascades visibly across forward sky (%d/%d ahead of player)" % [forward_hail, hail_count])

	# Verify Perfect Freeze thaw speed is calm & weaveable (~9.2 m/s).
	patt.reset()
	patt.advance(0.05, 4, boss, player)
	patt.advance(1.50, 4, boss, player)
	patt.advance(1.40, 4, boss, player)
	var thawed_speed := field.enemy.velocities[0].length()
	check(absf(thawed_speed - 9.2) < 0.05, "Perfect Freeze thawed orbs travel at readable 9.2 m/s (got %.2f)" % thawed_speed)

	# Verify Cirno Phase 2 Blizzard keeps readable 2-lane safe corridor across difficulty 0 and 3.
	for tier in [0, 3]:
		patt.difficulty = tier
		patt.reset()
		patt.advance(0.26, 2, boss, player)
		var xs: Array[float] = []
		for i in field.enemy.count:
			if field.enemy.kinds[i] == Field.Kind.LANCE:
				xs.append(field.enemy.positions[i].x)
		xs.sort()
		var max_gap := 0.0
		for i in range(xs.size() - 1):
			max_gap = maxf(max_gap, xs[i + 1] - xs[i])
		check(max_gap >= 4.2, "Cirno Phase 2 Blizzard tier %d preserves >= 4.2m open corridor (max_gap=%.2fm)" % [tier, max_gap])

	field.queue_free()

func _test_world_focus_and_shots() -> void:
	var w: Node = load("res://world.tscn").instantiate()
	w.audio_enabled = false
	root.add_child(w)
	w.set_process(false)
	w._configure({"device": "desktop", "low": true, "scene": "lake", "audio": false})
	var c: Node = w.combat
	c.set_enabled(true)
	c.power = 200.0
	c.muzzle = Transform3D(Basis.IDENTITY, Vector3(0, 5, 0))
	c.direction = Vector3.FORWARD

	# Normal shot spread vs Focus shot spread.
	c.focus_weight = 0.0
	c.pool.clear()
	c._shoot()
	var spread_normal: float = absf(c.pool._shots.velocities[1].normalized().x)
	c.focus_weight = 1.0
	c.pool.clear()
	c._shoot()
	var spread_focus: float = absf(c.pool._shots.velocities[1].normalized().x)
	check(spread_focus < spread_normal * 0.45,
		"Focus Mode tightens Marisa star spread cleanly (normal=%.4f -> focus=%.4f)" % [spread_normal, spread_focus])

	# Toggle focus via combat command during active boss fight.
	w.combat.encounter.begin()
	c.command("focus")
	c.advance(0.05)
	check(c.focus_toggled and c.focus_active and c.focus_weight > 0.1 and c.danmaku_guide.visible,
		"Focus command activates precision reading mode & visible 3D Astrolabe Guide during boss fight")
	c.command("focus")
	check(not c.focus_toggled, "Second focus command cleanly toggles Focus Mode off")

	w.queue_free()

func run() -> void:
	_test_guide_math_and_pools()
	_test_focus_physics_and_camera()
	_test_pattern_readability_metrics()
	_test_world_focus_and_shots()
	await process_frame
	await process_frame
	print("Danmaku readability checks: %d total, %d failures" % [checks, failures])
	quit(1 if failures else 0)
