extends Node3D
## Rumia 3D Touhou danmaku patterns tuned for planar-sheet readability,
## clear diamond Night Bird weave, and fair Demarcation rhythm while preserving
## every rematch density and peak-bullet contract.
const Field = preload("res://scripts/boss/ice_field.gd")
var field: Field
var elapsed := 0.
var next := 0.
var beat := 0
var sequence := 0
var gesture := 0.
var aim := Vector3.FORWARD
var beams: Array[MeshInstance3D] = []
var grazed := [false,false,false,false]
var difficulty := 0
var frozen_wave := false
const RAY_CYCLE := 4.4
const RAY_APPEAR := .92
const RAY_HOT_END := 3.65

func _ready() -> void:
	for i in 4:
		var beam := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius=1.
		mesh.bottom_radius=1.
		mesh.height=1.
		mesh.radial_segments=12
		beam.mesh=mesh
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://boss/rumia/ray.gdshader")
		beam.material_override=mat
		beam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beam)
		beam.hide()
		beams.append(beam)

func reset() -> void:
	elapsed=0.
	next=.12
	beat=0
	sequence=0
	gesture=0.
	for beam in beams:beam.hide()
	field.clear_enemy()

func density(count: int) -> int:
	return roundi(float(count) * (2.0 if difficulty == 3 else (1.5 if difficulty == 2 else 1.0)))

func spell_period(base: float) -> float:
	return base * (.75 if difficulty == 3 else (.90 if difficulty == 2 else 1.0))

func ray_cycle() -> float:
	# Shorter cooldown and sweep, but always the same telegraph to read.
	return RAY_APPEAR + spell_period(RAY_CYCLE - RAY_APPEAR)

func ray_time() -> float:
	var t := fposmod(elapsed,ray_cycle())
	return t if t < RAY_APPEAR else RAY_APPEAR + (t-RAY_APPEAR)/(spell_period(1.))

func emit(at: Vector3, direction: Vector3, speed: float, tint: int, curve := .0) -> void:
	var index := field.enemy.count
	field.emit(at, direction, speed, tint, curve)
	# Clearing distant, spent rematch shots keeps the existing 1024-bullet
	# simulation budget, including while a doubled volley is being emitted.
	if difficulty >= 2 and field.enemy.count > index:
		field.enemy.lifetimes[index] = 4.30 if frozen_wave else (3.42 if difficulty == 3 else 4.40)

func ring(at: Vector3, facing: Vector3, count: int, angle: float, velocity: float, colour: int, drift:=0.) -> void:
	count = density(count)
	var axis:=facing.normalized()
	var right:=axis.cross(Vector3.UP)
	if right.length_squared()<.001:right=Vector3.RIGHT
	right=right.normalized()
	var up:=right.cross(axis)
	for i in count:
		var t:=angle+TAU*i/count
		emit(at,(up*sin(t)+right*cos(t)+axis*drift).normalized(),velocity,colour)

func fan(at: Vector3, facing: Vector3, count: int, spread: float, speed: float, tint: int, curve:=0., pitch:=0.) -> void:
	var right := facing.cross(Vector3.UP)
	if right.length_squared() < .001: right = Vector3.RIGHT
	right = right.normalized()
	var base_dir := facing.rotated(right, pitch)
	var expanded := density(count)
	var spacing := spread
	if expanded > count:
		spacing *= float(count - 1)/float(expanded - 1) * 1.18
	for i in expanded: emit(at,base_dir.rotated(Vector3.UP,(i-(expanded-1)*.5)*spacing),speed,tint,curve)

func advance(dt: float, phase: int, at: Vector3, player: Vector3, boss: Node) -> void:
	elapsed+=dt
	next-=dt
	gesture=move_toward(gesture,0.,dt*2.6)
	var facing:=at.direction_to(player)
	if phase==2:
		moon_rays(dt,at,facing,player,boss)
		if not boss.active:return
	if phase==6:
		boundary(at,facing)
		return
	if next>0.:return
	beat+=1
	gesture=1.
	match phase:
		1:
			# Non-spell 1: crisp planar aimed fan + contrasting ornamental pitched wing + calm geometric ring.
			next=.60
			fan(at,facing,9,.125,13.4,6+beat%3,0.,0.)
			fan(at,facing,5,.15,12.2,6+(beat+1)%3,0.,.22 if beat%2 else -.22)
			if beat%2==0:ring(at,Vector3.UP,26,beat*.20,10.8,6+beat%3,facing.y*.62)
		2:
			# 月符「Moonlight Ray」: luminous pearl halo aligned smoothly with the sweeping rays.
			next=spell_period(.74)
			ring(at,facing,24,beat*.21,11.2,11,1.72)
			fan(at,facing,5,.115,13.8,11)
		3:
			# Non-spell 2: clean alternating odd/even green/gold fans + wide ornamental wings + planar ring.
			next=.58
			fan(at,facing.rotated(Vector3.UP,.085 if beat%2 else -.085),11,.13,13.6,8)
			fan(at,facing,7,.155,12.4,8,0.,.24)
			fan(at,facing,7,.155,12.4,9,0.,-.24)
			if beat%2==0:ring(at,Vector3.UP,28,beat*.17,10.6,9,facing.y*.58)
		4:
			# 夜符「Night Bird」: Iconic criss-crossing sapphire/indigo wings forming clean diamond lanes!
			next=spell_period(.52)
			var side:=1. if beat%2 else -1.
			var count := density(13)
			for i in count:
				var arc:=float(i)/float(count-1)
				var shot:=facing.rotated(Vector3.UP,side*(.08+arc*.94))
				# Primary wing stays coherent on player's dodging sheet; echo wing arches visibly above for 3D beauty.
				emit(at,shot,11.6+arc*2.6,7 if beat%2 else 12,-side*.11)
				emit(at,(shot+Vector3.UP*(.22+.12*sin(arc*PI))).normalized(),11.2+arc*2.0,12,side*.085)
			for i in density(2):
				var spread := lerpf(.13,-.13,float(i)/float(maxi(1,density(2)-1)))
				emit(at,facing.rotated(Vector3.UP,spread),13.4,13)
			if beat%2==0: fan(at,facing,5,.12,13.6,10)
		5:
			# Non-spell 3: Keep exact rematch bullet budget (24+22+9/8 at 0.42s) with clean planar diamond-weave rhythm.
			next=.42
			ring(at,Vector3.UP.rotated(Vector3.RIGHT,.22),24,beat*.31,11.4,10,facing.y*.48)
			ring(at,Vector3.UP.rotated(Vector3.RIGHT,-.22),22,-beat*.28,10.6,6,facing.y*.48)
			if beat%2:fan(at+Vector3.UP*.50,facing,9,.11,13.8,10)
			else:fan(at-Vector3.UP*.50,facing,8,.12,13.2,7)

