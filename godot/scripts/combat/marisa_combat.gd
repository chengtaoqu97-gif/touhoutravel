extends Node3D
## Spell clocks run in active game seconds. All casts share the same physical muzzle.
const Trace = preload("res://scripts/combat/combat_trace.gd")
const Target = preload("res://scripts/combat/kedama.gd")
const Pool = preload("res://scripts/combat/combat_pool.gd")
const WaistMarkers = preload("res://scripts/combat/waist_markers.gd")
const DanmakuGuide = preload("res://scripts/combat/danmaku_guide.gd")
const DanmakuOverlay = preload("res://scripts/combat/danmaku_overlay.gd")
const Art = preload("res://scripts/combat/spell_visuals.gd")
const Inventory = preload("res://scripts/player/flight_inventory.gd")
const WildEcology = preload("res://scripts/wild/wild_ecology.gd")
const RANGE := 150.0
const RATE := 1.0 / 7.5
const EPS := 0.000001
const MAX_HP := 3
const SkillPower = preload("res://scripts/combat/skill_power.gd")
const MAX_POWER := SkillPower.MAX_POWER
const SPELL_COST := SkillPower.SPARK_COST
const HEAL_COST := SkillPower.HEAL_COST
var stage: Node
var terrain := Trace.new()
var pool := Pool.new()
var rumia := preload("res://scripts/boss/rumia_encounter.gd").new()
var encounter := preload("res://scripts/boss/cirno_encounter.gd").new()
var wild := WildEcology.new()
var art := Art.new()
var _waist_markers := WaistMarkers.new()
var danmaku_guide := DanmakuGuide.new()
var danmaku_overlay := DanmakuOverlay.new()
var focus_toggled := false
var focus_active := false
var focus_weight := 0.0
var targets: Array[Target] = []
var hp := MAX_HP
var power := MAX_POWER
var mode := "idle"
var age := 0.0
var laser_cd := 0.0
var spark_cd := 0.0
var held := false
var pending_shot := false
var shot_wait := 0.0
var peaceful := 10.0
var pulse := 0.0
var presence := 0.0
var direction := Vector3.FORWARD
var beam_end := Vector3.ZERO
var muzzle := Transform3D.IDENTITY
var _damage_clock := 0.0
var _hud_clock := 0.0
var _previous_hud: Array = []
var library_magic := preload("res://scripts/patchouli/outdoor.gd").new()
var gale := preload("res://scripts/combat/maple_gale.gd").new()
var rainbow := preload("res://scripts/combat/rainbow_rush.gd").new()
var _field_live := false
var _needs_aim := true
var _enabled := true
var _rng := RandomNumberGenerator.new()
var _q_since := -1
var wind_strength := 0.0
var fov_kick := 0.0
var _shoulder := 0.0
const FLASH := preload("res://shaders/combat/hit_flash.gdshader")
var _shake := 0.0
var _shake_decay := 6.0
var _shake_clock := 0.0
var _flash_material := ShaderMaterial.new()
var _flash_meshes: Dictionary = {}
var _flash_level := 0.0
var _flash_actor: Node = null
var _flare_wait := 0.0
var _graze_vfx_cd := 0.0
var auto_fire := true
var auto_lock := true
var _pinned_id := 0
var _target_mark := Node2D.new()
var _lock_ids: Array[int] = []
var _fire_nearby := false
var locked_target: Node3D = null
var locked_name := ""
var locked_velocity := Vector3.ZERO
var freeze_left := 0.0
var freeze_grace := 0.0
var _ice_cage := MeshInstance3D.new()
var _ice_cage_shake := 0.0
var _potions: Array[Dictionary] = []
var _potion_arcs: Array[Dictionary] = []
var _delayed_meteors: Array[Dictionary] = []
var _potion_mesh: SphereMesh
var _arc_mesh: CylinderMesh

func _ready() -> void:
	_flash_material.shader = FLASH
	add_child(pool)
	add_child(gale)
	add_child(rainbow)
	add_child(library_magic)
	add_child(art)
	add_child(_waist_markers)
	var marks := CanvasLayer.new()
	add_child(marks)
	marks.add_child(_target_mark)
	_target_mark.hide()
	_target_mark.draw.connect(_draw_mark)
	add_child(danmaku_guide)
	danmaku_overlay.toggle_callback = func(): command("focus")
	add_child(danmaku_overlay)
	add_child(encounter)
	add_child(rumia)
	add_child(wild)
	var cage_mesh := CylinderMesh.new()
	cage_mesh.top_radius = 0.72
	cage_mesh.bottom_radius = 0.88
	cage_mesh.height = 1.95
	cage_mesh.radial_segments = 6
	_ice_cage.mesh = cage_mesh
	var cage_mat := StandardMaterial3D.new()
	cage_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cage_mat.albedo_color = Color(0.55, 0.90, 1.0, 0.42)
	cage_mat.emission_enabled = true
	cage_mat.emission = Color(0.35, 0.85, 1.0)
	cage_mat.emission_energy_multiplier = 1.15
	cage_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ice_cage.material_override = cage_mat
	_ice_cage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ice_cage.hide()
	add_child(_ice_cage)
	_potion_mesh = SphereMesh.new()
	_potion_mesh.radius = 0.22
	_potion_mesh.height = 0.50
	_potion_mesh.radial_segments = 10
	_potion_mesh.rings = 5
	_arc_mesh = CylinderMesh.new()
	_arc_mesh.top_radius = 0.09
	_arc_mesh.bottom_radius = 0.09
	_arc_mesh.height = 1.0
	_arc_mesh.radial_segments = 6
	_rng.randomize()

func configure(world: Node) -> void:
	stage = world
	terrain.configure(world)
	gale.configure(self)
	rainbow.configure(self)
	_previous_hud.clear()
	cancel()
	pool.clear()
	hp = MAX_HP
	power = MAX_POWER
	freeze_left = 0.0
	freeze_grace = 0.0
	_ice_cage.hide()
	var voyage := stage.get_node_or_null("/root/Voyage") if stage.is_inside_tree() else null
	if voyage: auto_lock = voyage.enabled("auto_lock")
	_clear_lock()
	spark_cd = 0.0
	laser_cd = 0.0
	peaceful = 10.0
	presence = 0.0
	art.hide()
	_waist_markers.hide()
	danmaku_guide.reset()
	danmaku_overlay.sync(false, false, false, 0.0, null, 0.0)
	focus_toggled = false
	focus_active = false
	focus_weight = 0.0
	_enabled = true
	if targets.is_empty():
		for i in 10:
			var target := Target.new()
			target.name = "Kedama%02d" % i
			add_child(target)
			targets.append(target)
	var start: Vector2 = world.geo.forest_entry
	var trail: Vector2 = (world.geo.trail.sample_baked(42.0)-start).normalized()
	var side := Vector2(-trail.y,trail.x)
	for i in 5:
		var offset: Vector2 = [Vector2(0,11),Vector2(-3.4,18),Vector2(3.6,23),Vector2(-1.6,30),Vector2(1.0,36)][i]
		var point: Vector3 = world.geo.point(start+trail*offset.y+side*offset.x)
		targets[i].setup(point + Vector3.UP*(1.78 + 0.18*(i%3)), i)
	var bank: Vector2 = world.geo.lake_spawn
	for i in 5:
		var offset: Vector2 = [Vector2(0,-12),Vector2(-5,-19),Vector2(4,-25),Vector2(-9,-33),Vector2(2,-42)][i]
		var point: Vector3 = world.geo.point(bank + offset)
		point.y = maxf(point.y,0.0)+2.0+0.4*(i%3)
		targets[5+i].setup(point,5+i)
	rumia.configure(world,self)
	encounter.configure(world,self)
	wild.configure(world,self)
	_notify()

