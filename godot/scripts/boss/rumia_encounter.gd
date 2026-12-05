extends Node3D
const Pose = preload("res://scripts/boss/rumia_pose.gd")
const Patterns = preload("res://scripts/boss/dusk_patterns.gd")
const Inv = preload("res://scripts/player/flight_inventory.gd")
const CLEARING := Vector2(-3275.,1050.)
const RADIUS := 43.
const MAX_HP := 720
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
var life := 3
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
	home=world.geo.point(CLEARING)+Vector3.UP*5.3
	dome.position=home-Vector3.UP*3.3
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
	life=3
	grazes=0
	prep=0.
	immune=0.
	notice=0.
	age=0.
	velocity=Vector3.ZERO
	actor.position=home
	patterns.reset()

func revive() -> void:
	reset()
	actor.show()
	message("露米娅已在魔法森林恢复元气")

func message(text: String) -> void:
	if world.api:world.api.message(text)

func graze() -> void:
	grazes+=1
	combat.power=minf(4.,combat.power+.08)
	combat.pool.burst(combat.encounter.core(),true)
	combat._sound("graze")

func strike() -> void:
	if not active or immune>0.:return
	immune=1.5
	life-=1
	combat.pool.burst(combat.encounter.core(),true,true)
	if life==0:
		reset()
		combat.cancel()
		var safe: Vector3=world.geo.point(world.geo.forest_entry)
		if world.pilot.mounted:safe.y+=world.MODEL_CLEARANCE
		world.pilot.snap(safe,home)
		world._update_pilot_camera()
		message("已在森林入口恢复")

func damage(amount: int) -> void:
	if not active or prep>0.:return
	hp=maxi(MAX_HP-phase*120,hp-amount)
	if hp!=MAX_HP-phase*120:return
	patterns.reset()
	if phase<6:
		phase+=1
		prep=.7 if phase%2==0 else .33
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
	if world.overview or world.cinematic>0.:return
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
	if actor.visible and not active and not combat.encounter.active and player.distance_to(actor.position)<=35.:
		active=true
		notice=2.
		previous=player
		world._set_tour(false)
	level=move_toward(level,1. if active else 0.,dt*1.8)
	if active or dome.visible:
		dome.visible=level>.001
		dome.material_override.set_shader_parameter("strength",level)
	if not actor.visible or (not active and player.distance_squared_to(home)>190.*190.):return
	age+=dt
	immune=maxf(0.,immune-dt)
	notice=maxf(0.,notice-dt)
	var goal:=home+Vector3(sin(age*.61)*2.2,sin(age*1.27)*.45,cos(age*.82)*1.1)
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
		var width:=12. if phase==4 else 6.
		goal=home+Vector3(sin(age*.77)*width,2.6*sin(age*1.13),cos(age*.59)*5.)
		goal.y=maxf(goal.y,world._camera_floor(goal)+2.4)
		if prep>0.:
			prep=maxf(0.,prep-dt)
			goal=actor.position
		else:patterns.advance(dt,phase,actor.position,player,self)
		if active:patterns.field.step_enemy(dt,previous,player,self)
		if not active:return
	var prior:=velocity
	velocity=velocity.lerp((goal-actor.position)*2.5,1.-exp(-dt*4.4))
	actor.position+=velocity*dt
	actor.animate(dt,velocity,(velocity-prior)/maxf(dt,.0001),player,prep,patterns.gesture)
	previous=player
