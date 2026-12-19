extends Node3D
## One reusable blade, a tail of falling maples and the collectible share one batch.
const Inventory = preload("res://scripts/player/flight_inventory.gd")
const Wind = preload("res://scripts/boss/aya_wind.gd")
const Field = preload("res://scripts/boss/ice_field.gd")
const SPEED := 82.0
const RANGE := 144.0
const DAMAGE := 56
const HALF_WIDTH := 2.15
const COOLDOWN := 4.0
const ATTRACT := 16.0
var combat: Node
var world: Node
var pack: RefCounted
var cooldown := 0.
var travel := 0.
var active := false
var at := Vector3.ZERO
var facing := Basis.IDENTITY
var struck := {}
var prior := {}
var feather := Vector3.ZERO
var pulling := false
var full := false
var clock := 0.
var batch: MultiMesh
var used := 0
var tag: Label3D
var camera_node: Node3D
var camera_label: Label3D
const CAMERA_LINES := [
	{"side":"left", "char":"marisa", "name":"雾雨魔理莎", "expr":"speechless", "expr_label":"惊讶", "text":"文文你的拍照机忘了……!（文文没听到）"},
	{"side":"left", "char":"marisa", "name":"雾雨魔理莎", "expr":"normal", "text":"算了，既然她没发现·…（笑），那就自己拿来玩一会吧。"}
]

func configure(owner_combat: Node) -> void:
	combat=owner_combat
	world=combat.stage
	pack=world.pack
	reset_cast()
	cooldown=0.
	pulling=false
	full=false
	if camera_node: camera_node.hide()
	if camera_label: camera_label.hide()
	if (pack.amounts[Inventory.TENGU_CAMERA] == 0 and pack.camera_drop == Vector3.ZERO
			and (pack.quest_flags.has("aya_defeated") or pack.quest_flags.has("aya_rewarded"))):
		# Pre-0.23 players needn't repeat six phases. Keep the new pickup in front of them.
		pack.camera_drop = world.pilot.position + Vector3.UP - world.pilot.aiming.z*3.
	feather=pack.feather_pos
	if pack.feather_drops>0 and feather==Vector3.ZERO:
		feather=world.pilot.position+Vector3.UP
		pulling=true
	if batch:
		batch.visible_instance_count=0
		tag.hide()

func _prepare() -> void:
	if batch:return
	var plane:=QuadMesh.new()
	plane.size=Vector2(2.,2.)
	batch=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=plane
	batch.instance_count=48
	batch.visible_instance_count=0
	var node:=MultiMeshInstance3D.new()
	node.multimesh=batch
	node.layers=Field.PROJECTILE_LAYER
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material:=ShaderMaterial.new()
	material.shader=preload("res://shaders/boss/maple_gale.gdshader")
	node.material_override=material
	add_child(node)
	tag=Label3D.new()
	tag.text="天狗疾风羽"
	tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate=Color("#baffed")
	tag.font_size=40
	tag.outline_size=8
	tag.pixel_size=.008
	tag.layers=Field.PROJECTILE_LAYER
	tag.hide()
	add_child(tag)

func drop(pos: Vector3) -> void:
	# These keys are persisted before the epilogue, including a full bag or reload.
	pack.mark_quest_flag("aya_rewarded")
	if pack.amounts[Inventory.TENGU_CAMERA] == 0 and pack.camera_drop == Vector3.ZERO:
		pack.camera_drop = pos+Vector3(1.6,.25,.65)
	pack.feather_drops+=1
	pack.feather_pos=pos
	feather=pos
	pulling=false
	full=false

