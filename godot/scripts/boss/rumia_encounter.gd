extends Node3D
const Schedule = preload("res://scripts/boss/character_schedule.gd")
var duty := Schedule.new("rumia")
const Pose = preload("res://scripts/boss/rumia_pose.gd")
const Patterns = preload("res://scripts/boss/dusk_patterns.gd")
const Inv = preload("res://scripts/player/flight_inventory.gd")
const Routine = preload("res://scripts/boss/rumia_routine.gd")
var routine := Routine.new()
var callout := Label3D.new()
var talk_wait := 0.
const RADIUS := 38.
const MAX_HP := 1380
const SEGMENT := 230
const SURVIVAL_DURATION := 30.0
const SPELLS := ["","","月符「Moonlight Ray（月光）」","","夜符「Night Bird（夜雀）」","","暗符「Demarcation（边界线）」"]
const INTRO_LINES := [
	{"side": "right", "char": "rumia", "name": "露米娅", "expr": "smile", "text": "魔理莎！又见面了，嘿嘿"},
	{"side": "left", "char": "marisa", "name": "雾雨魔理莎", "expr": "speechless", "text": "你在周围我都有点看不清路了……我可不是食物哦。"},
	{"side": "right", "char": "rumia", "name": "露米娅", "expr": "smile", "text": "我只是想和魔理莎玩而已♪"},
]
const OUTRO_LINES := [
	{"side": "left", "char": "marisa", "name": "雾雨魔理莎", "expr": "sad", "text": "妖怪也变得躁动了呢……不管是露米娅还是附近小妖都是。"},
]
var actor := Pose.new()
var field := preload("res://scripts/boss/ice_field.gd").new()
var patterns := Patterns.new()
var dome := MeshInstance3D.new()
var darkness_layer := CanvasLayer.new()
var darkness_rect := ColorRect.new()
var darkness_mat := ShaderMaterial.new()
var pounce_line := MeshInstance3D.new()
var pounce_mat := StandardMaterial3D.new()
var crystal := MeshInstance3D.new()
var world: Node
var combat: Node
var home: Vector3
var phase := 1
var hp := MAX_HP
var rematch_difficulty := 0
var rematch_center := Vector3.ZERO
var pounce_combo := 0
var life: int:
	get: return combat.hp if combat else 3
	set(value):
		if combat: combat.hp = clampi(value, 0, 3)
var grazes := 0
var prep := 0.
var immune := 0.
var notice := 0.
var active := false
var age := 0.
var velocity := Vector3.ZERO
var previous := Vector3.ZERO
var level := 0.
var warning := 0.
var moon_cd := 0.
var survival_left := SURVIVAL_DURATION
var darkness_level := 0.0
var pounce_cd := 6.5
var pounce_state := 0
var pounce_timer := 0.0
var pounce_dir := Vector3.FORWARD
var pounce_hit := false
var pounce_trail_cd := 0.0

func _ready() -> void:
	add_child(actor)
	actor.add_child(callout)
	callout.text = "露米娅"
	callout.font = preload("res://scripts/mobile/NativeHud.otf")
	callout.font_size = 52
	callout.outline_size = 10
	callout.pixel_size = .010
	callout.position.y = 1.65
	callout.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	callout.modulate = Color("#f9dbd5")
	callout.outline_modulate = Color("#30223e")
	callout.hide()
	add_child(field)
	add_child(patterns)
	add_child(dome)
	add_child(crystal)
	var bubble := SphereMesh.new()
	bubble.radius=1.
	bubble.height=2.
	bubble.radial_segments=48
	bubble.rings=18
	dome.mesh=bubble
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://boss/rumia/twilight.gdshader")
	dome.material_override=mat
	dome.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crystal.mesh=preload("res://scripts/boss/cirno_pose.gd").crystal()
	var gem:=StandardMaterial3D.new()
	gem.albedo_color=Color("#7350b8")
	gem.emission_enabled=true
	gem.emission=Color("#9654e1")
	gem.emission_energy_multiplier=1.35
	crystal.material_override=gem
	crystal.hide()
	# Phase 6: player-view screen-space radial gradient darkness centered on Marisa (1-meter visibility)
	darkness_layer.layer = 2
	darkness_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	darkness_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	darkness_mat.shader = preload("res://shaders/boss/darkness_screen.gdshader")
	darkness_rect.material = darkness_mat
	darkness_rect.hide()
	darkness_layer.add_child(darkness_rect)
	add_child(darkness_layer)
	# Phase 2+ pounce crimson warning rail
	var rail := CylinderMesh.new()
	rail.top_radius = 1.0
	rail.bottom_radius = 1.0
	rail.height = 1.0
	rail.radial_segments = 10
	pounce_line.mesh = rail
	pounce_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pounce_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pounce_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pounce_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pounce_mat.albedo_color = Color(1.0, 0.18, 0.34, 0.65)
	pounce_line.material_override = pounce_mat
	pounce_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pounce_line.hide()
	add_child(pounce_line)

