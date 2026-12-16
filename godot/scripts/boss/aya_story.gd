extends Node3D
var duty := preload("res://scripts/boss/character_schedule.gd").new("aya")
## Mountain airspace, dialogue and six-stage encounter. One moving model is shared.
var fight := preload("res://scripts/boss/aya_battle.gd").new()

const Geography = preload("res://scripts/env/landscape.gd")
const AyaPose = preload("res://scripts/boss/aya_pose.gd")
const MOUNTAIN_CIRCLE_XZ := Vector2(-5370.0, -4960.0)
const ZONE_OFFSET := Vector2(48.0, 36.0)
const TRIGGER_RADIUS := 28.0
const TRIGGER_HEIGHT := 26.0
const REARM_RADIUS := 45.0
const TRIGGER_COOLDOWN := 25.0
const PATROL_RADIUS := 25.0
const TALK_RANGE := 10.0
const ARENA_LABEL := "❖ 射命丸文 · 妖怪之山入口空域"
const NEUTRAL_LABEL := "❖ 射命丸文 · 采访中"

const INTRO_LINES := [
	{"side": "right", "char": "aya", "name": "射命丸文", "expr": "smile", "fx": "shutter", "text": "哎呀呀，这不是雾雨魔理莎小姐吗？今天居然这么有干劲地往妖怪之山深处飞，我刚刚可拍到一张超棒的照片哦。"},
	{"side": "left", "char": "marisa", "name": "雾雨魔理莎", "expr": "speechless", "text": "喂！别随便对着人乱拍啊，文！……等等，你该不会把早上魔法森林冒黑烟的事也拍进去了吧？"},
	{"side": "right", "char": "aya", "name": "射命丸文", "expr": "talk", "text": "嗯哼，头条标题我都想好了——《震惊！魔法森林惊现不明爆炸，疑似黑衣魔法使炼药翻车现场》！不过话说回来，今天山里和林间的魔力确实不太寻常呢。"},
	{"side": "left", "char": "marisa", "name": "雾雨魔理莎", "expr": "normal", "text": "果然你也察觉到了吧？不只是魔力乱流，连琪露诺和露米娅都变得比平时躁动多了。我正要去调查异变的源头呢，快让开吧！"},
	{"side": "right", "char": "aya", "name": "射命丸文", "expr": "normal", "text": "那可不行呢。既然你闯进了天狗的地盘，作为妖怪之山的哨兵兼记者，不先试探一下你的斤两，顺便拍几张精彩绝伦的弹幕特写，我可交不了差哦？"},
	{"side": "right", "char": "aya", "name": "射命丸文", "expr": "smile", "text": "放心，我会稍微手下留情的——来吧，让我见识一下“异变解决专家”的独家大新闻！"},
	{"side": "left", "char": "marisa", "name": "雾雨魔理莎", "expr": "smile", "text": "正合我意！别怪我的八卦炉把你的相机镜头闪花啊，Daze ☆！"},
]

const OUTRO_LINES := [
	{"side": "right", "char": "aya", "name": "射命丸文", "expr": "sad", "text": "哎呀呀，输了输了……你的魔法还是这么不讲道理啊，差点把我的头襟都吹飞了。"},
	{"side": "left", "char": "marisa", "name": "雾雨魔理莎", "expr": "smile", "text": "呼，不愧是幻想乡最快的鸦天狗，差点连你的影子都追不上。现在能告诉我山里到底出什么事了吧？"},
	{"side": "right", "char": "aya", "name": "射命丸文", "expr": "normal", "text": "实话告诉你吧，从昨晚起妖怪之山山顶的方向就不断刮下带着混乱魔力的怪风，连山里的天狗们也都在暗中戒备。"},
	{"side": "right", "char": "aya", "name": "射命丸文", "expr": "smile", "text": "既然你这么有干劲，调查异变这种麻烦事就拜托你啦。我会随时在暗处跟拍取材的——可别在我的头版头条上丢脸哦，魔理莎小姐♪"},
	{"side": "left", "char": "marisa", "name": "雾雨魔理莎", "expr": "normal", "text": "真拿你没办法……看来真正的源头就在妖怪之山更深处了。等着瞧吧，这次异变我先拔头筹了！"},
]

var stage: Node
var home := Vector3(-5322.0, 260.0, -4924.0)
var velocity := Vector3.ZERO
var _clock := 0.0
var _cooldown := 0.0
var _armed := true
var _patrol_rng := RandomNumberGenerator.new()
var _patrol_goal := Vector3.ZERO
var _patrol_wait := 0.0
var _patrolling := false
var actor: AyaPose
var _ring_outer: MeshInstance3D
var _ring_inner: MeshInstance3D
var _label: Label3D