func _camera_pickup(dt: float) -> void:
	var target: Vector3 = combat.encounter.core()
	var distance: float = pack.camera_drop.distance_to(target)
	if distance > 160.:
		if camera_node: camera_node.hide()
		if camera_label: camera_label.hide()
		return
	if not camera_node:
		camera_node = Node3D.new()
		preload("res://scripts/player/tengu_camera.gd").decorate(camera_node)
		add_child(camera_node)
		camera_node.scale = Vector3.ONE * 3.
		camera_label = Label3D.new()
		camera_label.font = preload("res://scripts/ui/JourneyUI.otf")
		camera_label.text = Inventory.ITEMS[Inventory.TENGU_CAMERA]
		camera_label.font_size = 42
		camera_label.outline_size = 10
		camera_label.pixel_size = .009
		camera_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		camera_label.modulate = Color("#ffdd91")
		add_child(camera_label)
	camera_node.show()
	camera_label.show()
	camera_node.rotation.y = clock*1.5
	camera_node.global_position = pack.camera_drop + Vector3.UP*(.20+.12*sin(clock*2.7))
	camera_label.global_position = camera_node.global_position+Vector3.UP*.55
	if world.dialogue_active or world.paused or combat.current_boss().active: return
	if distance < 8.:
		pack.camera_drop = pack.camera_drop.move_toward(target, dt*11.)
		if pack.camera_drop.distance_to(target) < .68:
			pack.camera_drop = Vector3.ZERO
			camera_node.hide()
			camera_label.hide()
			pack.store_item(Inventory.TENGU_CAMERA)
			combat.pool.burst(target,true,true)
			combat._sound("pickup")
			world._sync_journal()
			world.start_dialogue("tengu_camera",CAMERA_LINES)

func _collect(dt: float) -> void:
	var target: Vector3=combat.encounter.core()
	if not pulling and feather.distance_squared_to(target)<=ATTRACT*ATTRACT:pulling=true
	if pulling:
		if feather.distance_to(target)>95. and not full:
			pulling=false
			feather=pack.feather_pos
			return
		feather=feather.move_toward(target,dt*58.)
		if feather.distance_to(target)<.85:
			var received:=0
			while pack.feather_drops>0 and pack.store_item(Inventory.FEATHER):
				pack.feather_drops-=1
				received+=1
			if received>0:
				combat.pool.burst(target,true,true)
				combat._sound("pickup")
				pack.feather_pos=target if pack.feather_drops else Vector3.ZERO
				world._sync_journal()
				if world.api:world.api.message("获得天狗疾风羽 × %d · 可在魔法阵炼制"%received)
			if pack.feather_drops>0 and not full:
				if world.api:world.api.message("天狗疾风羽仍在原地 · 靠近即可收取")
				full=true
			if not pack.feather_drops:
				full=false
				pulling=false
				return
	elif feather.distance_squared_to(target)>135.*135.:return
	if full:return
	_prepare()
	var p:=feather+Vector3.UP*(.24+.15*sin(clock*2.8))
	var spin:=Basis(Vector3.UP,clock*2.4)
	_quad(p,spin*Basis(Vector3.BACK,-.42),Vector3(.43,.85,1.),2,1.)
	_quad(p,spin*Basis(Vector3.BACK,-.42)*Basis(Vector3.UP,PI*.5),Vector3(.10,.81,1.),2,.7)
	_quad(p-Vector3.UP*.68, Basis(Vector3.RIGHT,PI*.5)*Basis(Vector3.BACK,clock),Vector3.ONE*.96,3,.92)
	for i in 6:
		var a:=i*TAU/6.+clock*1.9
		_quad(p+Vector3(.68*cos(a),.57*sin(2.*a+clock),.68*sin(a)),Wind.frame(p-world.cam.global_position),Vector3.ONE*.112,1,.8)
	tag.position=p+Vector3.UP*1.04
	tag.show()

func ready_to_cast() -> bool:
	return pack.wind_unlocked and pack.is_skill_equipped("wind") and cooldown<=.00001 and not active

func reset_cast() -> void:
	active=false
	struck.clear()
	prior.clear()
	travel=0.

func cast(origin: Vector3,dir: Vector3) -> void:
	if not ready_to_cast():return
	_prepare()
	reset_cast()
	cooldown=COOLDOWN
	active=true
	at=origin
	facing=Wind.frame(dir)*Basis(Vector3.BACK,-.31)
	for target: Node3D in combat.ice_targets():
		prior[target.get_instance_id()]=combat.target_point(target)

