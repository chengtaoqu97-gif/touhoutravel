extends Node3D
## One spell slot, shared cooldown, 15 physical patterns usable both inside
## and outside. The caller supplies target coordinates and collision handling.
const Pool := preload("res://scripts/patchouli/orb_pool.gd")
const COLORS := [
	Color("#ff653e"), Color("#55ccff"), Color("#77edad"), Color("#fdd56a"), Color("#cb8764"),
	Color("#ff9070"), Color("#82cfff"), Color("#9bfd88"), Color("#ffef75"), Color("#8ef2ff"),
	Color("#aec0ff"), Color("#ffb997"), Color("#ff86db"), Color("#fff7ae"), Color("#f3d6ff")
]
const WAVES := [3,1,2,1,1,2,3,4,1,2,6,5,5,4,9]
const LANES := [1,3,2,7,1,7,5,3,9,6,5,6,5,5,4]
const STRENGTH := [7,8,7,6,30,6,5,7,7,7,5,6,7,8,6]
var field: Pool
var volume := -1
var wave := 0
var wait := 0.0
var source := Vector3.ZERO
var focus := Vector3.ZERO
var speed := 50.0

func _ready() -> void:
	field = Pool.new()
	add_child(field)
	field.init_pool(128)

func start(index: int, origin: Vector3, target: Vector3, indoor: bool) -> void:
	volume = index
	source = origin
	focus = target
	speed = 33.0 if indoor else 83.0
	wave = 0
	wait = 0.0

func advance(dt: float, impact: Callable) -> void:
	if volume >= 0:
		wait -= dt
		while volume >= 0 and wait <= 0.0:
			_shoot()
			wait += 0.085
			wave += 1
			if wave >= WAVES[volume]: volume = -1
	if field.count > 0: field.advance(dt, Vector3.ZERO, Vector3.ZERO, impact)

func reset() -> void:
	volume = -1
	field.clear()

func _shoot() -> void:
	var dir := source.direction_to(focus)
	if dir.is_zero_approx(): dir = Vector3.FORWARD
	var right := dir.cross(Vector3.UP).normalized()
	if right.is_zero_approx(): right = Vector3.RIGHT
	var up := right.cross(dir)
	var n: int = LANES[volume]
	for j in n:
		var offset := j - (n - 1) * 0.5
		var a := TAU * j / n + 0.44 * wave
		var radial := right * cos(a) + up * sin(a)
		var at := source
		var to := focus
		var k := 1.0
		var r := 0.175 + 0.042 * floorf(volume / 5.0)
		var ink: Color = COLORS[volume]
		match volume:
			0: k = 1.25
			1: at += right * offset * 0.28
			2:
				at += radial * 0.48
				to += right * 0.16 * offset
			3: to += right * offset * source.distance_to(focus) * 0.065
			4:
				r = 0.50
				k = 0.68
			5: at += radial * (0.53 + wave * 0.38)
			6: at += up * (0.9 + 0.31 * wave) + right * offset * 0.45
			7: at += (right * cos(a + wave) + up * sin(a + wave)) * 0.7
			8: at += (right if j < 5 else up) * ((j - 2) if j < 5 else (j - 6.5)) * 0.39
			9:
				at += radial * 0.86
				to -= radial * 0.33
			10:
				at += right * offset * 0.46 + up * sin(offset + wave) * 0.63
				ink = ink.lerp(Color("#ff83ca"), (1.0 + cos(offset + wave)) * 0.5)
			11:
				at += radial * (0.5 + 0.18 * wave)
				k = 0.7 + 0.13 * j
				r = 0.20 + 0.04 * j
			12:
				at += radial * (0.48 + 0.28 * wave)
				to -= radial * 0.44
				ink = COLORS[(j + wave) % 5]
			13:
				at = source.lerp(focus, 0.17 * wave) + right * offset * 0.48 - up * 0.75
				k = 1.45
			14:
				at += right * (0.55 if j < 2 else -0.55) + up * (j % 2 - 0.5) * 0.24
				ink = Color("#68f3ff") if j < 2 else Color("#ffaeef")
				r = 0.38
				k = 1.6
		var v := at.direction_to(to)
		if v.is_zero_approx(): v = dir
		if (j + wave) % 2 == 1: ink = ink.lerp(Color.WHITE, 0.22)
		field.launch(at, v * k * speed, ink, 1.9 if speed > 50.0 else 1.1, r, volume in [5,7,9,10,12] or (j % 2 == 0 and volume >= 10), 0.0, 0.0, STRENGTH[volume])