func _ready() -> void:
	_patrol_rng.randomize()
	actor = AyaPose.new()
	add_child(actor)
	add_child(fight)

	var outer_mesh := TorusMesh.new()
	outer_mesh.inner_radius = 4.6
	outer_mesh.outer_radius = 5.0
	outer_mesh.rings = 32
	outer_mesh.ring_segments = 6
	var outer_mat := StandardMaterial3D.new()
	outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	outer_mat.albedo_color = Color(1.0, 0.44, 0.30, 0.36)
	_ring_outer = MeshInstance3D.new()
	_ring_outer.mesh = outer_mesh
	_ring_outer.material_override = outer_mat
	_ring_outer.position.y = -1.25
	_ring_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring_outer)

	var inner_mesh := TorusMesh.new()
	inner_mesh.inner_radius = 2.9
	inner_mesh.outer_radius = 3.15
	inner_mesh.rings = 28
	inner_mesh.ring_segments = 6
	var inner_mat := StandardMaterial3D.new()
	inner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inner_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	inner_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	inner_mat.albedo_color = Color(0.55, 0.96, 1.0, 0.32)
	_ring_inner = MeshInstance3D.new()
	_ring_inner.mesh = inner_mesh
	_ring_inner.material_override = inner_mat
	_ring_inner.position.y = -1.25
	_ring_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring_inner)

	_label = Label3D.new()
	_label.text = ARENA_LABEL
	_label.font = preload("res://scripts/mobile/NativeHud.otf")
	_label.font_size = 46
	_label.outline_size = 10
	_label.pixel_size = 0.013
	_label.position.y = 2.4
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.modulate = Color("#ffd4be")
	_label.outline_modulate = Color("#240d0a")
	_label.hide()
	add_child(_label)

func configure(world: Node) -> void:
	stage = world
	_cooldown = 0.0
	_armed = true
	if stage != null:
		if is_instance_valid(actor):
			actor.set_low_detail(bool(stage.low))
		if stage.geo != null:
			var xz := MOUNTAIN_CIRCLE_XZ + ZONE_OFFSET
			var p: Vector3 = stage.geo.point(xz)
			p.y = maxf(p.y, 12.0) + 14.0
			home = p
	position = home
	velocity = Vector3.ZERO
	_patrolling = false
	fight.bind(self)
	_ring_outer.show()
	_ring_inner.show()
	duty.reset(stage, self)
	_label.text = NEUTRAL_LABEL if can_rematch() else ARENA_LABEL
	_ring_outer.visible = not can_rematch()
	_ring_inner.visible = not can_rematch()

func can_rematch() -> bool:
	return (stage != null and duty.present() and not fight.active
		and stage.pack.quest_flags.get("aya_defeated",false) == true
		and not stage.pack.rest_seconds.has("aya"))

func begin_rematch(difficulty: int) -> void:
	if not can_rematch() or difficulty not in [1,2,3]: return
	if stage.pilot.position.distance_to(position)>TALK_RANGE: return
	fight.begin(difficulty)

func _patrol(dt: float, player_pos: Vector3) -> void:
	if not _patrolling:
		_patrolling = true
		_patrol_goal = position
		_patrol_wait = .5
	if position.distance_squared_to(_patrol_goal)<1.1*1.1:
		_patrol_wait -= dt
		if _patrol_wait <= 0.:
			var azimuth := _patrol_rng.randf_range(0.,TAU)
			var radius := _patrol_rng.randf_range(9.,PATROL_RADIUS)
			var p := home+Vector3(cos(azimuth)*radius,_patrol_rng.randf_range(2.,12.),sin(azimuth)*radius)
			p.y = clampf(maxf(p.y,stage._height(p.x,p.z)+4.),home.y-2.,home.y+15.)
			_patrol_goal = p
			_patrol_wait = _patrol_rng.randf_range(.65,2.3)
	var old_vel := velocity
	var wanted := ((_patrol_goal-position)*2.3).limit_length(6.25)
	velocity = velocity.lerp(wanted,1.-exp(-dt*4.7))
	var candidate := position+velocity*dt
	var flat := Vector2(candidate.x-home.x,candidate.z-home.z).limit_length(PATROL_RADIUS)
	position = home+Vector3(flat.x,clampf(maxf(candidate.y,stage._height(candidate.x,candidate.z)+4.)-home.y,-2.,15.),flat.y)
	var target := player_pos if position.distance_to(player_pos)<TALK_RANGE else _patrol_goal
	actor.animate(dt,velocity,((velocity-old_vel)/maxf(.001,dt)).limit_length(45.),target,0.,0.,1.,false)

