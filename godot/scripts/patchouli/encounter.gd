extends Node
## Parent: the library room_root in its own isolated World3D. This node does not
## run a second simulation clock. Its owner decides when input/physics is live.
const Battle = preload("res://scripts/patchouli/elemental.gd")
const Sheet = preload("res://scripts/patchouli/sheet.gd")
const ACTOR := "res://boss/patchouli/controller.gd"
const INTRO := [
	["魔理莎 · 无语","这么大反应干嘛……"],
	["帕秋莉 · 生气","居然还问我干嘛？！这应是我问你的话！"],
	["魔理莎 · 开心","我只是来拿几本书！"],
	["帕秋莉 · 生气","居然说拿，不应该是借嘛！"],
	["魔理莎 · 开心","呜哇说习惯了，对不起嘛"],
	["帕秋莉","笨蛋！黑白耗子接招吧！！"]
]
const VICTORY := [
	["帕秋莉","……"],
	["魔理莎 · 不好意思","对不起嘛，这是为了调查异变……下次来陪你去炼药。"],
	["帕秋莉","……切，自己拿吧。"]
]
const CHAT := [
	["魔理莎","窗户都关得好好的，你怎么知道外面下雨了？","帕秋莉","第三排那本水符目录又在自己翻页了。"],
	["魔理莎","我把上次那本书的折角抚平了！","帕秋莉","……下次，直接拿我桌上的书签。"],
	["魔理莎","这本炼药笔记的最后一页，怎么是空的？","帕秋莉","留给你写实验结果。记得用铅笔。"],
	["魔理莎","你是怎么记住每一本书的位置的？","帕秋莉","我只记得哪里少了一本。你猜通常是谁拿的？"],
	["魔理莎","今天陪你炼药，先从哪一锅开始？","帕秋莉","那个茶壶。先泡茶，再把你的袖口卷起来。"]
]
const KEYS := {KEY_Q:"spark", KEY_H:"heal", KEY_N:"rainbow", KEY_F:"ice", KEY_X:"wind", KEY_G:"moon", KEY_Z:"potion", KEY_K:"book", KEY_U:"cycle", KEY_T:"autofire", KEY_O:"focus"}
const WaistMarkers = preload("res://scripts/combat/waist_markers.gd")
const DanmakuGuide = preload("res://scripts/combat/danmaku_guide.gd")
const DanmakuOverlay = preload("res://scripts/combat/danmaku_overlay.gd")
var stage: Node
var walker: CharacterBody3D
var cam: Camera3D
var visit: CanvasLayer
var pack: RefCounted
var user: Node
var center := Vector3.ZERO
var actor: Node3D
var actor_base := Node3D.new()
var body := StaticBody3D.new()
var ui_layer := CanvasLayer.new()
var hud := Sheet.new()
var battle := Battle.new()
var waist_markers := WaistMarkers.new()
var danmaku_guide := DanmakuGuide.new()
var danmaku_overlay := DanmakuOverlay.new()
var state := "reading"
var trigger := ""
var story: Array = []
var line := 0
var panel := 0
var page := 0
var choice := -1
var reaction := 0
var held_run := 0.0
var elapsed := 0.0
var flash := 0.0
var status := ""
var status_left := 0.0
var available := false
var showing := false
var swapped := false
var left_press := -1
var cast_timer := 0.0
var last_graze := 0.0
var grazes := 0
var hurt := 0.0
var old_position := Vector3.ZERO
var old_rotation := Vector3.ZERO
var bound_ui := false
var button_key := "rainbow"
var seated := true
var tier := 0
var use_day := 0
var activity := false
var rising := false