func _notify() -> void:
	if not stage.api: return
	var remaining := maxf(0.,5.0-age) if mode=="laser" else 0.
	var wind_on: bool = stage.pack.wind_unlocked and stage.pack.is_skill_equipped("wind")
	var rainbow_on: bool = stage.pack.rainbow_unlocked and stage.pack.is_skill_equipped("rainbow")
	var mimic_prog: float = stage.chests.mimic_progress() if stage.get("chests") != null else -1.0
	var state := [floori(power + 1e-5),ceili(remaining*10),ceili(laser_cd*10),ceili(spark_cd*10),mode,_enabled,hp,MAX_HP,auto_fire,locked_name,ceili(freeze_left*10),wind_on,ceili(gale.cooldown*10),ceili(mimic_prog*100),rainbow_on,ceili(rainbow.cooldown*10),auto_lock,_lock_ids.size(),_lock_index()]
	if state != _previous_hud:
		_previous_hud = state
		if OS.has_feature("web") or stage.api.has_method("lockState"):
			stage.api.lockState(auto_lock,_lock_ids.size(),_lock_index())
		stage.api.combatState(power,remaining,laser_cd,spark_cd,mode,_enabled,hp,MAX_HP,auto_fire,locked_name,freeze_left,wind_on,gale.cooldown,mimic_prog,rainbow_on,rainbow.cooldown)

func is_frozen() -> bool:
	return freeze_left > 0.001

func apply_freeze(seconds := 3.0) -> void:
	if freeze_grace > 0.0 or freeze_left > 0.0:
		return
	if wild.buffs.absorb():
		freeze_grace = 1.2
		_sound("shatter")
		if stage.api: stage.api.message("星光护盾抵挡了冰冻射线！")
		return
	freeze_left = seconds
	rainbow.cancel()
	if mode != "idle":
		_end_spell()
	held = false
	shake(0.16, 4.5)
	_sound("ice")
	pool.burst(encounter.core(), true, true)
	if stage.api:
		stage.api.message("❄ 被冰冻射线命中！连按按键/点击加速挣脱（3秒）")
	_notify()

func struggle_freeze() -> void:
	if freeze_left <= 0.0:
		return
	freeze_left = maxf(0.0, freeze_left - 0.38)
	_ice_cage_shake = 1.0
	pool.burst(encounter.core(), true, false)
	_sound("shatter")
	if freeze_left <= 0.0:
		freeze_grace = 1.0
		_ice_cage.hide()
		pool.burst(encounter.core(), true, true)
		if stage.api: stage.api.message("破冰挣脱！")
	_notify()

func add_power(delta: float) -> void:
	power = clampf(power + delta, 0.0, MAX_POWER)

func basic_shot_count() -> int:
	return SkillPower.primary_count(power)

func can_pay_skill(action: String) -> bool:
	return power + EPS >= SkillPower.cost(action)

func spend_skill_power(action: String) -> bool:
	if not can_pay_skill(action): return false
	add_power(-SkillPower.cost(action))
	return true

func heal_player(hearts: int) -> int:
	if hearts <= 0:
		return 0
	var before := hp
	hp = mini(MAX_HP, hp + hearts)
	var gained := hp - before
	if gained > 0:
		_notify()
		encounter.publish()
	return gained

func take_hit(field: Node, allow_shield := true) -> bool:
	if allow_shield and shield_absorb(field):
		return true
	hp = maxi(0, hp - 1)
	player_hit(field)
	if is_instance_valid(stage) and stage.get("face") != null:
		stage.face.trigger_hit(0.95)
	_notify()
	encounter.publish()
	return hp > 0

func radar_points(center: Vector3, max_range := 340.0) -> Array:
	var out: Array = []
	var max_sq := max_range * max_range
	if encounter.actor.visible and encounter.duty.present() and not encounter.can_rematch():
		var p := encounter.actor.global_position
		if Vector2(p.x - center.x, p.z - center.z).length_squared() <= max_sq * 2.2:
			out.append([roundi(p.x), roundi(p.z), 2])
	if rumia.actor.visible and rumia.duty.present() and not rumia.can_rematch():
		var p := rumia.actor.global_position
		if Vector2(p.x - center.x, p.z - center.z).length_squared() <= max_sq * 2.2:
			out.append([roundi(p.x), roundi(p.z), 2])
	for foe in wild.live_targets():
		var p := foe.global_position
		if Vector2(p.x - center.x, p.z - center.z).length_squared() <= max_sq:
			out.append([roundi(p.x), roundi(p.z), 1 if foe.engaged else 0])
			if out.size() >= 48:
				return out
	for target in targets:
		if not target.active(): continue
		var p := target.global_position
		if Vector2(p.x - center.x, p.z - center.z).length_squared() <= max_sq:
			out.append([roundi(p.x), roundi(p.z), 0])
			if out.size() >= 48:
				return out
	return out

func _sound(event: String) -> void:
	if stage:
		var sx: Variant = stage.get("sfx")
		if sx != null and is_instance_valid(sx):
			sx.play(event)
	if stage.api:
		stage.api.combatEvent(event,1)

func cancel() -> void:
	library_magic.reset()
	rainbow.cancel()
	held = false
	pending_shot = false
	_q_since = -1
	if mode == "laser":
		laser_cd = 7.0
	mode = "idle"
	age = 0.0
	shot_wait = 0.0
	pulse = 0.0
	fov_kick = 0.0
	_shoulder = 0.0
	_shake = 0.0
	_needs_aim = true
	if is_instance_valid(stage):
		stage.cam.h_offset = 0.0
		stage.cam.v_offset = 0.0
		stage.face.combat_strength = 0.0
		stage.pilot.rider_visual.set_combat_pose(direction,0.0,0.0)
		_sound("stop")
	_set_field(false)

func toggle_focus(force := -1) -> bool:
	if force == 0:
		focus_toggled = false
	elif force == 1:
		focus_toggled = true
	else:
		focus_toggled = not focus_toggled
	return focus_toggled

func update_focus_state(dt: float, in_combat: bool, allow_hold := true) -> bool:
	if not in_combat:
		focus_toggled = false
		focus_active = false
		focus_weight = 0.0 if dt <= 0.0 else move_toward(focus_weight, 0.0, dt * 6.5)
		return false
	var held_key := allow_hold and (Input.is_key_pressed(KEY_ALT) or Input.is_key_pressed(KEY_CTRL))
	focus_active = focus_toggled or held_key
	var target := 1.0 if focus_active else 0.0
	focus_weight = target if dt <= 0.0 else lerpf(focus_weight, target, 1.0 - exp(-dt * 12.0))
	return focus_active

