extends RefCounted
## Cirno 3D Touhou danmaku patterns engineered for planar-sheet sight-reading
## while preserving full 3D winter spectacle and rematch tier scaling contracts.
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

func ring(at: Vector3, n: int, angle: float, speed: float, slope: float = 0.,
		kind: int = Field.Kind.FLAKE, curve: float = 0.068) -> void:
	n = scaled(n)
	for i in n:
		var a := angle + TAU * i / n
		field.emit(at, Vector3(cos(a), slope, sin(a)), speed, kind, curve)

func fan(at: Vector3, aim: Vector3, n: int, spread: float, speed: float, pitch: float = 0.,
		kind: int = Field.Kind.LANCE, curve: float = 0.0) -> void:
	var right := aim.cross(Vector3.UP)
	if right.length_squared() < .001: right = Vector3.RIGHT
	right = right.normalized()
	var pitched := aim.rotated(right, pitch)
	# Retain wide readable angular coverage; higher tiers subdivide cleanly into distinct lanes.
	var count := scaled(n)
	var spacing := spread * float(n - 1) / float(maxi(1, count - 1))
	for i in count:
		field.emit(at, pitched.rotated(Vector3.UP, (i - (count - 1) * .5) * spacing), speed, kind, curve)

func advance(dt: float, phase: int, at: Vector3, player: Vector3) -> void:
	clock += dt
	flash = move_toward(flash, 0., dt * 1.6)
	var aim := at.direction_to(player)
	if phase == 4:
		# 冻符「完美冻结」— Structured rainbow lotus sphere -> crisp freeze -> readable aimed fans -> gentle 9.2 m/s planar-biased thaw.
		var period := special_period()
		if freeze_step == 0:
			var count := scaled(144)
			for i in count:
				var y := 1. - 2. * (i + .5) / count
				var a := i * 2.39996 + beat * .42
				var horizontal := sqrt(maxf(0.0, 1. - y * y))
				field.emit(at, Vector3(cos(a) * horizontal, y, sin(a) * horizontal), 11.2, Field.Kind.ORB)
			freeze_step = 1
		if freeze_step == 1 and clock >= 1.45:
			field.freeze_orbs()
			flash = 1.
			# Primary aimed blue lance fan on player plane + ornamental upper/lower frost wings
			fan(at, aim, 9, .13, 13.8, 0., Field.Kind.LANCE)
			fan(at, aim, 5, .15, 12.8, .22, Field.Kind.FLAKE)
			fan(at, aim, 5, .15, 12.8, -.22, Field.Kind.FLAKE)
			freeze_step = 2
		if freeze_step == 2 and clock >= 2.2:
			fan(at, aim, 7, .125, 14.4, 0., Field.Kind.LANCE)
			ring(at, 20, beat * .35, 10.6, aim.y * .45, Field.Kind.PEARL, .055)
			freeze_step = 3
		if freeze_step == 3 and clock >= 2.85:
			field.thaw_orbs()
			freeze_step = 4
		if clock >= 5.9 * period:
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
			# Non-spell 1: alternating odd/even aimed lances on player plane + counter-rotating planar & crown snow rings.
			if beat % 2 == 1:
				fan(at, aim, 7, .135, 13.8, 0., Field.Kind.LANCE)
			else:
				fan(at, aim, 6, .155, 13.4, 0., Field.Kind.LANCE)
			# Decorative high/low frost wings preserve 3D sky majesty while keeping central lane clean.
			fan(at, aim, 5, .16, 12.6, .24 if beat % 2 else -.24, Field.Kind.FLAKE)
			ring(at, 20, beat * .21, 10.8, aim.y * .65, Field.Kind.FLAKE, .062)
			ring(at, 14, -beat * .24, 10.2, aim.y * .65 + (.22 if beat % 2 else -.22), Field.Kind.PEARL, -.062)
			next = clock + .68
		2:
			# 雪符「暴风雪」: Coherent slanted crystalline wind curtain with rhythmic 2-lane safe corridors!
			var across := aim.cross(Vector3.UP).normalized()
			if across.is_zero_approx(): across = Vector3.RIGHT
			var up_axis := across.cross(aim).normalized()
			var wave_turn := .065 * sin(beat * .40)
			var curtain_dir := (aim + across * (.16 * sin(beat * .35)) + Vector3.DOWN * .05).normalized()
			# Structured 14-column sheet with 2-lane drifting open corridor every 7 columns (10 active lanes; exact 1.5x / 2.0x rematch scaling without plugging the corridor!)
			var span_w := 24.0
			var active_idx := 0
			for i in 14:
				var slot := (i + beat) % 7
				if slot == 3 or slot == 4:
					continue # Clear 2-lane readable dodge window!
				var u := (float(i) / 13.0 - 0.5)
				var start := at + across * (u * span_w) + up_axis * (u * 2.2 * sin(beat * .5)) + Vector3.UP * .8
				field.emit(start, curtain_dir, 13.8, Field.Kind.LANCE, wave_turn)
				if difficulty == 3 or (difficulty == 2 and active_idx % 2 == 0):
					field.emit(start + across * .42 + up_axis * .48, curtain_dir, 13.2, Field.Kind.LANCE, wave_turn)
				active_idx += 1
			if beat % 2 == 0:
				fan(at, aim, 5, .13, 14.5, 0., Field.Kind.LANCE)
			ring(at, 18, beat * .36, 11.2, aim.y * .6, Field.Kind.FLAKE, .055)
			next = clock + .48 * special_period()
		3:
			# Non-spell 2: Crisp alternating yaw-shifted aimed fans + diamond-weave planar counter-rings.
			fan(at, aim.rotated(Vector3.UP, .075 if beat % 2 else -.075), 9, .125, 14.0, 0., Field.Kind.LANCE)
			fan(at, aim, 5, .15, 13.0, .23 if beat % 2 else -.23, Field.Kind.FLAKE)
			ring(at, 24, beat * .20, 11.0, aim.y * .62, Field.Kind.FLAKE, .068)
			ring(at, 20, -beat * .19, 10.4, aim.y * .62 + .18, Field.Kind.BLUE, -.068)
			next = clock + .62
		5:
			# Non-spell 3: Symmetrical twin-wing crystal fans (clean center gap) + breathing planar rings.
			for side in [-1., 1.]:
				fan(at + Vector3.UP * side * .55, aim.rotated(Vector3.UP, side * .085), 7, .125, 14.2, side * .14, Field.Kind.LANCE)
			ring(at, 24, beat * .28, 11.4, aim.y * .60 + sin(beat * .45) * .12, Field.Kind.FLAKE, .065)
			ring(at, 20, -beat * .25, 10.6, aim.y * .60 - sin(beat * .45) * .18, Field.Kind.PEARL, -.065)
			next = clock + .54
		6:
			# 雹符「雪暴」: Forward-visible cascading sky hail curtain (never blindsides overhead!) + landing guides.
			var count := scaled(18)
			var flat_to_boss := Vector3(at.x - player.x, 0.0, at.z - player.z)
			var forward_dir := flat_to_boss.normalized() if flat_to_boss.length_squared() > 0.25 else Vector3.FORWARD
			var curtain_anchor := player + forward_dir * 7.5 + Vector3.UP * 14.0
			for i in count:
				var a := i * 2.39996 + beat * .34
				var radial := sqrt((i + .5) / float(count)) * 15.5
				var offset := Vector3(cos(a), 0., sin(a)) * radial
				# Slant visibly forward-down across the player's camera view so every hail lance is readable!
				var drift := (-forward_dir * 0.44 + Vector3(-sin(a) * .14, -1.0, cos(a) * .14)).normalized()
				var spawn_pos := curtain_anchor + offset + Vector3.UP * (float(i % 4) * 1.35)
				field.emit(spawn_pos, drift, 11.8 + float(i % 4) * .65, Field.Kind.HAIL, .06)
			fan(at, aim, 7, .125, 14.4, 0., Field.Kind.LANCE)
			if beat % 2 == 1:
				ring(at, 24, beat * .22, 11.2, aim.y * .55, Field.Kind.FLAKE, .06)
				ring(at - Vector3.UP * 1.4, 20, -beat * .24, 11.8, aim.y * .55 - .16, Field.Kind.PEARL, -.06)
			next = clock + .50 * special_period()