func setup(world: Node, player: CharacterBody3D, camera: Camera3D, seat: Vector3, host: CanvasLayer) -> void:
	if not is_instance_valid(world) or world.get("pack") == null or world.get("combat") == null: return
	stage = world
	walker = player
	cam = camera
	center = seat
	visit = host
	pack = stage.pack
	user = stage.combat
	tier = 1 if stage.low or stage.mobile else 0
	actor_base.position = seat
	add_child(actor_base)
	if ResourceLoader.exists(ACTOR):
		actor = load(ACTOR).new()
		actor_base.add_child(actor)
		available = true
	_pose(true, "read_loop")
	# A solid core prevents the player walking through the chair outside combat.
	add_child(body)
	body.position = center + Vector3.UP*0.78
	var collider := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.69
	cylinder.height = 1.56
	collider.shape = cylinder
	body.add_child(collider)
	add_child(battle)
	add_child(waist_markers)
	add_child(danmaku_guide)
	battle.center = center
	battle.combat = user
	battle.aim_camera = cam
	battle.inventory = pack
	ui_layer.layer = 13
	host.add_child(ui_layer)
	ui_layer.add_child(hud)
	danmaku_overlay.layer = 12
	danmaku_overlay.toggle_callback = func(): attack("focus")
	host.add_child(danmaku_overlay)
	hud.bind(self)
	bound_ui = true
	use_day = _day()
	pack.study.reset_day(use_day)
	button_key = "rainbow" if pack.rainbow_unlocked else "laser"
	if pack.quest_flags.get("patchouli_defeated",false):
		state = "neutral"
	elif not pack.quest_flags.get("patchouli_comic", false):
		_state("comic")
	else:
		state = "reading"
	hud.queue_redraw()

var _bgm: AudioStreamPlayer

func _sync_bgm() -> void:
	if state == "fight" and is_instance_valid(stage) and stage.audio_enabled and not stage.paused and not stage.suspended and not stage.web_boss_music:
		if not is_instance_valid(_bgm):
			var p := "res://audio/patchouli_battle.ogg"
			if ResourceLoader.exists(p):
				_bgm = AudioStreamPlayer.new()
				_bgm.name = "PatchouliBgm"
				_bgm.stream = load(p)
				_bgm.volume_linear = 0.42
				add_child(_bgm)
		if is_instance_valid(_bgm) and not _bgm.playing:
			_bgm.play()
	elif is_instance_valid(_bgm) and _bgm.playing:
		_bgm.stop()

func _exit_tree() -> void:
	if is_instance_valid(_bgm):
		_bgm.stop()
	if bound_ui and is_instance_valid(ui_layer):
		ui_layer.hide()
		ui_layer.queue_free()
	if bound_ui and is_instance_valid(danmaku_overlay):
		danmaku_overlay.hide()
		danmaku_overlay.queue_free()
	if showing and is_instance_valid(stage) and stage.is_inside_tree() and stage.api:
		stage.api.photoMode(false)

func _day() -> int:
	var value: Variant = stage.get("world_day")
	return 0 if value == null else maxi(0,int(value))

func _sync() -> void:
	if stage.has_method("_sync_journal"): stage._sync_journal()

func _sound(id: String) -> void:
	if is_instance_valid(stage) and stage.audio_enabled:
		var sx: Variant = stage.get("sfx")
		if sx != null and is_instance_valid(sx):
			sx.play(id)
		if stage.api:
			stage.api.combatEvent(id, 1)

func _pose(sit: bool, clip: String) -> void:
	seated = sit
	if not available: return
	available = actor.load_pose(sit, tier)
	if available: actor.play_clip(clip, 0.0)

func _play(clip: String) -> void:
	if available: actor.play_clip(clip)

func _message(note: String) -> void:
	status = note
	status_left = 1.8

func _state(next: String) -> void:
	var old := showing
	state = next
	elapsed = 0.0
	held_run = 0.0
	left_press = -1
	showing = blocks_move()
	_sync_bgm()
	if old != showing:
		# A close-up can be between or behind the player and the reading chair.
		visit.rider.visible = not showing
		visit.drag = false
		visit.axis = Vector2.ZERO
		walker.velocity = Vector3.ZERO
		if showing:
			old_position = cam.position
			old_rotation = cam.rotation
		else:
			cam.position = old_position
			cam.rotation = old_rotation
		if stage.api: stage.api.photoMode(showing)
	if showing and state != "comic":
		cam.global_position = center + Vector3(0.32, 1.25, 1.54)
		cam.look_at(center + Vector3(0.38 if state in ["social","rematch"] else -0.08, 0.91, 0.0))
	hud.queue_redraw()