func pulse_graze() -> void:
	_waist_markers.pulse_graze()
	danmaku_guide.pulse_graze()
	if is_instance_valid(stage) and stage.get("face") != null:
		stage.face.trigger_graze(0.85)
	if _graze_vfx_cd <= 0.0 and is_instance_valid(stage):
		_graze_vfx_cd = 0.085
		var pos := encounter.core() + Vector3(_rng.randf_range(-0.42, 0.42), _rng.randf_range(-0.28, 0.34), _rng.randf_range(-0.42, 0.42))
		pool.flare(pos, Pool.Flare.HIT, 0.72, 0.16)

func set_enabled(on: bool) -> void:
	if _enabled != on:
		_enabled = on
		if not on:
			cancel()
			_clear_lock()
			art.hide()
			_waist_markers.hide()
			danmaku_guide.reset()
			danmaku_overlay.sync(false, false, false, 0.0, null, 0.0)
			focus_toggled = false
			focus_active = false
			focus_weight = 0.0
		_notify()

func command(action: String) -> void:
	if action == "release":
		held = false
		return
	if not _enabled or stage.paused or stage.suspended or stage.dialogue_active or stage.overview or stage.cinematic>0 or stage.pilot.is_summoning():
		return
	if stage.get("chests") != null and stage.chests.is_locking_player() and action != "struggle":
		return
	if stage.tour_running:
		stage._set_tour(false)
	match action:
		"focus":
			toggle_focus()
			if stage.api:
				stage.api.message("✦ 低速读谱模式已" + ("开启（微移精控 · 星轨切面展开）" if focus_toggled else "关闭"))
		"focus_on":
			toggle_focus(1)
		"focus_off":
			toggle_focus(0)
		"rainbow":
			if mode != "idle" or is_frozen() or not rainbow.ready_to_cast() or not spend_skill_power(action): return
			_refresh_muzzle(0.0)
			rainbow.cast()
			peaceful = 0.
			presence = 1.0
			if is_instance_valid(stage) and stage.get("face") != null:
				stage.face.trigger_shout(1.45)
		"wind":
			if mode!="idle" or is_frozen() or not gale.ready_to_cast() or not spend_skill_power(action):return
			_refresh_muzzle(0.)
			gale.cast(muzzle.origin,direction)
			peaceful=0.
			pulse=1.
			presence=1.
			_sound("wind")
			if is_instance_valid(stage) and stage.get("face") != null:
				stage.face.trigger_shout(1.1)
			_notify()
		"moon":
			if stage.pack.moon_unlocked and stage.pack.is_skill_equipped("moon") and rumia.moon_cd<=EPS and mode=="idle" and not is_frozen() and can_pay_skill(action):
				_refresh_muzzle(0.)
				if not encounter.field.moonshot(muzzle.origin,direction):return
				spend_skill_power(action)
				rumia.moon_cd=4.
				peaceful=0.
				pulse=1.
				presence=1.
				_sound("moon")
				if is_instance_valid(stage) and stage.get("face") != null:
					stage.face.trigger_shout(0.95)
				encounter.publish()
		"ice":
			if stage.pack.ice_unlocked and stage.pack.is_skill_equipped("ice") and encounter.ice_cd <= EPS and mode=="idle" and not is_frozen() and can_pay_skill(action):
				_refresh_muzzle(0.)
				if not encounter.field.volley(muzzle.origin,direction,muzzle.basis.y):return
				spend_skill_power(action)
				encounter.ice_cd = 3.5
				peaceful = 0.
				pulse = 1.
				presence = 1.
				_sound("ice")
				if is_instance_valid(stage) and stage.get("face") != null:
					stage.face.trigger_shout(0.95)
				encounter.publish()
		"press":
			if not held:
				pending_shot = true
			held = true
		"laser":
			if not stage.pack.is_skill_equipped("laser"):
				return
			if mode == "laser":
				_end_spell()
			elif mode == "idle" and laser_cd <= EPS and not is_frozen() and spend_skill_power(action):
				_start("laser")
		"spark":
			if not stage.pack.is_skill_equipped("spark"):
				return
			if spark_cd <= EPS and mode in ["idle","laser"] and not is_frozen() and spend_skill_power(action):
				if mode == "laser":
					_end_spell()
				spark_cd = 4.0
				_sound("spell_declare")
				_start("charge")
				if is_instance_valid(stage) and stage.get("face") != null:
					stage.face.trigger_shout(2.15)
				if stage.api:
					stage.api.spellCutin("marisa", "恋符「极限火花」")
		"autolock":
			toggle_lock()
		"switch_lock":
			if auto_lock and _lock_ids.size() > 1:
				_pinned_id = _lock_ids[_lock_index() % _lock_ids.size()]
				_needs_aim = true
				_update_lock_target()
		"autofire":
			auto_fire = not auto_fire
			if stage.api:
				stage.api.message("自动射击已" + ("开启" if auto_fire else "关闭"))
		"struggle":
			if stage and stage.get("chests") != null and stage.chests.is_mimic_trapped():
				stage.chests.struggle_mimic()
			else:
				struggle_freeze()
		"potion":
			for pid: int in [Inventory.POTION_METEOR, Inventory.POTION_THUNDER, Inventory.POTION_FROSTBOMB, Inventory.POTION_STARBOMB]:
				if stage.pack.amounts[pid] > 0 and stage.pack.take_one(pid):
					throw_attack_potion(pid)
					stage._sync_journal()
					break
		"heal":
			if hp < MAX_HP and spend_skill_power(action):
				heal_player(1)
				pool.burst(stage.pilot.rider_visual.waist_position(), false, true)
				pool.flare(stage.pilot.rider_visual.waist_position(), Pool.Flare.CANCEL, 3.6, 0.45)
				_sound("heal")
				if stage.api:
					stage.api.message("星光治愈 · 消耗 %d P，生命恢复至 %d/%d" % [HEAL_COST, hp, MAX_HP])
			elif stage.api:
				stage.api.message("生命已满" if hp >= MAX_HP else "灵力不足（回复魔法需要 %d P）" % HEAL_COST)
	_notify()

func _start(next: String) -> void:
	mode = next
	age = 0.0
	_damage_clock = 0.0
	peaceful = 0.0
	presence = 1.0
	_needs_aim = true
	_sound(next)

func _end_spell() -> void:
	if mode == "laser":
		laser_cd = 7.0
	mode = "idle"
	age = 0.0
	_set_field(false)
	_sound("stop")

func native_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not stage.mobile:
		if event.button_index == MOUSE_BUTTON_LEFT:
			command("press" if event.pressed else "release")
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			command("laser")
	if event is InputEventKey and not event.echo:
		if is_frozen() and event.pressed:
			struggle_freeze()
			return
		if event.keycode == KEY_T and event.pressed: command("autofire")
		if event.keycode == KEY_O and event.pressed: command("focus")
		if event.keycode == KEY_N and event.pressed: command("rainbow")
		if event.keycode == KEY_X and event.pressed and not event.echo: command("wind")
		if event.keycode == KEY_G and event.pressed: command("moon")
		if event.keycode == KEY_F and event.pressed: command("ice")
		if event.keycode == KEY_H and event.pressed: command("heal")
		if event.keycode == KEY_Z and event.pressed and not event.echo: command("potion")
		if event.keycode == KEY_E and event.pressed and stage.selected.is_empty():
			command("laser")
		if event.keycode == KEY_Q:
			if event.pressed:
				_q_since = Time.get_ticks_msec()
			elif _q_since >= 0:
				if Time.get_ticks_msec()-_q_since < 220:
					command("spark")
				_q_since = -1

