extends RefCounted
const Field = preload("res://scripts/boss/ice_field.gd")
var field: Field
var clock := 0.
var next := 0.
var beat := 0
var freeze_step := 0
var flash := 0.
var last_volley := -10.
var difficulty := 0

func scaled(n: int) -> int:
	return roundi(n * (2.0 if difficulty == 3 else (1.5 if difficulty == 2 else 1.0)))

func special_period() -> float:
	return .75 if difficulty == 3 else (.90 if difficulty == 2 else 1.0)

func reset() -> void:
	clock = 0.
	next = .24
	beat = 0
	freeze_step = 0
	flash = 0.
	last_volley = -10.
	field.clear_enemy()

func ring(at: Vector3, n: int, angle: float, speed: float, slope: float = 0.) -> void:
	n = scaled(n)
	for i in n:
		var a := angle+TAU*i/n
		field.emit(at,Vector3(cos(a),slope,sin(a)),speed,Field.Kind.FLAKE,.095)

func fan(at: Vector3, aim: Vector3, n: int, spread: float, speed: float, pitch: float = 0.) -> void:
	var right := aim.cross(Vector3.UP)
	if right.length_squared() < .001: right = Vector3.RIGHT
	right = right.normalized()
	var pitched := aim.rotated(right, pitch)
	# Retain the original coverage and add distinct rays within the fan.
	var count := scaled(n)
	var spacing := spread * float(n-1) / float(maxi(1,count-1))
	for i in count:
		field.emit(at,pitched.rotated(Vector3.UP,(i-(count-1)*.5)*spacing),speed,Field.Kind.LANCE)

func advance(dt: float, phase: int, at: Vector3, player: Vector3) -> void:
	clock += dt
	flash = move_toward(flash,0.,dt*1.6)
	var aim := at.direction_to(player)
	if phase == 4:
		var period := special_period()
		if freeze_step == 0:
			var count := scaled(144)
			for i in count:
				var y := 1.-2.*(i+.5)/count
				var a := i*2.39996+beat*.42
				var horizontal := sqrt(1.-y*y)
				field.emit(at,Vector3(cos(a)*horizontal,y,sin(a)*horizontal),13.0,Field.Kind.ORB)
			freeze_step = 1
		if freeze_step == 1 and clock >= 1.45:
			field.freeze_orbs()
			flash = 1.
			fan(at,aim,11,.095,17.0,0.)
			fan(at,aim,7,.12,15.8,.11)
			fan(at,aim,7,.12,15.8,-.11)
			freeze_step = 2
		if freeze_step == 2 and clock >= 2.2:
			fan(at,aim,9,.085,18.2,0.)
			ring(at,24,beat*.35,13.5,aim.y*.4)
			freeze_step = 3
		if freeze_step == 3 and clock >= 2.85:
			field.thaw_orbs()
			freeze_step = 4
		if clock >= 5.9*period:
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
			fan(at,aim,7,.11,16.0,0.)
			fan(at,aim,5,.14,14.8,.10 if beat%2 else -.10)
			ring(at,22,beat*.19,12.6,aim.y*.55)
			ring(at,16,-beat*.23,11.4,aim.y*.45)
			next=clock+.62
		2:
			var across := aim.cross(Vector3.UP).normalized()
			if across.is_zero_approx(): across = Vector3.RIGHT
			var up_axis := across.cross(aim).normalized()
			var extra := 0
			for i in 19:
				if (i+beat)%8 == 3: continue
				var start := at+across*((i-9)*1.65)+up_axis*(sin(i*1.1+beat)*2.3)+Vector3.UP*1.2
				var direction := (aim+across*.24+Vector3.DOWN*.10).normalized()
				field.emit(start,direction,17.2,Field.Kind.LANCE,.11*sin(beat*.35))
				if difficulty == 3 or (difficulty == 2 and extra%2==0):
					field.emit(start+across*.55+up_axis*.65,direction,17.2,Field.Kind.LANCE,.11*sin(beat*.35))
				extra += 1
			if beat%2==0:
				fan(at,aim,7,.09,18.8,0.)
			ring(at,18,beat*.42,12.8,aim.y*.5)
			next=clock+.38*special_period()
		3:
			fan(at,aim.rotated(Vector3.UP,.09 if beat%2 else -.09),11,.105,16.8,0.)
			fan(at,aim,7,.135,15.4,.12 if beat%2 else -.12)
			ring(at,26,beat*.21,13.0,aim.y*.45+.10)
			ring(at,26,-beat*.18,12.0,aim.y*.45-.12)
			next=clock+.56
		5:
			for side in [-1.,1.]:
				fan(at+Vector3.UP*side*.95,aim.rotated(Vector3.UP,side*.065),11,.105,18.0,side*.08)
			ring(at,26,beat*.31,13.8,aim.y*.5+sin(beat*.45)*.22)
			ring(at,22,-beat*.27,12.4,aim.y*.5-sin(beat*.45)*.22)
			next=clock+.46
		6:
			var count := scaled(18)
			for i in count:
				var a := i*2.39996+beat*.35
				var offset := Vector3(cos(a),0.,sin(a))*sqrt((i+.5)/count)*18.
				var drift := Vector3(-sin(a)*.24,-1.,cos(a)*.24)
				field.emit(player+offset+Vector3.UP*(15.+i*.5*18./count),drift,15.0+float(i%5)*1.1,Field.Kind.HAIL,.15)
			fan(at,aim,7,.09,19.0,0.)
			if beat%2==1:
				ring(at,28,beat*.24,13.4,aim.y*.4+.05)
				ring(at-Vector3.UP*2.,26,-beat*.25,14.6,aim.y*.4-.14)
			next=clock+.42*special_period()