func blocks_move() -> bool:
	return state in ["comic","talk","after","social","chat","shop","rematch","lost"]

func raster_load() -> int:
	return battle.enemy.count + battle.stars.count + battle.folio.field.count if battle.live else 0

func in_battle() -> bool:
	return state in ["talk","fight","after","lost"]

func hint_text() -> String:
	if state == "neutral" and walker.position.distance_to(center) <= 3.45:
		return "与帕秋莉对话"
	return ""

func interact() -> bool:
	if not bound_ui: return false
	if state == "neutral" and not hint_text().is_empty():
		_state("social")
		return true
	if state in ["comic","talk","after","chat"]:
		select("next")
		return true
	if state == "fight":
		attack("laser")
		return true
	return blocks_move()

func _startle(kind: String, variant := -1) -> void:
	if state != "reading": return
	trigger = kind
	activity = false
	rising = false
	reaction = randi_range(0,1) if variant < 0 else variant
	var opening: String
	if kind == "near":
		opening = "蕾咪现在不能陪你玩啦……呜哇？！（从椅子上摔下去）" if reaction == 0 else "……咲夜或是笨门卫吗，我在认真看……（抬头，愣了一下）魔理莎？！（立马站起来）"
		_play("caught_near")
	else:
		opening = "什么人？！" if reaction == 0 else "谁在哪？！"
		_play("caught_noise")
	story = [["帕秋莉", opening]] + INTRO
	line = 0
	swapped = false
	_state("talk")

func _stand() -> void:
	if swapped: return
	swapped = true
	actor_base.rotation = Vector3.ZERO
	actor_base.position = center
	_pose(false, "stand_recover")

func _begin(difficulty: int) -> void:
	_stand()
	_state("fight")
	body.collision_layer = 0
	var offset := walker.position - center
	offset.y = 0.0
	if offset.length() < 5.0 or offset.length() > 12.0:
		walker.position = center + Vector3(0,0.04,9.4)
	walker.velocity = Vector3.ZERO
	visit.aim_at(center + Vector3.UP*1.63)
	grazes = 0
	battle.begin(visit.core_position(), difficulty)
	cast_timer = 0.0
	hurt = 0.0

func _restore_chair() -> void:
	actor_base.position = center
	actor_base.rotation = Vector3.ZERO
	body.collision_layer = 1
	swapped = false
	_pose(true,"read_loop")

func _resolve(result: String) -> void:
	match result:
		"phase": _sound("break")
		"win":
			_sound("defeat")
			story = VICTORY
			line = 0
			actor_base.position = center
			actor_base.rotation = Vector3.ZERO
			_play("idle")
			_state("after")
		"lost":
			_sound("pichuun")
			_state("lost")
			stage.call_deferred("_leave_mansion",false)
			stage.call_deferred("respawn_at_last_circle","生命耗尽（失去 50 P）")
			stage.call_deferred("_sync_journal")
		"hit":
			_sound("pichuun")
			hurt = 0.35
		"shield":
			_message("星光护盾挡下了一发弹幕")
			_sound("shatter")
		"graze":
			grazes += battle.enemy.grazes
			waist_markers.pulse_graze()
			danmaku_guide.pulse_graze()
			if last_graze <= 0:
				_sound("graze")
				last_graze = 0.15

