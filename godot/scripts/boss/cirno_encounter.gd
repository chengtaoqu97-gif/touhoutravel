extends Node3D
var duty := preload("res://scripts/boss/character_schedule.gd").new("cirno")
const Pose = preload("res://scripts/boss/cirno_pose.gd")
const Field = preload("res://scripts/boss/ice_field.gd")
const Patterns = preload("res://scripts/boss/ice_patterns.gd")
const Barrier = preload("res://scripts/boss/lake_barrier.gd")
const Inventory = preload("res://scripts/player/flight_inventory.gd")
const MAX_HP := 1320
const SEGMENT := 220
const SPELLS := ["","","雪符「暴风雪」","","冻符「完美冻结」","","雹符「雪暴」"]
const INTRO_LINES := [
	{"side": "right", "char": "cirno", "name": "琪露诺", "expr": "angry", "text": "喂！不许无视我！"},
	{"side": "left", "char": "marisa", "name": "雾雨魔理莎", "expr": "normal", "text": "琪露诺啊，你要是再从寺子屋跑出来不学习的话，脑子会越来越笨的哦？"},
	{"side": "right", "char": "cirno", "name": "琪露诺", "expr": "blush", "text": "今天放假啦……我没逃课……不对不许说我是笨蛋！！！"},
	{"side": "left", "char": "marisa", "name": "雾雨魔理莎", "expr": "smile", "text": "你还是这么有活力呀。"},
]
const OUTRO_LINES := [
	{"side": "left", "char": "marisa", "name": "雾雨魔理莎", "expr": "smile", "text": "我还不至于制服不了你哦，还是回去对青蛙恶作剧吧。"},
]
var stage: Node
var combat: Node
var actor := Pose.new()
var field := Field.new()
var patterns := Patterns.new()
var barrier := Barrier.new()
var reward := MeshInstance3D.new()
var wave := MeshInstance3D.new()
var freeze_beam := MeshInstance3D.new()
var freeze_beam_mat := StandardMaterial3D.new()
var freeze_ray_cd := 4.5
var freeze_ray_age := -1.0
var freeze_ray_dir := Vector3.FORWARD
var freeze_ray_hit := false
var freeze_ray_pass := 0
var home := Vector3.ZERO
var center := Vector3.ZERO
var last_player := Vector3.ZERO
var velocity := Vector3.ZERO
var clock := 0.
var active := false
var rematch_difficulty := 0
var patrol_rng := RandomNumberGenerator.new()
var patrol_goal := Vector3.ZERO
var patrol_wait := 0.
const PATROL_RADIUS := 105.0
var hp := MAX_HP
var phase := 1
var life: int:
	get: return combat.hp if combat else 3
	set(value):
		if combat: combat.hp = clampi(value, 0, 3)
var grazes := 0
var immune := 0.
var prep := 0.
var ice_cd := 0.
var notice := 0.
var flight_time := 0.
var wave_age := 2.
var hud_clock := 0.
var hud: Array = []

func _ready() -> void:
	add_child(actor)
	add_child(field)
	add_child(barrier)
	add_child(reward)
	add_child(wave)
	patterns.field = field
	reward.mesh = Pose.crystal()
	var jewel := StandardMaterial3D.new()
	jewel.cull_mode = BaseMaterial3D.CULL_DISABLED
	jewel.albedo_color = Color("#b4e8ff")
	jewel.emission_enabled = true
	jewel.emission = Color(.18,.73,1.)
	jewel.emission_energy_multiplier = 1.6
	reward.material_override = jewel
	var ring := TorusMesh.new()
	ring.inner_radius = .94
	ring.outer_radius = 1.
	ring.rings = 48
	ring.ring_segments = 4
	wave.mesh = ring
	wave.material_override = jewel
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wave.hide()
	reward.hide()
	var beam_cyl := CylinderMesh.new()
	beam_cyl.top_radius = 1.0
	beam_cyl.bottom_radius = 1.0
	beam_cyl.height = 1.0
	beam_cyl.radial_segments = 16
	freeze_beam.mesh = beam_cyl
	freeze_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	freeze_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	freeze_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	freeze_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	freeze_beam_mat.albedo_color = Color(0.55, 0.92, 1.0, 0.85)
	freeze_beam.material_override = freeze_beam_mat
	freeze_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	freeze_beam.hide()
	add_child(freeze_beam)