func configure(scene: Node,caster: Node) -> void:
	world=scene
	combat=caster
	patterns.field=field
	field.cancel_sink=combat.pool.cancel_points
	routine.configure(world.geo, clock_time())
	home=routine.forest
	dome.position=home-Vector3.UP*9.
	dome.scale=Vector3(RADIUS,34.,RADIUS)
	dome.hide()
	level=0.
	reset()
	crystal.visible=world.pack.dusk_drops>0
	crystal.position=world.pack.dusk_pos
	moon_cd=0.

func reset() -> void:
	active=false
	rematch_difficulty=0
	patterns.difficulty=0
	pounce_combo=0
	hp=MAX_HP
	phase=1
	grazes=0
	prep=0.
	immune=0.
	notice=0.
	age=0.
	velocity=Vector3.ZERO
	survival_left=SURVIVAL_DURATION
	darkness_level=0.0
	pounce_cd=6.5
	pounce_state=0
	pounce_timer=0.0
	pounce_hit=false
	darkness_rect.hide()
	pounce_line.hide()
	if world != null:
		duty.reset(world,actor)
		actor.position = routine.neutral_point(0.,world.geo) if defeated_once() else routine.point(world.geo)
		home = routine.forest
		dome.position = home-Vector3.UP*9.
	patterns.reset()

func hud_caption() -> String:
	if phase == 6:
		return "暗符「Demarcation」 · 黑暗中存活 %.1f 秒" % maxf(0.0, survival_left)
	var spell: String = SPELLS[phase] if phase % 2 == 0 else "非符 · %d" % ((phase + 1) / 2)
	return spell if notice > 0. else ""

func hud_hp() -> int:
	if phase == 6:
		return roundi(maxf(0.0, survival_left) * 10.0)
	return hp

func hud_max_hp() -> int:
	if phase == 6:
		return roundi(SURVIVAL_DURATION * 10.0)
	return MAX_HP * health_factor()

func health_factor() -> int:
	return maxi(1,rematch_difficulty)

func is_targetable() -> bool:
	return active and actor.visible and phase < 6

func revive() -> void:
	reset()
	routine.configure(world.geo, clock_time())
	actor.position = routine.neutral_point(0.,world.geo) if defeated_once() else routine.point(world.geo)
	duty.reset(world,actor)
	message("露米娅恢复了元气 · "+whereabouts())

func clock_time() -> float:
	return fposmod(world.world_time,Routine.Clock.SECONDS) if world.lighting_preview<0 else Routine.Clock.PREVIEW_TIMES[world.lighting_preview]

func whereabouts() -> String:
	if not duty.present(): return "白天隔日回到湖南岸，午夜在魔法森林入口"
	if world != null and not world.pack.rumia_met_day and not defeated_once():
		return "白天在雾之湖南岸看湖（先与她对话，午夜才会开战）"
	if routine.progress<=.0001: return "在雾之湖南岸看湖"
	if routine.progress>=.9999: return "在魔法森林入口上空"
	return "正在森林与湖岸之间飞行"

func can_talk() -> bool:
	return world!=null and duty.present() and not defeated_once() and actor.visible and not active and not combat.encounter.active and not Routine.night(clock_time()) and routine.progress<=.0001

func talk() -> void:
	if not can_talk() or talk_wait>0.:return
	talk_wait=.8
	var first_meet: bool = not world.pack.rumia_met_day
	world.pack.rumia_met_day = true
	world._sync_journal()
	if first_meet:
		message(routine.dialogue() + "（已结识露米娅 · 夜晚将现身魔法森林入口）")
	else:
		message(routine.dialogue())

func defeated_once() -> bool:
	return world != null and world.pack.quest_flags.get("rumia_defeated",false) == true

func can_rematch() -> bool:
	return duty.present() and defeated_once() and not world.pack.rest_seconds.has("rumia") and actor.visible and not combat.current_boss().active