func prepare_pose() -> void:
	var cast := _enabled and (mode != "idle" or held or pending_shot or rainbow.casting or peaceful < 0.38)
	var forward: Vector3 = -stage.cam.global_basis.z
	if rainbow.casting and mode == "idle":
		forward = forward.rotated(stage.cam.global_basis.y, rainbow.sweep())
	stage.pilot.rider_visual.set_combat_pose(forward,1.0 if cast else 0.0,1.0 if mode in ["charge","spark"] else 0.0)
	stage.face.combat_strength = 0.92 if mode != "idle" else (0.38 if cast else 0.0)

func _available(boss: Node) -> bool:
	return boss.active and (boss==encounter or boss.is_targetable())

func current_boss() -> Node:
	if stage and stage.meiling_story.fight.active: return stage.meiling_story.fight
	if stage and stage.aya_story.fight.active: return stage.aya_story.fight
	return rumia if rumia.active else encounter

## Meiling's animated root is at her feet, unlike existing floating targets.
func target_point(actor: Node3D) -> Vector3:
	if stage and stage.meiling_story.fight.active and actor == stage.meiling_story.fight.actor:
		return stage.meiling_story.fight.core()
	return actor.global_position

func boss_hit_radius(boss: Node) -> float:
	return 0.78 if boss == stage.aya_story.fight or boss == stage.meiling_story.fight else 1.28

func ice_targets() -> Array[Node3D]:
	var live: Array[Node3D] = []
	for target in targets:
		if is_instance_valid(target) and target.active():live.append(target)
	var boss := current_boss()
	if _available(boss):
		live.append(boss.actor)
	live.append_array(wild.live_targets())
	if stage != null and stage.get("chests") != null:
		live.append_array(stage.chests.live_targets())
	return live

func _draw_mark() -> void:
	for i in 4:
		_target_mark.draw_set_transform(Vector2.ZERO,PI*.5*i)
		var edge := PackedVector2Array([Vector2(-6,14),Vector2(0,19),Vector2(6,14)])
		_target_mark.draw_polyline(edge,Color("#0d1422bc"),4.,true)
		_target_mark.draw_polyline(edge,Color("#ffdc80"),2.,true)

func _clear_lock() -> void:
	_target_mark.hide()
	_pinned_id = 0
	_lock_ids.clear()
	locked_target = null
	locked_name = ""
	locked_velocity = Vector3.ZERO
	_fire_nearby = false
	_needs_aim = true

func toggle_lock() -> void:
	auto_lock = not auto_lock
	_clear_lock()
	var voyage := stage.get_node_or_null("/root/Voyage") if stage.is_inside_tree() else null
	if voyage: voyage.change("auto_lock",auto_lock)
	if stage.api: stage.api.message("自动锁定已" + ("开启" if auto_lock else "关闭"))

func _lock_index() -> int:
	return _lock_ids.find(locked_target.get_instance_id())+1 if is_instance_valid(locked_target) else 0

func _update_lock_target() -> void:
	_lock_ids.clear()
	_fire_nearby = false
	if not auto_lock and not auto_fire: return
	var cam: Camera3D = stage.cam
	var middle := cam.get_viewport().get_visible_rect().size * 0.5
	var from := cam.project_ray_origin(middle)
	var look := cam.project_ray_normal(middle).normalized()
	var best_score := INF
	var best_node: Node3D = null
	var best_label := ""
	var best_vel := Vector3.ZERO
	var boss := current_boss()
	var boss_live: bool = _available(boss)
	for target in ice_targets():
		if not is_instance_valid(target) or target.is_queued_for_deletion(): continue
		var pos := target_point(target)
		var rel := pos - from
		var dist := rel.length()
		if dist < 0.8 or dist > 108.0: continue
		var dir := rel / dist
		var align := look.dot(dir)
		var is_boss: bool = boss_live and target == boss.actor
		var min_align := 0.45 if is_boss else 0.72
		if align < min_align: continue
		var obstruction := terrain.solid_hit(from, pos)
		if not obstruction.is_empty() and from.distance_to(obstruction.position) + 1.2 < dist: continue
		# With tracking off we only need permission to fire. Never retain a target or lead.
		if not auto_lock:
			if is_boss or target is Target or target.get("chest_id") != null or wild.engaged_any():
				_fire_nearby = true
				break
			continue
		var id := target.get_instance_id()
		_lock_ids.append(id)
		var score := (1.0 - align) * 60.0 + dist * 0.12 - (22.0 if is_boss else 0.0)
		if id == _pinned_id: score = -INF
		if score < best_score:
			best_score = score
			best_node = target
			if is_boss:
				if boss == stage.meiling_story.fight:
					best_label = "红美铃"
				else:
					best_label = "射命丸文" if boss==stage.aya_story.fight else ("露米娅" if boss == rumia else "琪露诺")
				best_vel = boss.velocity
			elif target is Target:
				best_label = "毛玉"
				best_vel = Vector3.ZERO
			elif target.get("chest_id") != null:
				best_label = "守护妖精" if target.get("orbit_radius") != null else "阴阳靶"
				best_vel = target.velocity if target.get("velocity") != null else Vector3.ZERO
			else:
				best_label = wild.target_name(target)
				best_vel = Vector3.ZERO
	if _pinned_id and not _lock_ids.has(_pinned_id): _pinned_id = 0
	locked_target = best_node
	locked_name = best_label
	locked_velocity = best_vel
	_target_mark.visible = _lock_ids.size() > 1 and best_node != null
	if _target_mark.visible:
		_target_mark.position = cam.unproject_position(target_point(best_node))
		_target_mark.scale = Vector2.ONE*clampf(middle.y/300.,.75,2.4)

func _aim_point() -> Vector3:
	var cam: Camera3D = stage.cam
	var middle := cam.get_viewport().get_visible_rect().size * 0.5
	var from := cam.project_ray_origin(middle)
	var look := cam.project_ray_normal(middle).normalized()
	if locked_target != null and is_instance_valid(locked_target):
		var target_pos := target_point(locked_target)
		var dist := from.distance_to(target_pos)
		# Lead moving targets (Bosses) cleanly according to star-shot speed
		var lead_time := clampf(dist / Pool.SHOT_SPEED, 0.0, 0.55)
		return target_pos + locked_velocity * lead_time
	var ahead := from + look * RANGE
	var surface_hit := terrain.solid_hit(from,ahead)
	return surface_hit.get("position",ahead)

func _frame_spell(dt: float) -> void:
	var cam: Camera3D = stage.cam
	var cast := mode == "charge" or mode == "spark"
	_shoulder = lerpf(_shoulder,1.0 if cast else 0.0,1.0-exp(-dt*8.0))
	if stage.pilot.first_person or _shoulder < 0.002 or stage.tour_running: return
	# Orbit the usual chase view just during the spell, maintaining its point of aim.
	var origin := cam.global_position
	var focus := _aim_point()
	var side := cam.global_basis.x*2.35 + Vector3.UP*0.66
	var candidate := origin + side*_shoulder
	var hit := terrain.solid_hit(origin,candidate)
	if not hit.is_empty():
		var contact: Vector3 = hit.position
		candidate = origin + origin.direction_to(candidate)*maxf(0.,origin.distance_to(contact)-0.2)
	cam.global_position = candidate
	if candidate.distance_squared_to(focus)>0.1:
		cam.look_at(focus,cam.global_basis.y)