func configure(world: Node, caster: Node) -> void:
	stage = world
	combat = caster
	field.cancel_sink = combat.pool.cancel_points
	var bank: Vector2 = stage.geo.lake_spawn
	home = Vector3(bank.x-12.,4.3,bank.y-58.)
	barrier.setup(stage.geo)
	barrier.level = 0.
	barrier.hide()
	reset_fight()
	ice_cd = 0.
	field.friendly.count = 0
	field.friendly.publish_bounds()
	reward.visible = stage.pack.crystal_pending
	reward.position = stage.pack.crystal_pos if stage.pack.crystal_pending else home
	duty.reset(stage, actor)
	last_player = core()
	hud.clear()
	publish()

func core() -> Vector3:
	return stage.pilot.rider_visual.waist_position()

func reset_fight() -> void:
	active = false
	rematch_difficulty = 0
	patterns.difficulty = 0
	patrol_rng.seed = 1949
	patrol_goal = home
	patrol_wait = 0.
	hp = MAX_HP
	grazes = 0
	phase = 1
	immune = 0.
	prep = 0.
	notice = 0.
	clock = 0.
	flight_time = 0.
	velocity = Vector3.ZERO
	actor.position = home
	actor.reset_motion()
	center = home
	wave_age = 2.
	wave.hide()
	freeze_ray_cd = 4.5
	freeze_ray_pass = 0
	freeze_ray_age = -1.0
	freeze_ray_hit = false
	freeze_beam.hide()
	patterns.reset()
	actor.animate(1./60.,Vector3.ZERO,Vector3.ZERO,core(),0,0.,patterns)

func return_to_lake() -> void:
	reset_fight()
	duty.reset(stage, actor)
	last_player = core()
	publish()
	announce("琪露诺已在雾之湖恢复元气" if duty.present() else "琪露诺休息好了，下一次当值时会回到雾之湖")

func announce(text: String) -> void:
	if stage.api:stage.api.message(text)

func can_rematch() -> bool:
	return stage != null and not active and duty.present() and actor.visible and stage.pack.quest_flags.has("cirno_defeated") and not stage.pack.rest_seconds.has("cirno")

func max_hp() -> int:
	return MAX_HP * maxi(1, rematch_difficulty)

func begin() -> void:
	if stage.pack.quest_flags.has("cirno_defeated") or stage.pack.rest_seconds.has("cirno") or active or not actor.visible or not duty.present(): return
	_begin(0)

func begin_rematch(difficulty: int) -> void:
	if difficulty not in [1,2,3] or not can_rematch() or combat.current_boss().active or stage.dialogue_active:
		return
	_begin(difficulty)

func _begin(difficulty: int) -> void:
	stage._set_tour(false)
	rematch_difficulty = difficulty
	hp = max_hp()
	grazes = 0
	phase = 1
	center = actor.position
	patterns.difficulty = difficulty
	patterns.reset()
	freeze_ray_cd = 4.5 * patterns.special_period()
	freeze_ray_age = -1.0
	freeze_ray_pass = 0
	active = true
	last_player = core()
	notice = 2.
	publish()

func _patrol(dt: float) -> Vector3:
	if actor.position.distance_squared_to(patrol_goal) > 2.5 * 2.5:
		return patrol_goal
	patrol_wait -= dt
	if patrol_wait > 0.: return patrol_goal
	patrol_wait = patrol_rng.randf_range(.7, 2.5)
	# Home is along the south shore; prefer nearby open water toward the lake.
	for i in 12:
		var angle := patrol_rng.randf_range(-PI * .94, -PI * .06)
		var xz := Vector2(home.x,home.z) + Vector2.from_angle(angle)*patrol_rng.randf_range(13.,PATROL_RADIUS)
		var shore: float = stage.geo.atlas_height(xz)
		if shore < -.22 and stage.geo.area(xz) == "lake":
			patrol_goal = Vector3(xz.x, patrol_rng.randf_range(2.3,5.8), xz.y)
			break
	return patrol_goal