func begin_rematch(difficulty: int) -> void:
	if difficulty < 1 or difficulty > 3 or not can_rematch(): return
	var here := actor.position
	reset()
	actor.position = here
	rematch_difficulty = difficulty
	patterns.difficulty = difficulty
	hp = MAX_HP * health_factor()
	# The fight is local to where she accepted, even at the lake. The
	# initial offset anchors the orbit without snapping the NPC elsewhere.
	rematch_center = here - (routine.orbit()-routine.forest)*.64
	dome.position = rematch_center-Vector3.UP*9.
	pounce_cd = patterns.spell_period(6.5)
	_begin()

func battle_orbit() -> Vector3:
	if rematch_difficulty <= 0:
		return routine.orbit()
	var point := rematch_center + (routine.orbit()-routine.forest)*.64
	point.y = maxf(point.y,world.geo.height(Vector2(point.x,point.z))+1.20)
	return point

func begin_battle() -> void:
	if active or defeated_once() or not duty.present() or not world.pack.rumia_met_day or not Routine.night(clock_time()): return
	_begin()

func _begin() -> void:
	active = true
	notice = 2.
	previous = combat.encounter.core()
	world._set_tour(false)
	combat.encounter.publish()

func message(text: String) -> void:
	if world.api:world.api.message(text)

func graze() -> void:
	grazes+=1
	combat.add_power(combat.graze_gain())
	combat.pulse_graze()
	combat.pool.burst(combat.encounter.core(),true)
	combat._sound("graze")

func strike() -> void:
	if not active or immune>0.:return
	if combat.shield_absorb(field):
		immune=1.
		return
	immune=1.15
	combat.pool.burst(combat.encounter.core(),true,true)
	var alive: bool = combat.take_hit(field, false)
	if not alive:
		reset()
		combat.cancel()
		world.respawn_at_last_circle("生命耗尽")

func damage(amount: int) -> void:
	if not active or prep>0. or phase==6 or amount<=0:return
	var floor_hp := (MAX_HP-phase*SEGMENT)*health_factor()
	hp=maxi(floor_hp,hp-amount)
	if hp!=floor_hp:return
	combat.spell_break(actor.position,field,false)
	patterns.reset()
	pounce_state=0
	pounce_combo=0
	pounce_line.hide()
	pounce_cd=patterns.spell_period(5.5)
	if phase<6:
		phase+=1
		prep=.5 if phase%2==0 else .25
		notice=2.6
		if phase % 2 == 0:
			combat._sound("spell_declare")
			if world.api: world.api.spellCutin("rumia", SPELLS[phase])
		if phase==6:
			survival_left=SURVIVAL_DURATION
			actor.hide()
			callout.hide()
			message("暗符「Demarcation」发动！四周陷入黑暗，露米娅隐入暗影——存活 30 秒即可获胜！")
	combat.encounter.publish()

func _finish_victory() -> void:
	var rematch := rematch_difficulty>0
	active=false
	rematch_difficulty=0
	patterns.difficulty=0
	pounce_combo=0
	darkness_level=0.0
	darkness_rect.hide()
	pounce_line.hide()
	actor.show()
	combat.spell_break(actor.position,field,true)
	patterns.reset()
	combat.pool.burst(actor.position,true,true)
	if rematch:
		actor.hide()
		world.pack.begin_rest("rumia")
		world._sync_journal()
		combat.encounter.publish()
		message("再战获胜 · 露米娅去休息了")
		return
	if world.pack.dusk_drops==0:
		world.pack.dusk_pos=actor.position
		crystal.position=actor.position
	world.pack.dusk_drops+=1
	crystal.show()
	actor.hide()
	world.pack.begin_rest("rumia")
	world.pack.mark_quest_flag("rumia_defeated")
	world.quests.on_flag_changed("rumia_defeated")
	world._sync_journal()
	combat.encounter.publish()
	message("熬过了 30 秒绝对黑暗！宵暗结界消散 · 露米娅留下了宵暗结晶")
	world.start_dialogue("rumia_outro", OUTRO_LINES)