# The visible crescent is a parabola. Sweep both the target and the blade between
# ticks, measuring distance to 8 segments so the empty corners are harmless.
static func distance_to_arc(a: Vector3,b: Vector3) -> float:
	var nearest:=INF
	var p:=Vector3(-HALF_WIDTH,-.61,0.)
	for i in range(1,9):
		var x:=float(i)*.25-1.
		var q:=Vector3(HALF_WIDTH*x,.49-1.10*x*x,0.)
		nearest=minf(nearest,Wind._section(a,b,p,q))
		p=q
	return nearest

func _sweep(from: Vector3,to: Vector3) -> void:
	var boss: Node=combat.current_boss()
	for target: Node3D in combat.ice_targets():
		var id:=target.get_instance_id()
		if struck.has(id):continue
		var p: Vector3=combat.target_point(target)
		var last: Vector3=prior.get(id,p)
		prior[id]=p
		var a:=(last-from)*facing
		var b:=(p-to)*facing
		if Wind.sweep(a,b)>3.75:continue
		var is_boss: bool=boss.active and target==boss.actor
		var radius:=.62
		if is_boss:radius=combat.boss_hit_radius(boss)
		var dist:=distance_to_arc(a,b)
		if dist>radius+.105:continue
		var collision: Dictionary=combat.terrain.solid_hit(from,p)
		if not collision.is_empty() and from.distance_to(collision.position)+radius<from.distance_to(p):continue
		struck[id]=true
		var hit: Dictionary={"position":p}
		if is_boss: hit["boss"]=true
		elif combat.targets.has(target): hit["target"]=target
		else: hit["wild"]=target
		combat._hit(hit,DAMAGE)
		if world.dialogue_active:
			active=false
			return

func _advance_blade(dt: float) -> void:
	var amount:=minf(SPEED*dt,RANGE-travel)
	var end:=at-facing.z*amount
	var solid: Dictionary=combat.terrain.solid_hit(at,end)
	if not solid.is_empty():end=solid.position
	world.meadow_state.gust(at,end,true)
	_sweep(at,end)
	travel+=amount
	at=end
	if not solid.is_empty() or travel>=RANGE-.001 or not active:
		if not solid.is_empty():combat.pool.burst(at,true)
		reset_cast()
		return
	var lite: bool=world.mobile or world.low
	# Translucent arc echoes, trailing wind vortex rings, and denser maple confetti.
	for i in (3 if lite else 6):
		var back:=minf(travel,.55*i)
		var size_k := 1.0 + 0.08 * i
		_quad(at+facing.z*back,facing,Vector3(HALF_WIDTH*size_k,size_k,1.),0,1. if i==0 else .34/sqrt(float(i)))
	for r_i in (1 if lite else 2):
		var ring_back := minf(travel, 0.8 + 1.6 * r_i)
		var spin_r := Basis(Vector3.BACK, clock * (6.0 - 2.0 * r_i))
		_quad(at + facing.z * ring_back, facing * spin_r, Vector3.ONE * (1.25 + 0.35 * r_i), 3, 0.55 - 0.18 * r_i)
	var n:=10 if lite else 22
	for i in n:
		var t:=fposmod(travel*.095+float(i)/n,1.)
		var x:=sin(i*2.41+t*.6)
		var p:=at+facing*Vector3(x*2.05,.47-x*x+.52*sin(i*1.8+t*5.),minf(travel,.19+t*7.2))
		_quad(p,facing*Basis(Vector3.BACK,i+t*5.),Vector3.ONE*(.12+.09*absf(x)),1,1.-t*t)

func _quad(p: Vector3, axes: Basis, size: Vector3, style: int, alpha: float) -> void:
	batch.set_instance_transform(used,Transform3D(axes.scaled_local(size),p))
	batch.set_instance_custom_data(used,Color(style,alpha,0.,0.))
	used+=1

func advance(dt: float) -> void:
	cooldown=maxf(0.,cooldown-dt)
	if not active and pack.feather_drops<=0 and used==0 and pack.camera_drop==Vector3.ZERO:return
	clock+=dt
	used=0
	if tag:tag.hide()
	if pack.feather_drops>0:_collect(dt)
	if pack.camera_drop!=Vector3.ZERO:_camera_pickup(dt)
	if active:_advance_blade(dt)
	if batch:batch.visible_instance_count=used