func damage(amount: int) -> void:
	if not active or prep > 0. or amount<=0:return
	var threshold := max_hp()-phase*SEGMENT*maxi(1, rematch_difficulty)
	hp = maxi(threshold,hp-amount)
	if hp>threshold:return
	combat.spell_break(actor.position,field,phase==6)
	patterns.reset()
	freeze_ray_age = -1.0
	freeze_ray_cd = 4.2 * patterns.special_period()
	freeze_ray_pass = 0
	freeze_beam.hide()
	if phase==6:
		active = false
		actor.hide()
		for i in 7:
			var dir := Vector3(cos(TAU*i/7.),.3,sin(TAU*i/7.))
			combat.pool.burst(actor.position+dir*.86,true,true)
		wave_age = 0.
		wave.position = actor.position
		stage.pack.begin_rest("cirno")
		if rematch_difficulty == 0:
			if not stage.pack.crystal_pending:
				reward.position = Vector3(actor.position.x,1.65,actor.position.z)
				stage.pack.crystal_pos = reward.position
			stage.pack.pending_crystals += 1
			stage.pack.mark_quest_flag("cirno_defeated")
			reward.show()
			stage.quests.on_flag_changed("cirno_defeated")
			announce("冰晶落在湖面上 · 琪露诺将在一个昼夜后恢复元气")
			stage._sync_journal()
			stage.start_dialogue("cirno_outro", OUTRO_LINES)
		else:
			rematch_difficulty = 0
			patterns.difficulty = 0
			stage._sync_journal()
			announce("再战胜利 · 琪露诺将在一个昼夜后恢复元气")
	else:
		phase += 1
		flight_time = 0.
		notice = 2.3
		prep = .5 if phase%2==0 else .25
		if phase % 2 == 0:
			combat._sound("spell_declare")
			if stage.api: stage.api.spellCutin("cirno", SPELLS[phase])
	publish()

func strike() -> void:
	if not active or immune>0.: return
	if combat.shield_absorb(field):
		immune = 1.
		return
	immune = 1.15
	combat.pool.burst(core(),true,true)
	var alive: bool = combat.take_hit(field, false)
	if not alive:
		reset_fight()
		combat.cancel()
		combat.pool.clear()
		field.friendly.count = 0
		field.friendly.publish_bounds()
		stage.respawn_at_last_circle("生命耗尽")
		last_player = core()
	publish()

func graze() -> void:
	grazes += 1
	combat.add_power(combat.graze_gain())
	combat.pulse_graze()
	combat.pool.burst(core(),true)
	combat._sound("graze")

func claim(dt: float, player: Vector3) -> void:
	reward.rotate_y(dt*1.7)
	var distance := reward.position.distance_to(player)
	if distance>12.:return
	reward.position = reward.position.move_toward(player,dt*(7.+(12.-distance)*2.5))
	if reward.position.distance_squared_to(player)>.9:return
	if stage.pack.store_item(Inventory.CRYSTAL):
		stage.pack.pending_crystals -= 1
		reward.visible = stage.pack.crystal_pending
		if reward.visible: reward.position = stage.pack.crystal_pos
		stage._sync_journal()
		combat._sound("pickup")
		announce("获得琪露诺的冰晶 · 可带到魔法森林炼药台")
	elif notice<=0.:
		notice = 4.
		announce("冰晶暂未收入 · 请稍后再试")