func step(dt: float) -> void:
	var time := clock_time()
	# First fight remains anchored over the forest even across daybreak.
	# Daylight still gates the introduction, not her physical presence.
	var is_night := Routine.night(time) or (active and rematch_difficulty == 0)
	var met_day: bool = world.pack.rumia_met_day
	var defeated := defeated_once()
	var neutral := defeated and not active
	# Handle rewards, cooldowns and the fading ward even while away.
	var on_duty := true
	if not active and routine.speaking <= 0.:
		var destination := routine.forest if (is_night or time >= Routine.Clock.PHASE_ENDS[2] - Routine.TRAVEL_SECONDS) else routine.shore
		if duty.state == duty.State.AWAY and duty.expected(world) and not Schedule.migration_locked(world):
			routine.progress = 1.0 if destination == routine.forest else 0.0
			destination = routine.neutral_point(0.,world.geo) if defeated else routine.point(world.geo)
		on_duty = duty.advance(world,actor,destination,dt)
	if on_duty and not active and not Schedule.migration_locked(world):
		routine.travel(dt,time,true)
	callout.text = "露米娅 · 白天先到湖南岸打招呼" if is_night and not met_day and not defeated else "露米娅"
	talk_wait=maxf(0.,talk_wait-dt)
	moon_cd=maxf(0.,moon_cd-dt)
	warning=maxf(0.,warning-dt)
	var player: Vector3=combat.encounter.core()
	if crystal.visible:
		crystal.rotate_y(dt*1.7)
		var dist:=crystal.position.distance_to(player)
		if dist<12.:
			crystal.position=crystal.position.move_toward(player,dt*(9.+2.*(12.-dist)))
			if crystal.position.distance_to(player)<.85:
				if world.pack.store_item(Inv.DUSK):
					world.pack.dusk_drops-=1
					crystal.visible=world.pack.dusk_drops>0
					crystal.position=world.pack.dusk_pos
					world._sync_journal()
					message("获得宵暗结晶 · 可带到魔法森林炼药台")
					combat._sound("pickup")
				elif warning<=0.:
					warning=4.
					message("宵暗结晶暂时留在林间")
	var prior:=velocity
	var pose_charge := 0.
	if not on_duty:
		callout.hide()
		level=move_toward(level,0.,dt*1.8)
		dome.visible=level>.001
		if dome.visible: dome.material_override.set_shader_parameter("strength",level)
		if duty.travelling() and player.distance_squared_to(actor.position)<190.*190.:
			actor.animate(dt,duty.velocity,((duty.velocity-prior)/maxf(dt,.0001)).limit_length(30.),
				actor.position+duty.velocity,0.,0.,0.,false,false,0.)
		velocity = duty.velocity
		previous = player
		return
	if neutral:
		routine.advance_orbit(dt,false)
		var next_pos := routine.neutral_point(dt,world.geo)
		velocity=((next_pos-actor.position)/maxf(dt,.0001)).limit_length(18.)
		actor.position=next_pos
	elif ((is_night and routine.progress>=.9999) or rematch_difficulty>0) and pounce_state == 0:
		routine.advance_orbit(dt,active and prep>0.)
		var orbit_pos:=battle_orbit()
		velocity=((orbit_pos-actor.position)/maxf(dt,.0001)).limit_length(18.)
		actor.position=orbit_pos
	if not defeated and is_night and met_day and routine.progress>=.9999 and actor.visible and not active and not combat.current_boss().active and not world.dialogue_active and not world.overview and world.cinematic<=0. and player.distance_to(home)<=Routine.APPROACH_RADIUS:
		world.start_dialogue("rumia_intro", INTRO_LINES)
		return
	level=move_toward(level,1. if active else 0.,dt*1.8)
	if active or dome.visible:
		dome.visible=level>.001
		dome.material_override.set_shader_parameter("strength",level)
	# Phase 6: radial gradient darkness in player view centered on Marisa (1-meter visible radius)
	var dark_target := 1.0 if (active and phase == 6) else 0.0
	darkness_level = move_toward(darkness_level, dark_target, dt * 1.45)
	darkness_rect.visible = darkness_level > 0.005
	if darkness_rect.visible:
		var vp := get_viewport()
		var vp_size := vp.get_visible_rect().size if vp else Vector2(1280.0, 720.0)
		var aspect: float = maxf(0.4, vp_size.x / maxf(1.0, vp_size.y))
		var center_uv := Vector2(0.5, 0.5)
		var radius_uv_y := 0.16
		if world != null and is_instance_valid(world.cam):
			if world.pilot != null and world.pilot.first_person:
				center_uv = Vector2(0.5, 0.5)
				radius_uv_y = 0.24
			else:
				var screen_pt: Vector2 = world.cam.unproject_position(player)
				center_uv = Vector2(
					clampf(screen_pt.x / maxf(1.0, vp_size.x), 0.1, 0.9),
					clampf(screen_pt.y / maxf(1.0, vp_size.y), 0.1, 0.9)
				)
				var cam_dist: float = maxf(1.0, world.cam.global_position.distance_to(player))
				var half_h_m: float = cam_dist * tan(deg_to_rad(world.cam.fov * 0.5))
				radius_uv_y = clampf(1.0 / maxf(0.1, 2.0 * half_h_m), 0.09, 0.34)
		darkness_mat.set_shader_parameter("center_uv", center_uv)
		darkness_mat.set_shader_parameter("radius_uv_y", radius_uv_y)
		darkness_mat.set_shader_parameter("aspect", aspect)
		darkness_mat.set_shader_parameter("darkness", darkness_level)
		darkness_mat.set_shader_parameter("clock_time", age)
	var in_transit := not active and routine.progress>.0001 and routine.progress<.9999
	var distance_sq := player.distance_squared_to(actor.position)
	callout.visible=actor.visible and not active and (neutral or not in_transit) and distance_sq<105.*105. and distance_sq>4.5*4.5
	if callout.visible:callout.pixel_size=clampf(sqrt(distance_sq)*.00045,.003,.022)
	if not actor.visible and not (active and phase == 6):return
	if not active and not in_transit and distance_sq>190.*190.:
		if not is_night and not neutral:actor.position=routine.shore if routine.progress<.5 else routine.orbit()
		return
	age+=dt
	immune=maxf(0.,immune-dt)
	notice=maxf(0.,notice-dt)
	var at_shore := not active and not neutral and routine.progress<=.0001
	var goal:=routine.point(world.geo) if rematch_difficulty==0 else battle_orbit()
	if not in_transit and not is_night and not neutral and rematch_difficulty==0:
		if at_shore:goal.y+=.075*sin(age*1.3)
		else:goal+=Vector3(sin(age*.61)*1.1,sin(age*1.27)*.45,cos(age*.82)*.7)
	if active:
		var seat: Vector3=world.pilot.position
		var normalized_pos: Vector3=(seat-dome.position)/dome.scale
		var dist:=normalized_pos.length()
		if dist>.97:
			var next:=dome.position+(normalized_pos/dist)*minf(1.,lerpf(dist,.97,1.-exp(-dt*8.)))*dome.scale
			var correction:=next-seat
			if correction.length_squared()>.00001:
				world.pilot.position+=correction
				world.cam.position+=correction
				var normal: Vector3=(normalized_pos/dome.scale).normalized()
				world.pilot.velocity-=normal*maxf(0.,world.pilot.velocity.dot(normal))
				if warning<=0.:
					message("宵暗结界封锁中")
					warning=2.5
				player=combat.encounter.core()
		if prep>0.:
			prep=maxf(0.,prep-dt)
			var length := .5 if phase%2==0 else .25
			pose_charge=smoothstep(0.,length*.8,length-prep)
		else:
			if phase == 6:
				actor.hide()
				survival_left = maxf(0.0, survival_left - dt)
				if survival_left <= 0.0:
					_finish_victory()
					return
			else:
				_step_pounce(dt, player)
				if not active:return
				if pounce_state == 1:
					pose_charge = 1.0
			if pounce_state == 0:
				patterns.advance(dt,phase,actor.position,player,self)
			if phase==2:
				var ray_clock:=patterns.ray_time()
				pose_charge=maxf(pose_charge,.85*smoothstep(.08,.90,ray_clock)*(1.-smoothstep(3.15,3.65,ray_clock)))
			elif phase==6 and patterns.sequence==4:
				pose_charge=.86
		if active:patterns.field.step_enemy(dt,previous,player,self)
		if not active:return
	if not neutral and rematch_difficulty==0 and in_transit:
		velocity=(goal-actor.position)/maxf(dt,.0001)
		actor.position=goal
	elif not neutral and rematch_difficulty==0 and not is_night and pounce_state == 0:
		velocity=velocity.limit_length(22.).lerp((goal-actor.position)*2.5,1.-exp(-dt*4.4))
		actor.position+=velocity*dt
	if actor.visible and (active or distance_sq<190.*190.):
		var gaze:=player
		if (neutral or in_transit or (is_night and not active)) and velocity.length_squared()>1.:gaze=actor.position+velocity
		elif at_shore and routine.speaking<=0.:gaze=actor.position+Vector3(-4.,-.8,-12.)
		var release := smoothstep(0.,.82,patterns.gesture) if active else 0.
		var hand := 0. if phase in [2,6] else (1. if patterns.beat%2 else -1.)
		var pounce_weight := 1.0 if pounce_state == 2 else (0.45 if pounce_state == 1 else 0.0)
		actor.animate(dt,velocity.limit_length(18.),((velocity-prior)/maxf(dt,.0001)).limit_length(30.),
			gaze,pose_charge,release,hand,at_shore,at_shore and routine.speaking>0., pounce_weight)
	previous=player