func step(dt: float, player_pos: Vector3, busy: bool) -> void:
	if stage == null:
		return
	if fight.active:
		fight.step(dt)
		return
	if not duty.advance(stage,self,home,dt):
		_patrolling = false
		_label.hide()
		_ring_outer.hide()
		_ring_inner.hide()
		if duty.travelling() and player_pos.distance_squared_to(position)<225.*225.:
			actor.animate(dt,duty.velocity,((duty.velocity-velocity)/maxf(.001,dt)).limit_length(45.),
				position+duty.velocity,0.,0.,1.,false)
		velocity = duty.velocity
		_armed = true
		return
	var neutral := can_rematch()
	_ring_outer.visible = not neutral
	_ring_inner.visible = not neutral
	_label.text = NEUTRAL_LABEL if neutral else ARENA_LABEL
	if neutral:
		_patrol(dt,player_pos)
		_label.visible = player_pos.distance_to(position)<=115.
		return
	_clock += dt
	_cooldown = maxf(0.0, _cooldown - dt)
	_ring_outer.rotation.y += dt * 1.45
	_ring_outer.rotation.x = 0.22 * sin(_clock * 1.6)
	_ring_inner.rotation.y -= dt * 2.15
	_ring_inner.rotation.z = 0.24 * cos(_clock * 1.3)

	# Smooth figure-8 mountain-entrance hover patrol
	var patrol := Vector3(sin(_clock * 0.65) * 2.2, 0.65 * sin(_clock * 1.35), cos(_clock * 0.45) * 1.6)
	var target_pos := home + patrol
	var next_pos := position.lerp(target_pos, 1.0 - exp(-dt * 2.8))
	var new_vel := (next_pos - position) / maxf(dt, 0.001)
	var accel := (new_vel - velocity) / maxf(dt, 0.001)
	velocity = new_vel
	position = next_pos
	if is_instance_valid(actor):
		var look_target := player_pos if Vector2(player_pos.x - home.x, player_pos.z - home.z).length() <= 140.0 else (home + Vector3(0.0, 0.0, 20.0))
		actor.animate(dt, velocity, accel, look_target, 0.0, 0.0, 1.0, false)

	var flat_dist := Vector2(player_pos.x - home.x, player_pos.z - home.z).length()
	var vert_dist := absf(player_pos.y - home.y)
	_label.visible = flat_dist <= 115.0

	if not _armed and flat_dist >= REARM_RADIUS:
		_armed = true

	if busy or stage.tour_running or stage.pilot.is_summoning() or not _armed or _cooldown > 0.0:
		return
	if stage.pilot.mounted and flat_dist <= TRIGGER_RADIUS and vert_dist <= TRIGGER_HEIGHT:
		_armed = false
		_cooldown = TRIGGER_COOLDOWN
		trigger_intro()

func _with_mimic_easter_egg(base: Array, is_intro: bool) -> Array:
	var lines: Array = base.duplicate()
	if stage == null or stage.pack == null:
		return lines
	if stage.pack.quest_flags.get("mimic_bitten", false) == true and stage.pack.quest_flags.get("aya_mimic_told", false) != true:
		stage.pack.mark_quest_flag("aya_mimic_told")
		var q_line := {"side": "left", "char": "marisa", "name": "雾雨魔理莎", "expr": "speechless", "text": "对了文，我刚才在路上还被一个会咬人的假宝箱坑了一把，你知道是谁干的吗？"}
		var a_line := {"side": "right", "char": "aya", "name": "射命丸文", "expr": "smile", "text": "好像是三只调皮活泼的小妖精做的。"}
		if is_intro and lines.size() >= 2:
			lines.insert(lines.size() - 1, q_line)
			lines.insert(lines.size() - 1, a_line)
		else:
			lines.append(q_line)
			lines.append(a_line)
	return lines

func trigger_intro() -> void:
	if stage == null or not duty.present() or stage.pack.quest_flags.get("aya_defeated",false) == true: return
	if is_instance_valid(actor):
		actor.trigger_camera_snap()
	if stage != null:
		stage.start_dialogue("aya_intro", _with_mimic_easter_egg(INTRO_LINES, true))

func play_preview_action(kind: String) -> void:
	if not is_instance_valid(actor):
		return
	match kind:
		"slash": actor.trigger_fan_slash(1.0)
		"spell": actor.trigger_spell_cast()
		"camera": actor.trigger_camera_snap()

func trigger_outro() -> void:
	if stage != null:
		stage.start_dialogue("aya_outro", _with_mimic_easter_egg(OUTRO_LINES, false))

func radar_entries(player_pos: Vector3) -> Array:
	if not duty.present() or (stage != null and stage.pack.rest_seconds.has("aya")):
		return []
	var d := Vector2(player_pos.x - home.x, player_pos.z - home.z).length()
	if d <= 420.0:
		return [[roundi(position.x), roundi(position.z), 2]]
	return []
