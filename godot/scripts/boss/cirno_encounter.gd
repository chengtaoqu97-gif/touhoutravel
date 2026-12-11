extends Node3D
const Pose = preload("res://scripts/boss/cirno_pose.gd")
const Field = preload("res://scripts/boss/ice_field.gd")
const Patterns = preload("res://scripts/boss/ice_patterns.gd")
const Barrier = preload("res://scripts/boss/lake_barrier.gd")
const Inventory = preload("res://scripts/player/flight_inventory.gd")
const MAX_HP := 1320
const SEGMENT := 220
const SPELLS := ["","","雪符「暴风雪」","","冻符「完美冻结」","","雹符「雪暴」"]
var stage: Node
var combat: Node
var actor := Pose.new()
var field := Field.new()
var patterns := Patterns.new()
var barrier := Barrier.new()
var reward := MeshInstance3D.new()
var wave := MeshInstance3D.new()
var home := Vector3.ZERO
var center := Vector3.ZERO
var last_player := Vector3.ZERO
var velocity := Vector3.ZERO
var clock := 0.
var active := false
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
	actor.visible = not stage.pack.rest_seconds.has("cirno")
	last_player = core()
	hud.clear()
	publish()

func core() -> Vector3:
	return stage.pilot.rider_visual.waist_position()

func reset_fight() -> void:
	active = false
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
	patterns.reset()
	actor.animate(1./60.,Vector3.ZERO,Vector3.ZERO,core(),0,0.,patterns)

func return_to_lake() -> void:
	reset_fight()
	actor.show()
	last_player = core()
	publish()
	announce("琪露诺已在雾之湖恢复元气")

func announce(text: String) -> void:
	if stage.api:stage.api.message(text)

func begin() -> void:
	stage._set_tour(false)
	active = true
	last_player = core()
	notice = 2.
	publish()

func damage(amount: int) -> void:
	if not active or prep > 0. or amount<=0:return
	var threshold := MAX_HP-phase*SEGMENT
	hp = maxi(threshold,hp-amount)
	if hp>threshold:return
	combat.spell_break(actor.position,field,phase==6)
	patterns.reset()
	if phase==6:
		active = false
		actor.hide()
		for i in 7:
			var dir := Vector3(cos(TAU*i/7.),.3,sin(TAU*i/7.))
			combat.pool.burst(actor.position+dir*.86,true,true)
		wave_age = 0.
		wave.position = actor.position
		stage.pack.begin_rest("cirno")
		if not stage.pack.crystal_pending:
			reward.position = Vector3(actor.position.x,1.65,actor.position.z)
			stage.pack.crystal_pos = reward.position
		stage.pack.pending_crystals += 1
		reward.show()
		stage._sync_journal()
		announce("冰晶落在湖面上 · 琪露诺将在一个昼夜后恢复元气")
	else:
		phase += 1
		flight_time = 0.
		notice = 2.3
		prep = .5 if phase%2==0 else .25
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
		combat.hp = combat.MAX_HP
		combat.cancel()
		combat.pool.clear()
		field.friendly.count = 0
		field.friendly.publish_bounds()
		var seat: Vector3 = stage.geo.point(stage.geo.lake_spawn)
		seat.y = stage._camera_floor(seat)+(stage.MODEL_CLEARANCE if stage.pilot.mounted else 0.)
		stage.pilot.snap(seat,home)
		stage._update_pilot_camera()
		last_player = core()
		combat._notify()
		announce("生命耗尽，已在湖岸恢复 · 再靠近琪露诺可重新挑战")
	publish()

func graze() -> void:
	grazes += 1
	combat.add_power(combat.graze_gain())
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
		announce("背包已满 · 腾出一个位置即可拾取冰晶")

func step(dt: float) -> void:
	if stage.overview or stage.cinematic>0.:return
	ice_cd = maxf(0.,ice_cd-dt)
	notice = maxf(0.,notice-dt)
	immune = maxf(0.,immune-dt)
	var player := core()
	if field.friendly.count>0:field.step_friendly(dt,combat)
	if reward.visible:claim(dt,player)
	if active or barrier.level>0.:barrier.advance(dt,active)
	if actor.visible and (active or player.distance_squared_to(actor.position)<220.*220.):
		clock += dt
		if not active and not combat.rumia.active and player.distance_squared_to(actor.position)<=35.*35.:begin()
		var prior := velocity
		var goal := home+Vector3(sin(clock*.72)*2.7,sin(clock*1.43)*.47,sin(clock*1.44)*.85)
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
			field.step_enemy(dt,last_player,player,self)
			if not active:
				last_player = core()
				return
		var desired := ((goal-actor.position)*2.6).limit_length(54.)
		velocity = velocity.lerp(desired,1.-exp(-dt*4.8))
		actor.position += velocity*dt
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
	stage.music.select_battle("rumia" if dark.active else ("cirno" if active else ""))
	if not stage.api:return
	var label: String = SPELLS[phase] if phase%2==0 else "非符 · %d" % ((phase+1)/2)
	var cur_life: int = combat.hp if combat else 3
	var next := [active,hp,MAX_HP,phase,cur_life,grazes,label if notice>0. and active else "",stage.pack.ice_unlocked,ceili(ice_cd*10.)*.1]
	if dark.active:
		var spell: String=dark.SPELLS[dark.phase] if dark.phase%2==0 else "非符 · %d"%((dark.phase+1)/2)
		next=[true,dark.hp,dark.MAX_HP,dark.phase,cur_life,dark.grazes,spell if dark.notice>0. else "",stage.pack.ice_unlocked,ceili(ice_cd*10.)*.1]
	next.append_array(["露米娅" if dark.active else "琪露诺",stage.pack.moon_unlocked,ceili(dark.moon_cd*10.)*.1])
	if next==hud:return
	hud = next
	stage.api.bossState(next[0],next[1],next[2],next[3],next[4],next[5],next[6],next[7],next[8],next[9],next[10],next[11])