func _refresh_muzzle(dt: float) -> void:
	var to := _aim_point()
	var palm: Vector3 = stage.pilot.rider_visual.combat_palm()
	var delta := to - palm
	var desired: Vector3 = delta.normalized() if delta.length_squared() > 0.000001 else -stage.cam.global_basis.z
	if _needs_aim or mode != "laser":
		direction = desired
	else:
		direction = direction.slerp(desired,1.0-exp(-dt*24.0)).normalized()
	_needs_aim = false
	var up := Vector3.RIGHT if absf(direction.y)>0.99 else Vector3.UP
	muzzle = Transform3D(Basis.looking_at(direction,up),palm+direction*0.115)

func trace_shot(a: Vector3,b: Vector3) -> Dictionary:
	var result := _trace_segment(a,b)
	stage.meadow_state.gust(a,result.get("position",b))
	return result

func _trace_segment(a: Vector3,b: Vector3) -> Dictionary:
	var solid := terrain.solid_hit(a,b)
	var end: Vector3 = solid.get("position",b)
	var best := 1.0
	var nearest: Target = null
	for target in targets:
		if not target.active(): continue
		var t := Trace.ellipsoid_fraction(a,end-a,target.global_position,Vector3.ONE / 0.62)
		if t < best:
			best = t
			nearest = target
	var foe := wild.trace(a,end-a,best)
	if not foe.is_empty():
		best = foe.t
		nearest = null
	var chest_hit: Dictionary = stage.chests.trace(a, end - a, best) if (stage != null and stage.get("chests") != null) else {}
	if not chest_hit.is_empty():
		best = chest_hit.t
		nearest = null
		foe = {}
	var boss := current_boss()
	if _available(boss):
		var t := Trace.ellipsoid_fraction(a,end-a,target_point(boss.actor),Vector3.ONE / boss_hit_radius(boss))
		if t < best:return {"position":a.lerp(end,t),"water":false,"boss":true}
	if not chest_hit.is_empty():
		return {"position":a.lerp(end,best),"water":false,"chest_target":chest_hit.chest_target}
	if not foe.is_empty():
		return {"position":a.lerp(end,best),"water":false,"wild":foe.foe}
	if nearest != null:
		return {"position":a.lerp(end,best),"water":false,"target":nearest}
	return solid

## Hit feedback ------------------------------------------------------------
func shake(strength: float, decay: float = 6.0) -> void:
	if strength > _shake:
		_shake = strength
		_shake_decay = decay

func _boss_flash(actor: Node, level: float) -> void:
	if DisplayServer.get_name() == "headless": return
	if actor != _flash_actor:
		_set_overlay(_flash_actor, null)
		_flash_actor = actor
	_flash_level = maxf(_flash_level, level)
	_set_overlay(actor, _flash_material)

func _set_overlay(actor: Node, material: Material) -> void:
	if actor == null or not is_instance_valid(actor):
		return
	if not _flash_meshes.has(actor):
		var found: Array[GeometryInstance3D] = []
		for node in actor.find_children("*", "MeshInstance3D", true, false):
			found.append(node)
		_flash_meshes[actor] = found
	for mesh: GeometryInstance3D in _flash_meshes[actor]:
		if is_instance_valid(mesh):
			mesh.material_overlay = material

func _impact_flare(at: Vector3, big: bool = false) -> void:
	pool.flare(at, Pool.Flare.HIT, 0.85 if big else 0.55, 0.16 if big else 0.12)

## Called by a boss right before its patterns reset at a phase change or defeat.
func spell_break(at: Vector3, field: Node, final: bool) -> void:
	var spots := PackedVector3Array()
	var enemy = field.enemy
	var step := maxi(1, enemy.count / 260)
	for i in range(0, enemy.count, step):
		spots.append(enemy.positions[i])
	pool.cancel_points(spots)
	pool.flare(at, Pool.Flare.BREAK, 7.0 if final else 4.8, 0.9 if final else 0.7)
	pool.flare(at, Pool.Flare.CANCEL, 16.0, 0.75)
	shake(0.16 if final else 0.10, 4.0)
	_boss_flash(current_boss().actor, 1.0)
	if stage.api:
		stage.api.combatEvent("break" if not final else "defeat", 1)

## Marisa was struck by an enemy bullet or beam.
func player_hit(field: Node) -> void:
	var at := encounter.core()
	field.request_cancel(at, 11.0)
	pool.flare(at, Pool.Flare.PLAYER_HIT, 3.4, 0.55)
	pool.flare(at, Pool.Flare.HIT, 1.3, 0.2)
	shake(0.22, 3.2)
	if stage.api:
		stage.api.combatEvent("pichuun", 1)

func _hit(impact: Dictionary, damage: int) -> void:
	if impact.get("boss",false):
		var boss:=current_boss()
		if _available(boss) and boss.prep<=0.:
			var at: Vector3 = impact.get("position", target_point(boss.actor) + Vector3(_rng.randf_range(-.45,.45),_rng.randf_range(-.2,.6),_rng.randf_range(-.45,.45)))
			if impact.has("position") or _flare_wait <= 0.0:
				_impact_flare(at, damage >= 12)
				_flare_wait = 0.07
			_boss_flash(boss.actor, 0.55 if damage < 12 else 0.85)
			boss.damage(damage)
			add_power(0.70 * minf(damage, 8.0) / 7.0)
			peaceful = 0.
			if boss.active:
				var max_v: float = float(boss.hud_max_hp()) if boss.has_method("hud_max_hp") else (float(boss.max_hp()) if boss.has_method("max_hp") else 0.0)
				var cur_v: float = float(boss.hud_hp()) if boss.has_method("hud_hp") else float(boss.get("hp"))
				_sound("hit_low" if (max_v > 0.0 and cur_v / max_v <= 0.28) else "hit")
		return
	var foe: Node3D = impact.get("wild")
	if foe != null:
		if not foe.live(): return
		add_power(0.70 * minf(damage, 8.0) / 7.0)
		peaceful = 0.0
		_impact_flare(impact.get("position", foe.global_position), damage >= 12)
		if not wild.damage(foe, damage): _sound("hit")
		return
	var ct: Node3D = impact.get("chest_target")
	if ct != null and is_instance_valid(ct):
		add_power(0.65)
		peaceful = 0.0
		_impact_flare(impact.get("position", ct.global_position), damage >= 12)
		if stage != null and stage.get("chests") != null and not stage.chests.damage(ct, damage):
			_sound("hit")
		return
	var target := impact.get("target") as Target
	if target == null or not target.active(): return
	add_power(0.70 * minf(damage, 8.0) / 7.0)
	peaceful = 0.0
	_impact_flare(impact.get("position", target.global_position), damage >= 12)
	if target.hit(damage):
		_sound("retreat")
		pool.drops(target.global_position,_rng.randi_range(3,5))
		pool.burst(target.global_position,false,true)
		pool.flare(target.global_position, Pool.Flare.BREAK, 1.6, 0.4)
		shake(0.045, 9.0)
	else:
		_sound("hit")