func _advance_line() -> void:
	if state == "talk":
		if line == 0: _stand()
		elif line == 1: _play("idle")
	line += 1
	if line < story.size(): return
	match state:
		"talk": _begin(1)
		"after":
			pack.mark_quest_flag("patchouli_defeated")
			_restore_chair()
			_state("neutral")
			_sync()
			_message("帕秋莉开放了藏书借阅。靠近她交谈吧。")
		"chat":
			var gain: int = pack.study.chat(_day())
			_state("social")
			_message("信任 +%d" % gain if gain > 0 else ("已达到最高信任" if pack.study.tier() == 3 else "今天的信任已达上限"))
			_sync()

func select(action: String) -> void:
	if visit.stopped: return
	if action == "next":
		if state == "comic":
			panel += 1
			flash = 0.0
			if panel >= 4:
				pack.mark_quest_flag("patchouli_comic")
				_state("reading")
				_sync()
		elif state in ["talk","after","chat"]: _advance_line()
	elif state == "social":
		match action:
			"chat":
				var lines: Array = CHAT[pack.study.conversations % CHAT.size()]
				story = [[lines[0],lines[1]],[lines[2],lines[3]]]
				line = 0
				_state("chat")
			"shop":
				page = pack.study.tier() - 1
				choice = -1
				_state("shop")
			"rematch": _state("rematch")
			"leave": _state("neutral")
	elif state == "rematch":
		if action == "back": _state("social")
		elif action in ["1","2","3"]: _begin(action.to_int())
	elif state == "shop":
		if action == "back": _state("social")
		elif action.begins_with("page"):
			page = action.right(1).to_int()
			choice = -1
		elif action.begins_with("book"):
			choice = action.trim_prefix("book").to_int()
		elif action == "borrow" and choice >= 0:
			var owned: bool = pack.study.has_book(choice)
			if pack.study.borrow(pack,choice):
				_message(("已装备 · " if owned else "习得 · ") + pack.study.BOOKS[choice])
				_sync()
			else:
				_message("信任等级不足" if page >= pack.study.tier() else "赛钱不足")
	elif action == "cycle_skill":
		var candidates := ["laser"]
		for key: String in ["ice","moon","wind","rainbow"]:
			if pack.get(key + "_unlocked") == true and pack.is_skill_equipped(key): candidates.append(key)
		button_key = candidates[(candidates.find(button_key) + 1) % candidates.size()]
	elif action == "single": battle.fire_once = true
	elif action == "skill": attack(button_key)
	else: attack(action)
	if bound_ui: hud.queue_redraw()

func attack(key: String) -> bool:
	if not bound_ui: return false
	if key == "release":
		battle.firing = false
		return true
	if visit.stopped: return false
	if key == "autofire":
		if state == "fight": user.auto_fire = not user.auto_fire
		return true
	if key == "focus":
		if state == "fight":
			user.toggle_focus()
			_message("✦ 低速读谱模式已" + ("开启（微移精控 + 星轨切面）" if user.focus_toggled else "关闭"))
		return true
	if key == "cycle":
		if state == "fight" and pack.study.learned > 0:
			pack.study.cycle()
			_sound("book_cycle")
		return true
	if state == "reading":
		if key == "book" and not pack.study.has_book(pack.study.selected): return false
		if key in ["press","spark","ice","laser","rainbow","potion","wind","moon","book","shoot","attack"]:
			_startle("noise")
			return true
		return false
	if state != "fight": return false
	if key in ["press","shoot","attack"]:
		battle.fire_once = true
		battle.firing = true
	else:
		if battle.special(key):
			if key == "spark":
				_sound("spell_declare")
			_sound(key if key in ["book","heal","wind","moon","ice","rainbow","potion","laser","spark"] else "ice")
			if key == "potion": _sync()
		elif battle.prep <= 0:
			_message("请检查灵力、装备与冷却")
	return true