func step(dt: float) -> void:
	if stage.overview or stage.cinematic>0.:return
	ice_cd = maxf(0.,ice_cd-dt)
	notice = maxf(0.,notice-dt)
	immune = maxf(0.,immune-dt)
	var player := core()
	if field.friendly.count>0:field.step_friendly(dt,combat)
	if reward.visible:claim(dt,player)
	if active or barrier.level>0.:barrier.advance(dt,active)
	var on_duty := active or duty.advance(stage,actor,home,dt)
	if not on_duty:
		if duty.travelling() and player.distance_squared_to(actor.position)<220.*220.:
			actor.animate(dt,duty.velocity,(duty.velocity-velocity).limit_length(1.)/maxf(.02,dt),
				actor.position+duty.velocity,0,0.,patterns)
		velocity = duty.velocity
		patrol_goal = home
	if on_duty and actor.visible and (active or player.distance_squared_to(actor.position)<220.*220.):
		clock += dt
		if not active and not stage.pack.quest_flags.has("cirno_defeated") and not combat.current_boss().active and not stage.dialogue_active and player.distance_squared_to(actor.position)<=35.*35.:
			stage.start_dialogue("cirno_intro", INTRO_LINES)
			return
		var prior := velocity
		var neutral := can_rematch()
		var goal := _patrol(dt) if neutral else home+Vector3(sin(clock*.72)*2.7,sin(clock*1.43)*.47,sin(clock*1.44)*.85)
		if active:
			var safe: Vector3 = barrier.confine(stage.pilot.position,dt)
			var correction: Vector3 = safe-stage.pilot.position
			if correction.length_squared()>.000001:
				stage.pilot.position = safe
				stage.cam.position += correction
				var out := -correction.normalized()
				stage.pilot.velocity -= out*maxf(0.,stage.pilot.velocity.dot(out))
				player = core()
				if notice<=0.:
					announce("冰之结界封锁中")
					notice = 2.
			if prep<=0.:flight_time += dt
			var chase := player+Vector3(0,3.2,-17.)
			center = center.move_toward(chase,dt*minf(44.,maxf(0.,center.distance_to(chase)-10.)*1.05))
			var phase_altitude := 11. if phase==6 else 0.
			var span := 13. if phase==2 else 7.5
			# Bank through the turn, climb out, then dip into the next pass.
			var arc := flight_time*(1.05 if phase==2 else .85)
			goal = center+Vector3(sin(arc)*span,phase_altitude+sin(arc*2.)*2.1,cos(arc)*4.5)
			goal.y = maxf(2.8,goal.y)
			if prep>0.:
				goal = actor.position
				prep = maxf(0.,prep-dt)
			else:
				patterns.advance(dt,phase,actor.position,player)
				if patterns.flash>.99:
					wave_age = 0.
					wave.position = actor.position
				_step_freeze_ray(dt, player)
			field.step_enemy(dt,last_player,player,self)
			if not active:
				last_player = core()
				return
		var desired := ((goal-actor.position)*2.6).limit_length(4.0 if neutral else 54.)
		velocity = velocity.lerp(desired,1.-exp(-dt*4.8))
		actor.position += velocity*dt
		if neutral:
			var p := actor.position
			var floor_y: float = stage.geo.atlas_height(Vector2(p.x,p.z))
			actor.position.y = maxf(p.y, floor_y+1.4)
		actor.animate(dt,velocity,(velocity-prior)/maxf(.001,dt),player,phase if active else 0,prep,patterns)
	if wave_age<1.:
		wave_age += dt
		wave.visible = wave_age<1.
		wave.scale = Vector3.ONE*(.35+wave_age*19.)
	last_player = player
	hud_clock -= dt
	if hud_clock<=0.:
		hud_clock = .10
		publish()

func publish() -> void:
	if not stage:return
	var dark: Node=combat.rumia
	var bgm_key := ""
	var gate_bgm: Node = stage.get("meiling_story")
	if gate_bgm and gate_bgm.fight.active:
		bgm_key = "meiling"
	elif stage.aya_story.fight.active:
		bgm_key = "aya"
	elif dark.active:
		bgm_key = "rumia"
	elif active:
		bgm_key = "cirno"
	elif is_instance_valid(stage.get("mansion_visit")) and stage.mansion_visit.room_id != "library":
		bgm_key = "scarlet"
	stage.music.select_battle(bgm_key)
	if not stage.api:return
	var label: String = SPELLS[phase] if phase%2==0 else "非符 · %d" % ((phase+1)/2)
	var cur_life: int = combat.hp if combat else 3
	var ice_on: bool = stage.pack.ice_unlocked and stage.pack.is_skill_equipped("ice")
	var moon_on: bool = stage.pack.moon_unlocked and stage.pack.is_skill_equipped("moon")
	var next := [active,hp,max_hp(),phase,cur_life,grazes,label if notice>0. and active else "",ice_on,ceili(ice_cd*10.)*.1]
	if dark.active:
		var spell: String = dark.hud_caption()
		var display_hp: int = dark.hud_hp()
		var display_max: int = dark.hud_max_hp()
		next=[true,display_hp,display_max,dark.phase,cur_life,dark.grazes,spell,ice_on,ceili(ice_cd*10.)*.1]
	var wind: Node=stage.aya_story.fight
	var title: String="露米娅" if dark.active else "琪露诺"
	if wind.active:
		title="射命丸文"
		var caption: String=wind.TITLES[wind.phase] if wind.notice>0. else ""
		next=[true,wind.hp,wind.hud_max_hp(),wind.phase,cur_life,wind.grazes,caption,ice_on,ceili(ice_cd*10.)*.1]
	var gate_story: Node = stage.get("meiling_story")
	if gate_story and gate_story.fight.active:
		var gate: Node = gate_story.fight
		title="红美铃"
		var caption: String=gate.TITLES[gate.phase] if gate.notice>0. else ""
		next=[true,gate.hp,gate.hud_max_hp(),gate.phase,cur_life,gate.grazes,caption,ice_on,ceili(ice_cd*10.)*.1]
	next.append_array([title,moon_on,ceili(dark.moon_cd*10.)*.1])
	if next==hud:return
	hud = next
	stage.api.bossState(next[0],next[1],next[2],next[3],next[4],next[5],next[6],next[7],next[8],next[9],next[10],next[11])