## P gained per graze, raised by the shrine's daily fortune.
func graze_gain() -> float:
	return SkillPower.graze_gain(wild.buffs.graze_scale())

## Lets a boss consult the star shield before taking a life. True when the hit was absorbed.
func shield_absorb(field: Node) -> bool:
	return wild.absorb_boss_hit(field)

## Tonics from the alchemy table: P regeneration, or health restoration plus a one-hit shield.
func use_tonic(item: int) -> void:
	if item == Inventory.STAR_TONIC:
		wild.buffs.start_regen()
	elif item == Inventory.SUNSHADE_TONIC:
		heal_player(2)
		wild.buffs.start_shield()
	pool.burst(stage.pilot.rider_visual.waist_position(), false, true)

func _pickup() -> void:
	add_power(6.0)
	_sound("pickup")

func _shoot() -> void:
	pulse = 1.0
	peaceful = 0.0
	presence = 1.0
	pool.fire(muzzle.origin,direction,0)
	# Classic Touhou Marisa focused shot: tightens 3/5-way spread onto boss core!
	var spread_step := lerpf(.055, .022, focus_weight)
	for lane in range(1, 3 if basic_shot_count() == 5 else 2):
		var angle := spread_step * lane
		pool.fire(muzzle.origin,direction.rotated(muzzle.basis.y,angle),lane*2-1)
		pool.fire(muzzle.origin,direction.rotated(muzzle.basis.y,-angle),lane*2)
	_sound("shoot")

func _beam_tick(dt: float) -> void:
	var hit := terrain.solid_hit(muzzle.origin,muzzle.origin+direction*RANGE)
	beam_end = hit.get("position",muzzle.origin+direction*RANGE)
	var spark := mode == "spark"
	_damage_clock -= dt
	while _damage_clock <= -EPS:
		_damage_clock += 0.10
		var inv := Vector3.ONE/(2.55 if spark else 0.78)
		var boss:=current_boss()
		if _available(boss) and Trace.ellipsoid_fraction(muzzle.origin,beam_end-muzzle.origin,target_point(boss.actor),Vector3.ONE/(2.6 if spark else 1.0))<=1.:
			_hit({"boss":true},8 if spark else 3)
		for target in targets:
			if target.active() and Trace.ellipsoid_fraction(muzzle.origin,beam_end-muzzle.origin,target.global_position,inv)<=1.0:
				_hit({"target":target},12 if spark else 4)
				pool.burst(target.global_position,false)
		for foe in wild.live_targets():
			var reach: float = (2.55 if spark else 0.78) + foe.hit_radius * .5
			if Trace.ellipsoid_fraction(muzzle.origin,beam_end-muzzle.origin,foe.global_position,Vector3.ONE/reach)<=1.0:
				_hit({"wild":foe},12 if spark else 4)
				pool.burst(foe.global_position,false)
		if stage != null and stage.get("chests") != null:
			for ct in stage.chests.live_targets():
				if Trace.ellipsoid_fraction(muzzle.origin, beam_end - muzzle.origin, ct.global_position, Vector3.ONE / (2.55 if spark else 0.85)) <= 1.0:
					_hit({"chest_target": ct}, 12 if spark else 4)
					pool.burst(ct.global_position, false)
		if not hit.is_empty():
			pool.burst(beam_end,hit.water,spark)
			if hit.water: _sound("water")
	if spark:
		_set_field(true)
		if stage.pilot.mounted:
			var pos: Vector3 = stage.pilot.global_position
			var recoil := -direction * (1.35 + 0.32*sin(age*12.0)) * dt
			var dest := pos + recoil
			var floor_y: float = stage._land_floor(dest) if stage.pilot.swim.active else terrain.surface(dest)
			dest.y = maxf(dest.y, floor_y + stage.MODEL_CLEARANCE)
			var xz := Vector2(dest.x,dest.z)
			if Rect2(stage.geo.MIN_BOUND,stage.geo.MAX_BOUND-stage.geo.MIN_BOUND).has_point(xz) and not stage._solid_scenery(dest):
				stage.pilot.global_position = dest
				stage.limit_rider_motion(pos)
				stage.cam.global_position += stage.pilot.global_position-pos

func _set_field(active: bool) -> void:
	if active:
		wind_strength = (.89+.11*sin(age*27.))*smoothstep(0.,.12,age+.03)*(1.-smoothstep(2.95,3.2,age))
		RenderingServer.global_shader_parameter_set("spark_wind_dir",-direction.normalized())
		RenderingServer.global_shader_parameter_set("spark_wind_strength",wind_strength)
		stage.pilot.rider_visual.spark_gust = wind_strength
		RenderingServer.global_shader_parameter_set("genso_spell_start",muzzle.origin)
		RenderingServer.global_shader_parameter_set("genso_spell_end",beam_end)
		RenderingServer.global_shader_parameter_set("genso_spell_power",1.0)
	elif _field_live:
		wind_strength = 0.
		RenderingServer.global_shader_parameter_set("spark_wind_strength",0.)
		if is_instance_valid(stage) and is_instance_valid(stage.pilot.rider_visual):
			stage.pilot.rider_visual.spark_gust = 0.
		RenderingServer.global_shader_parameter_set("genso_spell_power",0.0)
	_field_live = active

func _active_guide_beams() -> Array:
	var beams: Array = []
	if encounter.active and encounter.freeze_ray_age >= 0.0:
		var hot := encounter.freeze_ray_age >= 0.85
		beams.append({
			"origin": encounter.actor.position + Vector3(0.0, 0.15, 0.0),
			"dir": encounter.freeze_ray_dir,
			"length": 76.0,
			"radius": 0.58 if hot else 0.24,
			"color": Color(0.45, 0.94, 1.0),
			"hot": hot,
		})
	if rumia.active and rumia.phase == 2:
		var t: float = rumia.patterns.ray_time()
		var hot := t >= rumia.patterns.RAY_APPEAR
		for beam_node: MeshInstance3D in rumia.patterns.beams:
			if not beam_node.visible: continue
			var b_dir := beam_node.basis.y.normalized()
			var b_origin := beam_node.position - b_dir * 41.5
			beams.append({
				"origin": b_origin,
				"dir": b_dir,
				"length": 83.0,
				"radius": 0.72 if hot else 0.24,
				"color": Color(0.95, 0.86, 1.0),
				"hot": hot,
			})
	return beams

