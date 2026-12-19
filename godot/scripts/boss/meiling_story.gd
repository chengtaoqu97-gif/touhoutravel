extends Node3D
var duty := preload("res://scripts/boss/character_schedule.gd").new("meiling")
## Scarlet Mansion gatekeeper. A deliberate interaction, not a proximity ambush.
const Site = preload("res://scripts/env/scarlet_site.gd")
const Pose = preload("res://scripts/boss/meiling_pose.gd")
const Battle = preload("res://scripts/boss/meiling_battle.gd")
const TALK_RADIUS := 7.0
const WAKE_LENGTH := .72

const INTRO := [
	["meiling", "sleep", "呼……呼……嗯？咲夜小姐我没睡着！我只是在闭目养神感知周围的气——"],
	["meiling", "blush", "哎呀，原来是魔理莎小姐啊，吓我一跳……呼，还好不是咲夜小姐。"],
	["marisa", "smile", "喂喂，门番大人大白天就在岗上打瞌睡，被那位女仆长发现可要吃飞刀的哦？"],
	["meiling", "speechless", "别、别说那么吓人的话啦！我可是有好好看着大门的。对了，你今天来红魔馆有什么事吗？大小姐和帕秋莉大人可没说有客人来。"],
	["marisa", "normal", "最近幻想乡的魔力乱成一团，我正顺着线索查异变呢——顺便也想“借”几本大图书馆的书参考参考，让我进去呗？"],
	["meiling", "angry", "那可不行！不管怎么说，没有许可就不能放你闯进红魔馆……尤其是“借书”这种借口，帕秋莉大人会发火的！"],
]
const OPTIONS := [
	{"id":"meiling_fight","text":"硬闯红魔馆！"},
	{"id":"meiling_leave","text":"算了，等会儿再来"},
]
const ACCEPT := [
	["marisa", "smile", "嘿嘿，既然说不通，那就按幻想乡的老规矩用弹幕讲道理吧！我要硬闯咯，Daze ☆！"],
	["meiling", "serious", "没办法了呢……既然你执意硬闯，那我红美铃就以门番之名，用这身气功和虹彩弹幕好好招待你！"],
]
const DECLINE := [
	["meiling", "smile", "呼……太好了，你能理解真是帮大忙了。那我就继续“闭目养神”咯。"],
]
const OUTRO := [
	["meiling", "sad", "唔哇……输掉了……魔理莎小姐的火力还是一如既往地不讲道理啊。"],
	["marisa", "smile", "承让啦！你的拳脚和七彩弹幕真带劲，我刚才顺手把那招乱射彩色弹幕的诀窍学下来咯！"],
	["meiling", "blush", "诶？！那个也能随便学走的吗……算了，求你进去千万别惹恼大小姐，也别告诉咲夜小姐我刚才差点睡着啊！"],
]

var stage: Node
var fight := Battle.new()
var actor := Pose.new()
var home := Vector3.ZERO
var arena_center := Vector3.ZERO
var wake_clock := WAKE_LENGTH
var talking := false
var _sleep := true
var _label := Label3D.new()

func _ready() -> void:
	add_child(actor)
	actor.setup()
	add_child(fight)
	_label.text = "红美铃"
	_label.font = preload("res://scripts/mobile/NativeHud.otf")
	_label.font_size = 37
	_label.outline_size = 8
	_label.pixel_size = .0085
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.modulate = Color("#ffe9b4")
	_label.outline_modulate = Color("#252136")
	add_child(_label)
	_label.hide()

func configure(world: Node) -> void:
	stage = world
	var door := Site.ORIGIN + Vector2(4.02,Site.FRONT+.15)
	var court := Site.ORIGIN + Vector2(0.,Site.FRONT+35.)
	home = Vector3(door.x,0.,door.y)
	home.y = stage._camera_floor(home)
	arena_center = Vector3(court.x,0.,court.y)
	arena_center.y = stage._camera_floor(arena_center)
	fight.bind(self)
	battle_reset()
	duty.reset(stage,actor)

func is_defeated() -> bool:
	return stage != null and stage.pack.quest_flags.get("meiling_defeated",false)==true

func has_pending_reward() -> bool:
	return is_defeated() and not stage.pack.rainbow_unlocked

func can_rematch() -> bool:
	return duty.present() and is_defeated() and not has_pending_reward() and not fight.active and not talking

func can_talk() -> bool:
	return stage != null and duty.present() and not fight.active and not talking and not can_rematch()

func begin_rematch(level: int) -> void:
	if can_rematch() and level in [1,2,3] and _reachable():
		fight.begin(level)