## Phase 3+ Freeze Ray: warns for 0.85s then fires an icy beam that freezes Marisa for 3s (no HP damage).
func _step_freeze_ray(dt: float, player: Vector3) -> void:
	if phase < 3:
		freeze_beam.hide()
		return
	if freeze_ray_age < 0.0:
		freeze_beam.hide()
		freeze_ray_cd -= dt
		if freeze_ray_cd <= 0.0:
			freeze_ray_age = 0.0
			freeze_ray_hit = false
			freeze_ray_dir = actor.position.direction_to(player)
			announce("❄ 琪露诺正在凝聚「冰冻射线」！")
			combat._sound("ice")
		return
	freeze_ray_age += dt
	var origin := actor.position + Vector3(0.0, 0.15, 0.0)
	var warn_dur := 0.85
	var fire_dur := 0.95
	if freeze_ray_age < warn_dur:
		# Track player during telegraph, locking direction in the final 0.20s
		if freeze_ray_age < warn_dur - 0.20:
			freeze_ray_dir = freeze_ray_dir.slerp(origin.direction_to(player), 1.0 - exp(-dt * 8.5)).normalized()
		var w := 0.08 + 0.04 * sin(freeze_ray_age * 28.0)
		var cross := freeze_ray_dir.cross(Vector3.RIGHT if absf(freeze_ray_dir.y) > 0.92 else Vector3.UP).normalized()
		freeze_beam.transform = Transform3D(Basis(cross * w, freeze_ray_dir * 72.0, cross.cross(freeze_ray_dir) * w), origin + freeze_ray_dir * 36.0)
		freeze_beam_mat.albedo_color = Color(0.75, 0.96, 1.0, 0.45)
		freeze_beam.show()
	elif freeze_ray_age < warn_dur + fire_dur:
		# Slightly sweeps toward player; hits freeze Marisa for 3s without losing HP
		freeze_ray_dir = freeze_ray_dir.slerp(origin.direction_to(player), 1.0 - exp(-dt * 1.15)).normalized()
		var fire_t := (freeze_ray_age - warn_dur) / fire_dur
		var width := 0.58 * sin(clampf(fire_t, 0.0, 1.0) * PI)
		width = maxf(0.18, width)
		var cross := freeze_ray_dir.cross(Vector3.RIGHT if absf(freeze_ray_dir.y) > 0.92 else Vector3.UP).normalized()
		freeze_beam.transform = Transform3D(Basis(cross * width, freeze_ray_dir * 76.0, cross.cross(freeze_ray_dir) * width), origin + freeze_ray_dir * 38.0)
		freeze_beam_mat.albedo_color = Color(0.45, 0.92, 1.0, 0.92)
		freeze_beam.show()
		if not freeze_ray_hit:
			var proj := clampf((player - origin).dot(freeze_ray_dir), 0.0, 76.0)
			var nearest := origin + freeze_ray_dir * proj
			var dist := nearest.distance_to(player)
			if dist <= Field.NEAR_RADIUS:
				field.nearby_fire = true
			if dist <= width * 0.85 + Field.HIT_RADIUS:
				freeze_ray_hit = true
				combat.apply_freeze(3.0)
	else:
		freeze_beam.hide()
		freeze_ray_age = -1.0
		freeze_ray_pass += 1
		if rematch_difficulty == 3 and freeze_ray_pass == 1:
			# Two independent, fully telegraphed passes, not overlapping beams.
			freeze_ray_cd = .44
		else:
			freeze_ray_pass = 0
			freeze_ray_cd = (8.2 if phase < 5 else 6.8) * patterns.special_period()