func moon_rays(dt: float, at: Vector3, facing: Vector3, player: Vector3, boss: Node) -> void:
	var t := ray_time()
	if t < RAY_APPEAR:
		aim=facing if elapsed<=dt else aim.slerp(facing,1.-exp(-dt*15.)).normalized()
		grazed.fill(false)
	for i in beams.size():
		var side := -1. if i % 2 == 0 else 1.
		var extra := i >= 2
		var beam := beams[i]
		beam.visible = t < RAY_HOT_END and i < density(2)
		if not beam.visible: continue
		var side_axis := aim.cross(Vector3.UP).normalized()
		var sweep := lerpf(.54,-.04,smoothstep(RAY_APPEAR,3.45,t))
		var d := aim.rotated(Vector3.UP,side*sweep)
		var a := at+side_axis*side*1.2
		if extra:
			# Distinct vertical strata, rather than coincident damage rays.
			var ray_axis := side_axis if not side_axis.is_zero_approx() else Vector3.RIGHT
			d = d.rotated(ray_axis,side*.24)
			a += Vector3.UP * side * .30
		var hot := t >= RAY_APPEAR
		var width:=.72 if hot else .08
		var cross_axis:=d.cross(Vector3.RIGHT if absf(d.y)>.92 else Vector3.UP).normalized()
		beam.transform=Transform3D(Basis(cross_axis*width,d*83.,cross_axis.cross(d)*width),a+d*41.5)
		beam.material_override.set_shader_parameter("power",1. if hot else .35)
		var nearest:=a+d*clampf((player-a).dot(d),0.,83.)
		var distance:=nearest.distance_to(player)
		if hot and distance <= Field.NEAR_RADIUS:
			field.nearby_fire = true
		if hot and distance <= width + Field.HIT_RADIUS:
			boss.strike()
			if not boss.active:return
		elif hot and distance <= width + Field.GRAZE_RADIUS and not grazed[i]:
			grazed[i]=true
			boss.graze()

func boundary(at: Vector3, facing: Vector3) -> void:
	# 暗符「Demarcation」: Readable planar center tier + ornamental tilted tiers; crisp freeze telegraph then 11.0 m/s split!
	var t := elapsed/spell_period(1.)
	if sequence<3 and t>=sequence*.34+.08:
		frozen_wave = true
		for tier in 3:
			var tilt := (tier - 1.0) * .36
			var normal := Vector3.UP.rotated(Vector3.RIGHT, tilt)
			ring(at, normal, 28 + 2 * tier, sequence * .15 + tier * .10, 10.0 + sequence * .85, 6 + sequence)
		frozen_wave = false
		sequence+=1
		gesture=1.
	elif sequence==3 and t>=1.85:
		var pool:=field.enemy
		for i in pool.count:
			pool.ground[i]=1. if i%2 else -1.
			pool.velocities[i]=pool.velocities[i].normalized()*.001
		field.boundary_frozen=true
		sequence=4
	elif sequence==4 and t>=2.55:
		var pool:=field.enemy
		for i in pool.count:
			pool.velocities[i]=pool.velocities[i].normalized().rotated(Vector3.UP,pool.ground[i]*1.18)*11.0
			pool.ground[i]=0.
		field.boundary_frozen=false
		sequence=5
		gesture=1.
	elif sequence>=5 and sequence<=10 and t>=2.70+(sequence-5)*.38:
		var first:=field.enemy.count
		fan(at,facing,9,.11,13.4,7)
		if difficulty <= 1:
			for i in range(first,field.enemy.count):field.enemy.lifetimes[i]=5.5
		sequence+=1
		gesture=1.
	if t>=6.0:
		elapsed=0.
		sequence=0
