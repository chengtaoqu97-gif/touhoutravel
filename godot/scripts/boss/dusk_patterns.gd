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

func fan(at: Vector3, facing: Vector3, count: int, spread: float, speed: float, tint: int, curve:=0., pitch:=0.) -> void:
	var right := facing.cross(Vector3.UP)
	if right.length_squared() < .001: right = Vector3.RIGHT
	right = right.normalized()
	var base_dir := facing.rotated(right, pitch)
	for i in count:field.emit(at,base_dir.rotated(Vector3.UP,(i-(count-1)*.5)*spread),speed,tint,curve)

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
			next=.56
			fan(at,facing,11,.095,15.2,6+beat%3,0.,0.)
			fan(at,facing,7,.13,14.0,6+(beat+1)%3,0.,.10 if beat%2 else -.10)
			if beat%2==0:ring(at,Vector3.UP,30,beat*.19,12.6,6+beat%3,facing.y*.45)
		2:
			next=.70
			ring(at,facing,28,beat*.21,13.6,11,1.65)
			fan(at,facing,5,.085,16.5,11)
		3:
			next=.54
			fan(at,facing.rotated(Vector3.UP,.08 if beat%2 else -.08),13,.115,15.2,8)
			fan(at,facing,9,.14,14.2,8,0.,.13)
			fan(at,facing,9,.14,14.2,9,0.,-.13)
			if beat%2==0:ring(at,Vector3.UP,32,beat*.15,12.2,9,facing.y*.4)
		4:
			next=.46
			var side:=1. if beat%2 else -1.
			for i in 13:
				var arc:=i/12.
				var shot:=facing.rotated(Vector3.UP,side*(.06+arc*.98))
				shot.y+=.30*sin(arc*PI)
				field.emit(at,shot,14.0+arc*3.4,7 if beat%2 else 12,-side*.16)
				field.emit(at,shot+Vector3.UP*.18,13.0+arc*2.4,12,side*.10)
			field.emit(at,facing.rotated(Vector3.UP,.10),15.8,13)
			field.emit(at,facing.rotated(Vector3.UP,-.10),15.8,13)
			if beat%2==0: fan(at,facing,5,.09,16.0,10)
		5:
			next=.42
			ring(at,Vector3.UP.rotated(Vector3.RIGHT,.30),24,beat*.35,13.2,10,facing.y*.35)
			ring(at,Vector3.UP.rotated(Vector3.RIGHT,-.30),22,-beat*.31,12.4,6,facing.y*.35)
			if beat%2:fan(at+Vector3.UP*.65,facing,9,.075,17.0,10)
			else:fan(at-Vector3.UP*.65,facing,8,.085,16.2,7)

func moon_rays(dt: float, at: Vector3, facing: Vector3, player: Vector3, boss: Node) -> void:
	var t:=fmod(elapsed,4.4)
	if t<.92:
		aim=facing if elapsed<=dt else aim.slerp(facing,1.-exp(-dt*15.)).normalized()
		grazed[0]=false
		grazed[1]=false
	for i in 2:
		var side:=float(i*2-1)
		var beam:=beams[i]
		beam.visible=t<3.65
		if not beam.visible:continue
		var d:=aim.rotated(Vector3.UP,side*lerpf(.54,-.04,smoothstep(.92,3.45,t)))
		var side_axis:=aim.cross(Vector3.UP).normalized()
		var a:=at+side_axis*side*1.2
		var hot:=t>=.92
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
	if sequence<3 and elapsed>=sequence*.34+.08:
		for tier in 3:
			var normal:=Vector3.UP.rotated(Vector3.RIGHT,(tier-1.)*.44)
			ring(at,normal,30+2*tier,sequence*.13+tier*.09,11.8+sequence*1.1,6+sequence)
		sequence+=1
		gesture=1.
	elif sequence==3 and elapsed>=1.85:
		var pool:=field.enemy
		for i in pool.count:
			pool.ground[i]=1. if i%2 else -1.
			pool.velocities[i]=pool.velocities[i].normalized()*.001
		field.boundary_frozen=true
		sequence=4
	elif sequence==4 and elapsed>=2.55:
		var pool:=field.enemy
		for i in pool.count:
			pool.velocities[i]=pool.velocities[i].normalized().rotated(Vector3.UP,pool.ground[i]*1.22)*14.6
			pool.ground[i]=0.
		field.boundary_frozen=false
		sequence=5
		gesture=1.
	elif sequence>=5 and sequence<=10 and elapsed>=2.70+(sequence-5)*.36:
		var first:=field.enemy.count
		fan(at,facing,9,.08,16.8,7)
		for i in range(first,field.enemy.count):field.enemy.lifetimes[i]=5.5
		sequence+=1
		gesture=1.
	if elapsed>=6.0:
		elapsed=0.
		sequence=0
