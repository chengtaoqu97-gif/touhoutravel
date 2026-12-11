extends "res://scripts/wild/wild_enemy_base.gd"
## Kedama (Perfect Cherry Blossom, Imperishable Night, Mountain of Faith stages): a faceless
## drifting ball of fluff. Squash and stretch come from a damped spring on its scale.
var _squash := 0.0
var _squash_speed := 0.0
var _spin := 0.0
const CIRCLE_TIME := .75

func _configure() -> void:
	species = Species.KEDAMA
	max_hp = 22
	hp = max_hp
	hit_radius = .42
	aggro_radius = rng.randf_range(18.0, 20.0)
	leash = 10.0
	cruise = 2.6
	_squash = 0.0
	_squash_speed = 0.0

func first_volley() -> float:
	return rng.randf_range(1.6, 2.6)

func _idle_goal() -> Vector3:
	# Formation drift: the whole line wanders slowly together.
	var drift := Vector3(sin(age * .21 + seed_value) * 3.2, .22 * sin(age * .8 + seed_value * 5.0), cos(age * .17) * 2.4)
	return anchor + slot + drift

func _combat_goal(player: Vector3) -> Vector3:
	var goal := super._combat_goal(player)
	if fire_clock < CIRCLE_TIME:
		# A short tight loop just before each shot.
		var t := (CIRCLE_TIME - fire_clock) * 9.0
		goal += Vector3(cos(t), .35 * sin(t * 2.0), sin(t)) * .9
	return goal

func _animate(dt: float) -> void:
	var target := clampf(velocity.y * .06, -.12, .14) + .035 * sin(age * 3.1 + seed_value * 6.0)
	_squash_speed += ((target - _squash) * 70.0 - _squash_speed * 6.5) * dt
	_squash += _squash_speed * dt
	_spin += dt * (.4 + velocity.length() * .15)

func _on_hit() -> void:
	_squash_speed -= 5.5

func render_transform() -> Transform3D:
	var pop := 1.0 + .45 * smoothstep(0.0, POP_SECONDS, maxf(dying, 0.0))
	var stretch := Vector3(1.0 - _squash * .55, 1.0 + _squash, 1.0 - _squash * .55)
	var basis := Basis(Vector3.UP, _spin).scaled(stretch * pop * (.8 + .2 * fade))
	return Transform3D(basis, position)

func render_custom() -> Color:
	return Color(float(variant) + flash(), seed_value, visibility(), 0.0)

func _fire(field: Field, player: Vector3) -> float:
	fan(field, position, player, 3 if rng.randf() < .65 else 2, .26, rng.randf_range(10.0, 11.4), Kind.PEARL)
	return rng.randf_range(2.4, 3.2)

func power_drops() -> Vector3i:
	return Vector3i(2, 0, 1)

func special_drops() -> Array[int]:
	var drops: Array[int] = []
	if rng.randf() < .40: drops.append(5)
	return drops