func _reachable() -> bool:
	if stage == null: return false
	var eye: Vector3 = stage.pilot.eye_anchor()
	return eye.distance_squared_to(home+Vector3.UP*.85)<=TALK_RADIUS*TALK_RADIUS

func trigger_intro() -> void:
	if not can_talk() or not _reachable() or not stage._social_available(): return
	if stage.shrines.near_activated(stage.pilot.position): return
	talking = true
	wake_clock = 0.
	if has_pending_reward():
		stage.start_dialogue("meiling_outro", lines(OUTRO))
	else:
		stage.start_dialogue("meiling_intro", lines(INTRO), OPTIONS)

func accept_choice(choice: String) -> void:
	if not talking or fight.active or is_defeated(): return
	if choice=="meiling_fight":
		stage.start_dialogue("meiling_accept",lines(ACCEPT))
	elif choice=="meiling_leave":
		stage.start_dialogue("meiling_decline",lines(DECLINE))
	else:
		# Old or lost client callback: never silently advance into combat.
		stage.start_dialogue("meiling_intro",lines(INTRO),OPTIONS)

func finish_accepted() -> void:
	if not talking: return
	talking=false
	if not _reachable() or is_defeated() or not stage._social_available(): return
	stage.pack.mark_quest_flag("meiling_met")
	stage._sync_journal()
	fight.begin()

func finish_declined() -> void:
	talking = false
	_sleep = not is_defeated()

func battle_reset() -> void:
	actor.global_position = home
	actor.rotation.y = -.16
	actor.visible = true
	talking = false
	_sleep = not is_defeated()
	_label.position = home+Vector3.UP*2.12

func battle_won(rematch: bool) -> void:
	if rematch or is_defeated():
		stage._sync_journal()
		if stage.api: stage.api.message("虹彩气场已散 · 红美铃回到正门")
		return
	stage.pack.mark_quest_flag("meiling_defeated")
	_sleep=false
	talking=true
	wake_clock=WAKE_LENGTH
	# If player leaves before dialogue completion, the gate interaction resumes the reward.
	stage._sync_journal()
	stage.start_dialogue("meiling_outro",lines(OUTRO))

func finish_reward() -> void:
	if not talking or not is_defeated(): return
	talking=false
	if stage.pack.unlock_rainbow():
		stage.combat._notify()
		stage._sync_journal()
		stage.combat._sound("pickup")
		if stage.api:
			var note := "✦ 习得「华彩乱战」 · 已装备（N）" if stage.pack.is_skill_equipped("rainbow") else "✦ 习得「华彩乱战」 · 技能栏已满 4/4，请前往传送点整备更换"
			stage.api.message(note)

func step_dialogue(dt: float) -> void:
	if not talking or fight.active: return
	wake_clock=minf(wake_clock+dt,WAKE_LENGTH)
	actor.step(dt,"wake" if wake_clock<WAKE_LENGTH else "idle",wake_clock/WAKE_LENGTH)

func step(dt: float, player: Vector3) -> void:
	if stage==null: return
	if fight.active:
		actor.visible=true
		_label.hide()
		fight.step(dt)
		return
	if talking:
		step_dialogue(dt)
		return
	var close := player.distance_squared_to(home)<145.*145.
	if not duty.advance(stage,actor,home,dt):
		_label.hide()
		actor.visible = close and duty.travelling()
		if actor.visible:
			if duty.velocity.length_squared() > .01:
				actor.rotation.y=lerp_angle(actor.rotation.y,atan2(duty.velocity.x,duty.velocity.z),1.-exp(-dt*6.))
			actor.step(dt,"travel",0.,duty.velocity)
		return
	actor.visible=close
	_label.visible=close and player.distance_squared_to(home)<28.*28.
	if not close: return
	if _sleep:
		actor.rotation.y=lerp_angle(actor.rotation.y,-.16,1.-exp(-dt*5.))
		actor.step(dt,"sleep")
	else:
		var facing := player-home
		if facing.length_squared() < 20.*20.:
			actor.rotation.y=lerp_angle(actor.rotation.y,atan2(facing.x,facing.z),1.-exp(-dt*4.))
		actor.step(dt,"idle")

func radar_entries(player: Vector3) -> Array:
	if fight.active or not duty.present() or Vector2(home.x-player.x,home.z-player.z).length_squared()>420.*420.: return []
	return [[roundi(home.x),roundi(home.z),7]]

static func lines(script: Array) -> Array:
	var result: Array = []
	for entry in script:
		var meiling: bool = entry[0]=="meiling"
		result.append({"side":"right" if meiling else "left", "char":entry[0],
			"name":"红美铃" if meiling else "雾雨魔理莎","expr":entry[1],"text":entry[2]})
	return result
