extends RefCounted
const Field = preload("res://scripts/boss/ice_field.gd")
var field: Field
var clock := 0.
var next := 0.
var beat := 0
var freeze_step := 0
var flash := 0.
var last_volley := -10.

func reset() -> void:
	clock = 0.
	next = .24
	beat = 0
	freeze_step = 0
	flash = 0.
	last_volley = -10.
	field.clear_enemy()

func ring(at: Vector3, n: int, angle: float, speed: float, slope: float = 0.) -> void:
	for i in n:
		var a := angle+TAU*i/n
		field.emit(at,Vector3(cos(a),slope,sin(a)),speed,Field.Kind.FLAKE,.095)

func fan(at: Vector3, aim: Vector3, n: int, spread: float, speed: float, pitch: float = 0.) -> void:
	var right := aim.cross(Vector3.UP)
	if right.length_squared() < .001: right = Vector3.RIGHT
	right = right.normalized()
	var pitched := aim.rotated(right, pitch)
	for i in n:
		field.emit(at,pitched.rotated(Vector3.UP,(i-(n-1)*.5)*spread),speed,Field.Kind.LANCE)

func advance(dt: float, phase: int, at: Vector3, player: Vector3) -> void:
	clock += dt
	flash = move_toward(flash,0.,dt*1.6)
	var aim := at.direction_to(player)
	if phase == 4:
		if freeze_step == 0:
			for i in 112:
				var y := 1.-2.*(i+.5)/112.
				var a := i*2.39996+beat*.42
				var horizontal := sqrt(1.-y*y)
				field.emit(at,Vector3(cos(a)*horizontal,y,sin(a)*horizontal),12.5,Field.Kind.ORB)
			freeze_step = 1
		if freeze_step == 1 and clock >= 1.5:
			field.freeze_orbs()
			flash = 1.
			fan(at,aim,9,.10,16.5,0.)
			fan(at,aim,5,.13,15.5,.11)
			freeze_step = 2
		if freeze_step == 2 and clock >= 2.25:
			fan(at,aim,7,.09,17.5,-.09)
			freeze_step = 3
		if freeze_step == 3 and clock >= 2.85:
			field.thaw_orbs()
			freeze_step = 4
		if clock >= 6.2:
			clock = 0.
			freeze_step = 0
			beat += 1
		return
	if clock < next:
		return
	beat += 1
	last_volley = clock
	match phase:
		1:
			fan(at,aim,5,.13,15.5,0.)
			fan(at,aim,3,.16,14.5,.10 if beat%2 else -.10)
			ring(at,16,beat*.19,12.2,aim.y*.55)
			next=clock+.68
		2:
			var across := aim.cross(Vector3.UP).normalized()
			var up_axis := across.cross(aim).normalized()
			for i in 15:
				if (i+beat)%7 == 3: continue
				var start := at+across*((i-7)*1.85)+up_axis*(sin(i*1.1+beat)*2.2)+Vector3.UP*1.2
				field.emit(start,(aim+across*.24+Vector3.DOWN*.10).normalized(),16.8,Field.Kind.LANCE,.11*sin(beat*.35))
			if beat%2==0:
				fan(at,aim,5,.10,18.2,0.)
			ring(at,12,beat*.42,12.5,aim.y*.5)
			next=clock+.42
		3:
			fan(at,aim.rotated(Vector3.UP,.09 if beat%2 else -.09),9,.12,16.2,0.)
			fan(at,aim,5,.15,15.0,.12 if beat%2 else -.12)
			ring(at,22,beat*.21,12.6,aim.y*.45+.10)
			ring(at,22,-beat*.18,11.6,aim.y*.45-.12)
			next=clock+.64
		5:
			for side in [-1.,1.]:
				fan(at+Vector3.UP*side*.95,aim.rotated(Vector3.UP,side*.065),9,.115,17.5,side*.08)
			ring(at,20,beat*.31,13.5,aim.y*.5+sin(beat*.45)*.22)
			ring(at,16,-beat*.27,12.0,aim.y*.5-sin(beat*.45)*.22)
			next=clock+.52
		6:
			for i in 14:
				var a := i*2.39996+beat*.35
				var offset := Vector3(cos(a),0.,sin(a))*sqrt((i+.5)/14.)*17.
				var drift := Vector3(-sin(a)*.24,-1.,cos(a)*.24)
				field.emit(player+offset+Vector3.UP*(15.+i*.5),drift,14.5+float(i%5)*1.1,Field.Kind.HAIL,.15)
			fan(at,aim,5,.10,18.5,0.)
			if beat%2==1:
				ring(at,24,beat*.24,13.0,aim.y*.4+.04)
				ring(at-Vector3.UP*2.,22,-beat*.25,14.2,aim.y*.4-.14)
			next=clock+.48
