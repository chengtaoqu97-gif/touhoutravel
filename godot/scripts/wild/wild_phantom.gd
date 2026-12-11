extends "res://scripts/wild/wild_enemy_base.gd"
## Phantom (Perfect Cherry Blossom, Imperishable Night, Ten Desires, Perfect Memento):
## a tadpole-shaped spirit that idles in lazy arcs. Only a hit or a close approach rouses it,
## and it answers with slow blue will-o'-wisps.
var _turn := 0.0

func _configure() -> void:
	species = Species.PHANTOM
	max_hp = 60
	hp = max_hp
	hit_radius = .45
	aggro_radius = 10.0
	leash = 14.0
	cruise = 3.0

func first_volley() -> float:
	return rng.randf_range(.6, 1.1)

func _idle_goal() -> Vector3:
	var s := seed_value * 6.0
	return anchor + slot + Vector3(sin(age * .17 + s) * 5.0, .5 * sin(age * .4 + s), sin(age * .11 + s * 2.0) * 4.0)

func _combat_goal(player: Vector3) -> Vector3:
	var goal := super._combat_goal(player)
	return goal + Vector3(sin(age * .9), .3 * sin(age * 1.4), cos(age * .7)) * 2.0

func _steer(dt: float, goal: Vector3, player: Vector3) -> void:
	var before := yaw
	super._steer(dt, goal, player)
	if not engaged and Vector2(velocity.x, velocity.z).length_squared() > .01:
		yaw = lerp_angle(before, atan2(-velocity.x, -velocity.z), 1.0 - exp(-dt * 1.6))
	_turn = lerpf(_turn, clampf(angle_difference(before, yaw) / maxf(dt, .001) * .6, -1.0, 1.0), 1.0 - exp(-dt * 3.0))
	bank *= .5

func render_custom() -> Color:
	return Color(float(variant) + flash(), seed_value, visibility(), _turn)

func _fire(field: Field, player: Vector3) -> float:
	for i in 8:
		var t := (float(i) / 7.0 - .5) * 2.0
		var dir := (player - position).normalized().rotated(Vector3.UP, t * .58)
		dir = (dir + Vector3.UP * rng.randf_range(-.04, .22)).normalized()
		field.emit(position, dir, rng.randf_range(10.2, 11.4), Kind.INDIGO, -.24 * t)
	return rng.randf_range(2.6, 3.2)

func power_drops() -> Vector3i:
	return Vector3i(2, 0, 2)

func special_drops() -> Array[int]:
	var drops: Array[int] = []
	if rng.randf() < .45: drops.append(7)
	return drops