## Phase 2-5 Pounce Attack: telegraphs with crimson rail, then lunges straight at Marisa.
func _step_pounce(dt: float, player: Vector3) -> void:
	if phase < 2 or phase >= 6:
		pounce_state = 0
		pounce_line.hide()
		return
	if pounce_state == 0:
		pounce_line.hide()
		pounce_cd -= dt
		if pounce_cd <= 0.0:
			pounce_state = 1
			pounce_timer = 0.0
			pounce_hit = false
			pounce_dir = actor.position.direction_to(player)
			if pounce_dir.is_zero_approx(): pounce_dir = Vector3.FORWARD
			message("⚠ 露米娅蓄力准备扑击冲撞！")
			combat._sound("charge")
		return
	pounce_timer += dt
	if pounce_state == 1:
		if pounce_timer < 0.62:
			var aim_dir := actor.position.direction_to(player)
			if not aim_dir.is_zero_approx():
				pounce_dir = pounce_dir.slerp(aim_dir, 1.0 - exp(-dt * 10.0)).normalized()
		var rail_len := 34.0
		var w := 0.14 + 0.07 * sin(pounce_timer * 32.0)
		var cross := pounce_dir.cross(Vector3.RIGHT if absf(pounce_dir.y) > 0.92 else Vector3.UP).normalized()
		pounce_line.transform = Transform3D(Basis(cross * w, pounce_dir * rail_len, cross.cross(pounce_dir) * w), actor.position + pounce_dir * (rail_len * 0.5))
		pounce_mat.albedo_color = Color(1.0, 0.15, 0.30, 0.45 + 0.35 * sin(pounce_timer * 26.0))
		pounce_line.show()
		velocity = -pounce_dir * 2.5
		_move_pounce(dt)
		if pounce_timer >= 0.80:
			pounce_state = 2
			pounce_timer = 0.0
			pounce_trail_cd = 0.0
			pounce_line.hide()
			combat._sound("spark")
	elif pounce_state == 2:
		var speed := 38.0
		var start := actor.position
		velocity = pounce_dir * speed
		_move_pounce(dt)
		pounce_trail_cd -= dt
		if pounce_trail_cd <= 0.0:
			pounce_trail_cd = 0.09
			patterns.ring(actor.position, pounce_dir, 6, pounce_timer * 3.0, 10.5, 6, -0.35)
		if not pounce_hit:
			var seg := actor.position - start
			var t := clampf((player - start).dot(seg) / maxf(0.0001, seg.length_squared()), 0.0, 1.0)
			var closest := start + seg * t
			if closest.distance_to(player) <= 1.05:
				pounce_hit = true
				strike()
				if not active: return
		if pounce_timer >= 0.72:
			pounce_state = 3
			pounce_timer = 0.0
	elif pounce_state == 3:
		var orbit_goal := battle_orbit()
		velocity = velocity.lerp((orbit_goal - actor.position) * 3.0, 1.0 - exp(-dt * 5.5)).limit_length(24.0)
		_move_pounce(dt)
		if pounce_timer >= 0.62:
			pounce_state = 0
			# The hardest fight has two clearly telegraphed lunges per
			# attack rather than twice the contact damage on one lunge.
			if rematch_difficulty==3 and pounce_combo==0:
				pounce_combo=1
				pounce_cd=1.0
			else:
				pounce_combo=0
				pounce_cd=patterns.spell_period(8.4 if phase < 4 else 7.2)


func _move_pounce(dt: float) -> void:
	var goal := actor.position+velocity*dt
	# A daytime rematch can begin far below the first encounter's airspace.
	# Project the dash onto the terrain floor before checking its hit sweep.
	if rematch_difficulty > 0:
		goal.y = maxf(goal.y,world.geo.height(Vector2(goal.x,goal.z))+1.10)
	actor.position=goal