func handle(event: InputEvent) -> bool:
	if not bound_ui or visit.stopped: return false
	if event is InputEventKey and event.pressed and not event.echo:
		if blocks_move() and event.keycode in [KEY_SPACE,KEY_E,KEY_ENTER]: return interact()
		if event.keycode == KEY_ESCAPE and blocks_move():
			select("leave" if state=="social" else "back")
			return true
		if KEYS.has(event.keycode): return attack(KEYS[event.keycode])
		if event.keycode == KEY_SPACE and state == "fight": return attack("press")
	if event is InputEventKey and not event.pressed and event.keycode == KEY_SPACE: return attack("release")
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION: return blocks_move()
		if event.pressed:
			var action: String = hud.action_at(event.position)
			if not action.is_empty():
				select(action)
				return true
			if state in ["comic","talk","after","chat"]:
				select("next")
				return true
		if event is InputEventMouseButton and not blocks_move() and not stage.mobile:
			if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed: return attack("laser")
			if event.button_index == MOUSE_BUTTON_LEFT:
				if state == "fight": return attack("press" if event.pressed else "release")
				if event.pressed: left_press = Time.get_ticks_msec()
				elif left_press >= 0 and Time.get_ticks_msec() - left_press < 210:
					visit.drag = false
					left_press = -1
					return attack("press")
	return blocks_move()

func tick(dt: float, moving: bool, wants_run: bool) -> void:
	if not bound_ui or visit.stopped: return
	elapsed += dt
	flash = minf(1.0,flash+dt*3.2)
	status_left = maxf(0.,status_left-dt)
	last_graze = maxf(0.,last_graze-dt)
	hurt = maxf(0.,hurt-dt)
	pack.study.cooldown = maxf(0.,pack.study.cooldown-dt)
	if use_day != _day():
		use_day = _day()
		pack.study.reset_day(use_day)
	if state == "reading":
		held_run = held_run + dt if moving and wants_run else 0.0
		var d := walker.position-center
		if held_run > 2.000001: _startle("noise")
		elif d.z > 0.0 and d.z > absf(d.x)*0.48 and d.length() <= 2.65: _startle("near")
	elif state == "talk":
		if trigger == "near" and reaction == 0 and not swapped:
			var u := smoothstep(0.41,0.92,elapsed)
			actor_base.rotation.z = 0.73 * u
			actor_base.position = center + Vector3(-0.06*u,0,0)
		if not swapped and elapsed > 1.26:
			if not rising:
				rising = true
				_play("rise_prep")
			if elapsed >= 1.89: _stand()
		if swapped and elapsed > 2.55 and not activity:
			_play("idle")
			activity = true
	elif state == "fight":
		var d := walker.position - center
		d.y = 0
		if d.length() > Battle.FIELD_RADIUS:
			walker.position = center + d.limit_length(Battle.FIELD_RADIUS) + Vector3.UP * (walker.position.y-center.y)
		var core_pos: Vector3 = visit.core_position()
		var result := battle.advance(dt, core_pos)
		var pos := battle.origin
		actor_base.position = pos - Vector3.UP*0.91
		var face := walker.position - pos
		actor_base.rotation.y = atan2(face.x,face.z)
		cast_timer -= dt
		if cast_timer <= 0:
			_play("cast")
			cast_timer = 1.46
		# ScarletVisit orbits the whole boom after this soft lock and movement.
		var yaw := atan2(face.x,face.z)
		visit.look_yaw = lerp_angle(visit.look_yaw, yaw, 1.0-exp(-6.0*dt))
		_resolve(result)
		var focus_now: bool = user.update_focus_state(dt, true, false)
		waist_markers.update_marker(cam, core_pos, true, battle.enemy.count > 0, dt, user.focus_weight)
		danmaku_guide.update_guide(cam, core_pos, battle.origin, visit.mounted, user.focus_weight, true, dt, [battle.enemy])
		danmaku_overlay.sync(true, not visit.stopped, focus_now, user.focus_weight, danmaku_guide, dt)
	if state != "fight":
		user.update_focus_state(dt, false, false)
		waist_markers.update_marker(cam, visit.core_position(), false, false, dt, 0.0)
		danmaku_guide.reset()
		danmaku_overlay.sync(false, false, false, 0.0, null, dt)
	hud.queue_redraw()