func advance(dt: float) -> void:
	_graze_vfx_cd = maxf(0.0, _graze_vfx_cd - dt)
	library_magic.advance(dt)
	rumia.field.nearby_fire = false
	encounter.field.nearby_fire = false
	rumia.step(dt)
	encounter.step(dt)
	wild.step(dt)
	gale.advance(dt)
	var boss := current_boss()
	var wild_fight := wild.engaged_any() or wild.field.enemy.count > 0
	var battle_on: bool = bool(boss.active) or wild_fight
	var focus_now := update_focus_state(dt, battle_on and _enabled, not stage.mobile)
	stage.pilot.focus_weight = focus_weight
	# Soft automatic boss-facing assist while holding/toggling Focus so the boss & dodging plane stay centered.
	if focus_now and boss.active and not stage.drag and not stage.pilot.first_person and _available(boss):
		var to_boss: Vector3 = target_point(boss.actor) - (stage.pilot.position as Vector3)
		var flat := Vector2(to_boss.x, to_boss.z)
		if flat.length_squared() > 2.25:
			var target_yaw := atan2(-flat.x, -flat.y)
			stage.pilot.yaw = lerp_angle(stage.pilot.yaw, target_yaw, 1.0 - exp(-dt * 3.4))
	var core_pos := encounter.core()
	var sources: Array = []
	if boss.active:
		sources.append(boss.field)
	if wild.field.enemy.count > 0:
		sources.append(wild.field)
	var threat_origin: Vector3 = core_pos - (stage.cam.global_basis.z as Vector3) * 16.0
	if boss.active:
		threat_origin = target_point(boss.actor)
	elif locked_target != null and is_instance_valid(locked_target):
		threat_origin = target_point(locked_target)
	var always_show_plane: bool = bool(boss.active) or focus_now
	danmaku_guide.update_guide(stage.cam, core_pos, threat_origin, stage.pilot.mounted, focus_weight, battle_on and _enabled, dt, sources, _active_guide_beams(), always_show_plane)
	var show_markers: bool = always_show_plane or danmaku_guide.reticle_count > 0
	_waist_markers.update_marker(stage.cam, core_pos, show_markers, boss.field.nearby_fire or wild.field.nearby_fire, dt, focus_weight)
	var overlay_on: bool = battle_on and _enabled and not stage.dialogue_active and not stage.overview and stage.cinematic <= 0.0
	danmaku_overlay.sync(overlay_on, not stage.paused and not stage.suspended, focus_now, focus_weight, danmaku_guide, dt)
	for target in targets:
		target.advance(dt)
	if not _enabled: return
	freeze_grace = maxf(0.0, freeze_grace - dt)
	if freeze_left > 0.0:
		freeze_left = maxf(0.0, freeze_left - dt)
		_ice_cage_shake = move_toward(_ice_cage_shake, 0.0, dt * 6.0)
		_ice_cage.visible = freeze_left > 0.0
		if _ice_cage.visible:
			var jitter := Vector3(sin(Time.get_ticks_msec() * 0.08), 0.0, cos(Time.get_ticks_msec() * 0.09)) * (0.07 * _ice_cage_shake)
			_ice_cage.global_position = stage.pilot.global_position + Vector3(0.0, 0.92, 0.0) + jitter
			_ice_cage.rotation.y += dt * 0.6
		elif freeze_grace <= 0.0:
			freeze_grace = 0.85
			pool.burst(encounter.core(), true, true)
			_sound("shatter")
	else:
		_ice_cage.hide()
	_update_lock_target()
	var chest_locked: bool = stage != null and stage.get("chests") != null and stage.chests.is_locking_player()
	var fire_ready: bool = _fire_nearby if not auto_lock else (is_instance_valid(locked_target) and (bool(boss.active) or wild.engaged_any() or locked_name in ["毛玉","守护妖精","阴阳靶"]))
	var auto_shooting: bool = not chest_locked and auto_fire and not is_frozen() and fire_ready
	pulse = move_toward(pulse,0.0,dt*7.5)
	# Clear previous camera shake before deriving the next frame's centre ray.
	stage.cam.h_offset = 0.0
	stage.cam.v_offset = 0.0
	_frame_spell(dt)
	var drawing: bool = not chest_locked and (mode != "idle" or pending_shot or held or auto_shooting or rainbow.casting)
	if drawing:
		_refresh_muzzle(dt)
		beam_end = muzzle.origin + direction * RANGE
	elif presence > 0.002:
		muzzle.origin = stage.pilot.rider_visual.combat_palm() + direction * 0.115
		beam_end = muzzle.origin + direction * RANGE
	if chest_locked and rainbow.casting: rainbow.cancel()
	rainbow.advance(dt)
	if not _enabled: return
	var remaining := dt
	while remaining > EPS:
		var duration := 5.0 if mode == "laser" else (0.8 if mode == "charge" else 3.2)
		var segment := remaining if mode=="idle" else minf(remaining,maxf(0.,duration-age))
		spark_cd = maxf(0.,spark_cd-segment)
		laser_cd = maxf(0.,laser_cd-segment)
		if mode == "idle":
			if not chest_locked and (held or pending_shot or auto_shooting) and not is_frozen():
				var next_shot := shot_wait
				while next_shot < segment + EPS:
					_shoot()
					next_shot += RATE
					pending_shot = false
					if not held and not auto_shooting: break
				shot_wait = maxf(0.0, next_shot-segment)
			else:
				shot_wait = maxf(0.0,shot_wait-segment)
			var prior := peaceful
			peaceful += segment
			add_power(1.5*(maxf(0.,peaceful-5.)-maxf(0.,prior-5.)))
		else:
			peaceful = 0.0
			if mode != "charge": _beam_tick(segment)
			age += segment
		remaining -= segment
		if mode != "idle" and age >= duration-EPS:
			if mode == "charge":
				_start("spark")
			else:
				_end_spell()
	var regen := wild.buffs.regen_rate()
	if regen > 0.0:
		add_power(regen * dt)
	presence = move_toward(presence,1.0 if peaceful <= 5.0 else 0.0,dt*3.6)
	if presence>0.002 or art.visible or mode!="idle":
		var art_frame := muzzle
		if rainbow.casting and mode == "idle":
			art_frame.basis *= Basis(Vector3.UP, rainbow.sweep())
		art.update_visuals(art_frame,beam_end,mode,age,presence,pulse,dt)
	_flare_wait -= dt
	if _flash_level > 0.0:
		_flash_level = maxf(0.0, _flash_level - dt * 9.0)
		_flash_material.set_shader_parameter("amount", _flash_level)
		if _flash_level <= 0.0:
			_set_overlay(_flash_actor, null)
	fov_kick = 8.0 if mode=="spark" else 0.0
	if mode=="spark":
		var envelope := smoothstep(0.0,0.12,age)*(1.-smoothstep(2.94,3.2,age))
		stage.cam.h_offset = 0.044*sin(age*44.0)*envelope
		stage.cam.v_offset = 0.029*sin(age*37.0+0.7)*envelope
	if _shake > 0.0005:
		_shake_clock += dt
		_shake = _shake * exp(-_shake_decay * dt)
		stage.cam.h_offset += _shake * sin(_shake_clock * 61.0) * (0.6 + 0.4 * sin(_shake_clock * 13.0))
		stage.cam.v_offset += _shake * 0.8 * sin(_shake_clock * 53.0 + 1.3)
	pool.advance(dt,stage.pilot.global_position+Vector3.UP*0.78,trace_shot,_hit,_pickup,terrain.surface)
	_step_potions(dt)
	_hud_clock -= dt
	if _hud_clock<=0.0:
		_hud_clock = 0.08
		_notify()


