extends RefCounted
const Field = preload("res://scripts/boss/ice_field.gd")
var field: Field
var clock := 0.
var next := 0.
var beat := 0
var freeze_step := 0
var flash := 0.
var attack := 0.

func reset() -> void:
	clock = 0.
	next = .24
	beat = 0
	freeze_step = 0
	flash = 0.
	attack = 0.
	field.clear_enemy()

func ring(at: Vector3, n: int, angle: float, speed: float, slope: float = 0.) -> void:
	for i in n:
		var a := angle+TAU*i/n
		field.emit(at,Vector3(cos(a),slope,sin(a)),speed,Field.Kind.FLAKE,.085)

func fan(at: Vector3, aim: Vector3, n: int, spread: float, speed: float) -> void:
	for i in n:
		field.emit(at,aim.rotated(Vector3.UP,(i-(n-1)*.5)*spread),speed,Field.Kind.LANCE)

func advance(dt: float, phase: int, at: Vector3, player: Vector3) -> void:
	clock += dt
	flash = move_toward(flash,0.,dt*1.6)
	attack = move_toward(attack,0.,dt*1.8)
	var aim := at.direction_to(player)
	if phase == 4:
		if freeze_step == 0:
			for i in 76:
				var y := 1.-2.*(i+.5)/76.
				var a := i*2.39996+beat*.42
				var horizontal := sqrt(1.-y*y)
				field.emit(at,Vector3(cos(a)*horizontal,y,sin(a)*horizontal),9.,Field.Kind.ORB)
			freeze_step = 1
		if freeze_step == 1 and clock >= 1.8:
			field.freeze_orbs()
			flash = 1.
			fan(at,aim,5,.115,8.)
			freeze_step = 2
		if freeze_step == 2 and clock >= 3.3:
			field.thaw_orbs()
			freeze_step = 3
		if clock >= 7.9:
			clock = 0.
			freeze_step = 0
			beat += 1
		return
	if clock < next:
		attack = maxf(attack,smoothstep(0.,1.,1.-(next-clock)/.23)*.86)
		return
	beat += 1
	attack = 1.
	match phase:
		1:
			fan(at,aim,3,.16,10.)
			if beat%2==1:ring(at,11,beat*.17,8.)
			next=clock+.92
		2:
			var across := aim.cross(Vector3.UP).normalized()
			for i in 11:
				if (i+beat)%6 in [2,3]: continue
				var start := at+across*((i-5)*2.1)+Vector3.UP*(2.+sin(i+beat)*1.6)
				field.emit(start,aim+across*.30+Vector3.DOWN*.20,11.,Field.Kind.LANCE,.09*sin(beat*.3))
			ring(at,7,beat*.42,8.,-.10)
			next=clock+.53
		3:
			fan(at,aim.rotated(Vector3.UP,.11 if beat%2 else -.11),7,.14,11.)
			ring(at,16,beat*.19,8.5)
			next=clock+.87
		5:
			for side in [-1.,1.]:
				fan(at+Vector3.UP*side*.85,aim.rotated(Vector3.UP,side*.075),7,.14,12.5)
			ring(at,15,beat*.28,9.,sin(beat*.4)*.19)
			next=clock+.69
		6:
			for i in 9:
				var a := i*2.39996+beat*.32
				var offset := Vector3(cos(a),0.,sin(a))*sqrt((i+.5)/9.)*16.
				var drift := Vector3(-sin(a)*.26,-1.,cos(a)*.26)
				field.emit(player+offset+Vector3.UP*(15.+i*.56),drift,10.+i%4,Field.Kind.HAIL,.13)
			if beat%2==1:
				ring(at,19,beat*.22,8.5,-.04)
				ring(at-Vector3.UP*2.,17,beat*.23,9.5,-.13)
			next=clock+.62
