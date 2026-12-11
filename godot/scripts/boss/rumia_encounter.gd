extends Node3D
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
const SPELLS := ["","","月符「Moonlight Ray（月光）」","","夜符「Night Bird（夜雀）」","","暗符「Demarcation（边界线）」"]
var actor := Pose.new()
var field := preload("res://scripts/boss/ice_field.gd").new()
var patterns := Patterns.new()
var dome := MeshInstance3D.new()
var crystal := MeshInstance3D.new()
var world: Node
var combat: Node
var home: Vector3
var phase := 1
var hp := MAX_HP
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
	actor.visible=not world.pack.rest_seconds.has("rumia")
	crystal.visible=world.pack.dusk_drops>0
	crystal.position=world.pack.dusk_pos
	moon_cd=0.

func reset() -> void:
	active=false
	hp=MAX_HP
	phase=1
	grazes=0
	prep=0.
	immune=0.
	notice=0.
	age=0.
	velocity=Vector3.ZERO
	actor.position=routine.point(world.geo)
	patterns.reset()

func revive() -> void:
	reset()
	routine.configure(world.geo, clock_time())
	actor.position=routine.point(world.geo)
	actor.show()
	message("露米娅恢复了元气 · "+whereabouts())

func clock_time() -> float:
	return fposmod(world.world_time,Routine.Clock.SECONDS) if world.lighting_preview<0 else Routine.Clock.PREVIEW_TIMES[world.lighting_preview]

func whereabouts() -> String:
	if routine.progress<=.0001: return "在雾之湖南岸看湖"
	if routine.progress>=.9999: return "在魔法森林入口上空"
	return "正在森林与湖岸之间飞行"

func can_talk() -> bool:
	return world!=null and actor.visible and not active and not combat.encounter.active and not Routine.night(clock_time()) and routine.progress<=.0001

func talk() -> void:
	if not can_talk() or talk_wait>0.:return
	talk_wait=.8
	message(routine.dialogue())

func message(text: String) -> void:
	if world.api:world.api.message(text)

func graze() -> void:
	grazes+=1
	combat.add_power(combat.graze_gain())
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
		combat.hp=combat.MAX_HP
		combat.cancel()
		var safe: Vector3=world.geo.point(world.geo.forest_entry)
		if world.pilot.mounted:safe.y+=world.MODEL_CLEARANCE
		world.pilot.snap(safe,home)
		world._update_pilot_camera()
		combat._notify()
		combat.encounter.publish()
		message("生命耗尽，已在森林入口恢复")

func damage(amount: int) -> void:
	if not active or prep>0.:return
	hp=maxi(MAX_HP-phase*SEGMENT,hp-amount)
	if hp!=MAX_HP-phase*SEGMENT:return
	combat.spell_break(actor.position,field,phase==6)
	patterns.reset()
	if phase<6:
		phase+=1
		prep=.5 if phase%2==0 else .25
		notice=2.3
	else:
		active=false
		combat.pool.burst(actor.position,true,true)
		if world.pack.dusk_drops==0:
			world.pack.dusk_pos=actor.position
			crystal.position=actor.position
		world.pack.dusk_drops+=1
		crystal.show()
		actor.hide()
		world.pack.begin_rest("rumia")
		world._sync_journal()
		message("宵暗结界已消散 · 露米娅留下了宵暗结晶")
	combat.encounter.publish()

func step(dt: float) -> void:
	var time := clock_time()
	var is_night := Routine.night(time)
	routine.travel(dt,time)
	if active and not is_night:
		# At dawn both hit detection and the ward end before combat updates.
		var departure := actor.position
		reset()
		actor.position=departure
		combat.encounter.publish()
		message("天亮了。露米娅收起宵暗结界，向雾之湖飞去。")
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
					message("背包已满 · 宵暗结晶将留在林间")
	var prior:=velocity
	var pose_charge := 0.
	if is_night:
		routine.advance_orbit(dt,active and prep>0.)
		var orbit_pos:=routine.orbit()
		velocity=((orbit_pos-actor.position)/maxf(dt,.0001)).limit_length(18.)
		actor.position=orbit_pos
	if is_night and routine.progress>=.9999 and actor.visible and not active and not combat.encounter.active and not world.overview and world.cinematic<=0. and player.distance_to(home)<=Routine.APPROACH_RADIUS:
		active=true
		notice=2.
		previous=player
		world._set_tour(false)
	level=move_toward(level,1. if active else 0.,dt*1.8)
	if active or dome.visible:
		dome.visible=level>.001
		dome.material_override.set_shader_parameter("strength",level)
	var in_transit := routine.progress>.0001 and routine.progress<.9999
	var distance_sq := player.distance_squared_to(actor.position)
	callout.visible=actor.visible and not active and not in_transit and distance_sq<105.*105. and distance_sq>4.5*4.5
	if callout.visible:callout.pixel_size=clampf(sqrt(distance_sq)*.00045,.003,.022)
	if not actor.visible:return
	if not active and not in_transit and distance_sq>190.*190.:
		if not is_night:actor.position=routine.shore if routine.progress<.5 else routine.orbit()
		return
	age+=dt
	immune=maxf(0.,immune-dt)
	notice=maxf(0.,notice-dt)
	var at_shore := not active and routine.progress<=.0001
	var goal:=routine.point(world.geo)
	if not in_transit and not is_night:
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
			patterns.advance(dt,phase,actor.position,player,self)
			if phase==2:
				var ray_clock:=fposmod(patterns.elapsed,4.4)
				pose_charge=.85*smoothstep(.08,.90,ray_clock)*(1.-smoothstep(3.15,3.65,ray_clock))
			elif phase==6 and patterns.sequence==4:
				pose_charge=.86
		if active:patterns.field.step_enemy(dt,previous,player,self)
		if not active:return
	if in_transit:
		velocity=(goal-actor.position)/maxf(dt,.0001)
		actor.position=goal
	elif not is_night:
		velocity=velocity.limit_length(22.).lerp((goal-actor.position)*2.5,1.-exp(-dt*4.4))
		actor.position+=velocity*dt
	if active or distance_sq<190.*190.:
		var gaze:=player
		if (in_transit or (is_night and not active)) and velocity.length_squared()>1.:gaze=actor.position+velocity
		elif at_shore and routine.speaking<=0.:gaze=actor.position+Vector3(-4.,-.8,-12.)
		var release := smoothstep(0.,.82,patterns.gesture) if active else 0.
		var hand := 0. if phase in [2,6] else (1. if patterns.beat%2 else -1.)
		actor.animate(dt,velocity.limit_length(18.),((velocity-prior)/maxf(dt,.0001)).limit_length(30.),
			gaze,pose_charge,release,hand,at_shore,at_shore and routine.speaking>0.)
	previous=player