## Throws an original attack potion flask brewed from chest treasures.
func throw_attack_potion(item: int) -> void:
	_refresh_muzzle(0.0)
	var flask := MeshInstance3D.new()
	flask.mesh = _potion_mesh
	var tints := {
		Inventory.POTION_STARBOMB: Color("#ff8844"),
		Inventory.POTION_FROSTBOMB: Color("#66e3ff"),
		Inventory.POTION_THUNDER: Color("#ffe855"),
		Inventory.POTION_METEOR: Color("#ff68d8"),
	}
	var c: Color = tints.get(item, Color("#ffaa44"))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = c
	mat.emission_enabled = true
	mat.emission = c
	mat.emission_energy_multiplier = 2.0
	flask.material_override = mat
	flask.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flask.position = muzzle.origin
	add_child(flask)
	_potions.append({
		"item": item,
		"node": flask,
		"pos": muzzle.origin,
		"vel": direction * 34.0 + Vector3.UP * 5.2,
		"age": 0.0,
		"color": c,
	})
	_sound("potion")
	if stage.api:
		stage.api.message("✦ 投出魔药 · %s！" % Inventory.ITEMS[item])

func _step_potions(dt: float) -> void:
	for i in range(_potions.size() - 1, -1, -1):
		var p: Dictionary = _potions[i]
		p.age += dt
		if locked_target != null and is_instance_valid(locked_target):
			var to_t := (target_point(locked_target) - (p.pos as Vector3)).normalized()
			p.vel = (p.vel as Vector3).lerp(to_t * 36.0, 1.0 - exp(-dt * 4.5))
		else:
			p.vel += Vector3(0.0, -13.5 * dt, 0.0)
		var next_pos: Vector3 = p.pos + p.vel * dt
		var floor_y: float = terrain.surface(next_pos)
		var explode := float(p.age) >= 1.35 or next_pos.y <= floor_y + 0.25
		if not explode:
			for t in ice_targets():
				if is_instance_valid(t) and target_point(t).distance_squared_to(next_pos) <= 2.4 * 2.4:
					explode = true
					break
		p.pos = next_pos
		if is_instance_valid(p.node):
			p.node.position = next_pos
			p.node.rotation += Vector3(dt * 8.0, dt * 6.0, 0.0)
		if explode:
			var at := Vector3(next_pos.x, maxf(next_pos.y, floor_y + 0.35), next_pos.z)
			_detonate_potion(int(p.item), at)
			if is_instance_valid(p.node):
				p.node.queue_free()
			_potions.remove_at(i)

	for i in range(_delayed_meteors.size() - 1, -1, -1):
		var m: Dictionary = _delayed_meteors[i]
		m.wait -= dt
		if float(m.wait) <= 0.0:
			_apply_aoe_damage(m.pos, 14.0, 60)
			_clear_bullets_in_radius(m.pos, 15.0)
			pool.burst(m.pos, false, true)
			pool.flare(m.pos, Pool.Flare.BREAK, 8.5, 0.65)
			shake(0.18, 4.5)
			_sound("break")
			_delayed_meteors.remove_at(i)

	for i in range(_potion_arcs.size() - 1, -1, -1):
		var a: Dictionary = _potion_arcs[i]
		a.age += dt
		if float(a.age) >= 0.32:
			if is_instance_valid(a.node):
				a.node.queue_free()
			_potion_arcs.remove_at(i)

func _detonate_potion(item: int, at: Vector3) -> void:
	pool.burst(at, item == Inventory.POTION_FROSTBOMB, true)
	match item:
		Inventory.POTION_STARBOMB:
			_apply_aoe_damage(at, 10.5, 65)
			pool.flare(at, Pool.Flare.BREAK, 7.2, 0.55)
			shake(0.18, 5.0)
			_sound("break")
		Inventory.POTION_FROSTBOMB:
			_apply_aoe_damage(at, 11.5, 55)
			_clear_bullets_in_radius(at, 12.0)
			wild.calm = maxf(wild.calm, 4.0)
			pool.flare(at, Pool.Flare.CANCEL, 11.0, 0.65)
			shake(0.16, 5.5)
			_sound("ice")
			if stage.api: stage.api.message("❄ 极寒冰爆清散周边弹幕并冻慑妖精 4 秒！")
		Inventory.POTION_THUNDER:
			var candidates := ice_targets()
			var picked: Array[Node3D] = []
			for _k in 4:
				var best_d := 16.0 * 16.0
				var best_n: Node3D = null
				var origin := at if picked.is_empty() else target_point(picked[-1])
				for t in candidates:
					if t in picked or not is_instance_valid(t): continue
					var d2 := target_point(t).distance_squared_to(origin)
					if d2 <= best_d:
						best_d = d2
						best_n = t
				if best_n == null:
					break
				_spawn_lightning_arc(origin, target_point(best_n))
				picked.append(best_n)
				_damage_node_directly(best_n, 75)
			add_power(15.0)
			pool.flare(at, Pool.Flare.BREAK, 5.8, 0.45)
			shake(0.16, 6.0)
			_sound("shatter")
		Inventory.POTION_METEOR:
			_apply_aoe_damage(at, 14.0, 60)
			_clear_bullets_in_radius(at, 15.0)
			add_power(30.0)
			pool.flare(at, Pool.Flare.BREAK, 9.5, 0.7)
			shake(0.22, 4.0)
			_sound("spark")
			_delayed_meteors.append({"pos": at + Vector3(1.8, 0.3, -1.2), "wait": 0.18})
			_delayed_meteors.append({"pos": at + Vector3(-1.8, 0.4, 1.4), "wait": 0.36})

func _apply_aoe_damage(center: Vector3, radius: float, dmg: int) -> void:
	var r2 := radius * radius
	for t in ice_targets():
		if not is_instance_valid(t): continue
		if target_point(t).distance_squared_to(center) <= r2:
			_damage_node_directly(t, dmg)

func _damage_node_directly(node: Node3D, dmg: int) -> void:
	var boss := current_boss()
	if _available(boss) and node == boss.actor:
		_hit({"boss": true, "position": target_point(node)}, mini(dmg, 48))
	elif node is Target:
		_hit({"target": node, "position": node.global_position}, dmg)
	elif node.get("chest_id") != null:
		_hit({"chest_target": node, "position": node.global_position}, dmg)
	else:
		_hit({"wild": node, "position": node.global_position}, dmg)

func _clear_bullets_in_radius(center: Vector3, radius: float) -> void:
	encounter.field.request_cancel(center, radius)
	rumia.field.request_cancel(center, radius)
	wild.field.request_cancel(center, radius)
	if stage.meiling_story.fight.active: stage.meiling_story.fight.field.request_cancel(center, radius)

func _spawn_lightning_arc(a: Vector3, b: Vector3) -> void:
	var delta := b - a
	var dist := delta.length()
	if dist < 0.05:
		return
	var beam := MeshInstance3D.new()
	beam.mesh = _arc_mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(0.95, 0.92, 0.35, 0.92)
	mat.emission_enabled = true
	mat.emission = Color("#ffe855")
	mat.emission_energy_multiplier = 2.4
	beam.material_override = mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mid := (a + b) * 0.5
	var dir := delta / dist
	var up := dir
	var side := Vector3.RIGHT if absf(up.y) > 0.9 else Vector3.UP
	var x := up.cross(side).normalized()
	var z := x.cross(up).normalized()
	beam.global_transform = Transform3D(Basis(x, up, z).scaled(Vector3(1.0, dist, 1.0)), mid)
	add_child(beam)
	_potion_arcs.append({"node": beam, "age": 0.0})
