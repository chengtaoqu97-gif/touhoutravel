extends Node3D
const Field = preload("res://scripts/boss/ice_field.gd")
var field: Field
var elapsed := 0.
var next := 0.
var beat := 0
var sequence := 0
var gesture := 0.
var aim := Vector3.FORWARD
var beams: Array[MeshInstance3D] = []
var grazed := [false,false]

func _ready() -> void:
	for i in 2:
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

func ring(at: Vector3, facing: Vector3, count: int, angle: float, velocity: float, colour: int, drift:=0.) -> void:
	var axis:=facing.normalized()
	var right:=axis.cross(Vector3.UP)
	if right.length_squared()<.001:right=Vector3.RIGHT
	right=right.normalized()
	var up:=right.cross(axis)
	for i in count:
		var t:=angle+TAU*i/count
		field.emit(at,(up*sin(t)+right*cos(t)+axis*drift).normalized(),velocity,colour)

func fan(at: Vector3, facing: Vector3, count: int, spread: float, speed: float, tint: int, curve:=0.) -> void:
	for i in count:field.emit(at,facing.rotated(Vector3.UP,(i-(count-1)*.5)*spread),speed,tint,curve)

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
			next=.86
			if beat%2:fan(at,facing,7,.12,10.,6+beat%3)
			else:ring(at,Vector3.UP,20,beat*.18,8.5,6+beat%3)
		2:
			next=1.08
			ring(at,facing,16,beat*.19,9.,11,1.8)
			fan(at,facing,1,0.,11.,11)
		3:
			next=.82
			fan(at,facing.rotated(Vector3.UP,.09 if beat%2 else -.09),9,.155,10.,8)
			fan(at,facing.rotated(Vector3.RIGHT,.12),6,.195,9.,8)
			if beat%2==0:ring(at,Vector3.UP,22,beat*.13,8.,9)
		4:
			next=.68
			var side:=1. if beat%2 else -1.
			for i in 8:
				var arc:=i/7.
				var shot:=facing.rotated(Vector3.UP,side*(.08+arc*.92))
				shot.y+=.28*sin(arc*PI)
				field.emit(at,shot,10.+arc*2.,7 if beat%2 else 12,-side*.135)
				field.emit(at,shot+Vector3.UP*.14,9.,12,side*.08)
			field.emit(at,facing,12.,13)
		5:
			next=.58
			ring(at,Vector3.UP.rotated(Vector3.RIGHT,.28),15,beat*.33,8.8,10)
			if beat%2:fan(at+Vector3.UP*.65,facing,5,.085,12.2,10)
			else:fan(at-Vector3.UP*.65,facing,4,.096,11.4,7)

func moon_rays(dt: float, at: Vector3, facing: Vector3, player: Vector3, boss: Node) -> void:
	var t:=fmod(elapsed,5.5)
	if t<1.15:
		aim=facing if elapsed<=dt else aim.slerp(facing,1.-exp(-dt*12.)).normalized()
		grazed[0]=false
		grazed[1]=false
	for i in 2:
		var side:=float(i*2-1)
		var beam:=beams[i]
		beam.visible=t<4.28
		if not beam.visible:continue
		var d:=aim.rotated(Vector3.UP,side*lerpf(.52,-.035,smoothstep(1.15,4.1,t)))
		var side_axis:=aim.cross(Vector3.UP).normalized()
		var a:=at+side_axis*side*1.2
		var hot:=t>=1.15
		var width:=.56 if hot else .068
		var cross_axis:=d.cross(Vector3.RIGHT if absf(d.y)>.92 else Vector3.UP).normalized()
		beam.transform=Transform3D(Basis(cross_axis*width,d*83.,cross_axis.cross(d)*width),a+d*41.5)
		beam.material_override.set_shader_parameter("power",1. if hot else .30)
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
	if sequence<3 and elapsed>=sequence*.43+.1:
		for tier in 2:
			var normal:=Vector3.UP.rotated(Vector3.RIGHT,(tier-.5)*.48)
			ring(at,normal,22+2*tier,sequence*.11+tier*.08,8.3+sequence*.8,6+sequence)
		sequence+=1
		gesture=1.
	elif sequence==3 and elapsed>=2.35:
		var pool:=field.enemy
		# Direction and parity travel with the bullet even if the pool swaps slots.
		for i in pool.count:
			pool.ground[i]=1. if i%2 else -1.
			pool.velocities[i]=pool.velocities[i].normalized()*.001
		field.boundary_frozen=true
		sequence=4
	elif sequence==4 and elapsed>=3.15:
		var pool:=field.enemy
		for i in pool.count:
			pool.velocities[i]=pool.velocities[i].normalized().rotated(Vector3.UP,pool.ground[i]*1.20)*9.8
			pool.ground[i]=0.
		field.boundary_frozen=false
		sequence=5
		gesture=1.
	elif sequence>=5 and sequence<=8 and elapsed>=3.32+(sequence-5)*.48:
		var first:=field.enemy.count
		fan(at,facing,5,.073,11.8,7)
		for i in range(first,field.enemy.count):field.enemy.lifetimes[i]=5.
		sequence+=1
		gesture=1.
	if elapsed>=7.9:
		elapsed=0.
		sequence=0
