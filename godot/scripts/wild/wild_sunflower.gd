extends "res://scripts/wild/wild_enemy_base.gd"
## Sunflower fairy (Perfect Cherry Blossom, Mountain of Faith, Undefined Fantastic Object).
## A slow, stately elite. It raises its sunflower, then blooms two layers of petal bullets.
const WINDUP := .85
var lift := 0.0
var motes_due := false

func _configure() -> void:
	species = Species.SUNFLOWER
	max_hp = 260
	hp = max_hp
	hit_radius = .70
	aggro_radius = 24.0
	leash = 8.0
	cruise = 2.0
	body_scale = 1.35
	variant = 3
	lift = 0.0

func first_volley() -> float:
	return 2.4

func _idle_goal() -> Vector3:
	return anchor + slot + Vector3(sin(age * .22) * 1.7, .25 * sin(age * .6), cos(age * .19) * 1.3)

func _combat_goal(player: Vector3) -> Vector3:
	var home := anchor + slot
	var to_player := player - home
	return home + to_player.normalized() * clampf(to_player.length() - 15.0, 0.0, leash) + Vector3.UP * 1.6

func _bob() -> Vector3:
	return Vector3(0, .09 * sin(age * 1.2 + seed_value * 4.0), 0)

func _windup(dt: float, _player: Vector3) -> void:
	var raising := fire_clock < WINDUP
	if raising and lift < .05:
		motes_due = true
	lift = move_toward(lift, 1.0 if raising else 0.0, dt / (.55 if raising else .9))

func _animate(dt: float) -> void:
	if not engaged:
		lift = move_toward(lift, 0.0, dt)

func render_custom() -> Color:
	return Color(float(variant) + flash(), seed_value, visibility(), lift)

func _fire(field: Field, player: Vector3) -> float:
	var from := position + Vector3.UP * .1
	var dir := (player - from).normalized()
	var across := dir.cross(Vector3.UP).normalized()
	if across.is_zero_approx():
		across = Vector3.RIGHT
	var turn := rng.randf_range(0.0, TAU)
	# Two cones of petals; the inner one turns left, the outer one right, so they cross.
	for layer in 2:
		var count := 16
		var cone := .36 if layer == 0 else .64
		for i in count:
			var angle := turn + TAU * (i + .5 * layer) / count
			var ring := across.rotated(dir, angle)
			var aim := (dir * cos(cone) + ring * sin(cone)).normalized()
			field.emit(from, aim, 10.6 if layer == 0 else 12.4, Kind.GOLD, .32 if layer == 0 else -.32)
	field.emit(from, dir, 13.5, Kind.GOLD)
	return 3.5

func power_drops() -> Vector3i:
	return Vector3i(2, 1, 3)

func special_drops() -> Array[int]:
	var drops: Array[int] = []
	if rng.randf() < .70: drops.append(6)
	return drops
