extends "res://scripts/wild/wild_enemy_base.gd"
## Common fairy (Embodiment of Scarlet Devil stages, Perfect Memento). Groups of 2-4
## circle and play together; when roused they loose a few slow round bullets.
const VOLLEY_KINDS: Array[int] = [Kind.BLUE, Kind.RED, Kind.GREEN]
var _hover := 0.0
var _hover_speed := 0.0

func _configure() -> void:
	species = Species.FAIRY
	max_hp = 34
	hp = max_hp
	hit_radius = .48
	aggro_radius = rng.randf_range(18.0, 22.0)
	leash = 12.0
	cruise = 3.6
	body_scale = 1.0

func _idle_goal() -> Vector3:
	# Play in a slow ring around the group's meeting point.
	var radius := 2.4 + .7 * sin(seed_value * 11.0)
	var angle := age * .45 + atan2(slot.z, slot.x)
	return anchor + Vector3(cos(angle) * radius, .25 * sin(age * .9 + seed_value * 7.0), sin(angle) * radius)

func _animate(dt: float) -> void:
	# A damped spring follows the breathing target, so starts and stops settle softly.
	var target := .07 * sin(age * 2.3 + seed_value * 9.0) - velocity.y * .02
	_hover_speed += ((target - _hover) * 38.0 - _hover_speed * 7.0) * dt
	_hover += _hover_speed * dt

func _bob() -> Vector3:
	return Vector3(0, _hover, 0)

func _fire(field: Field, player: Vector3) -> float:
	var count := 4 if rng.randf() < .55 else 5
	fan(field, position + Vector3.UP * .05, player, count, .38, rng.randf_range(10.5, 12.2), VOLLEY_KINDS[variant % 3])
	return rng.randf_range(2.1, 2.9)

func power_drops() -> Vector3i:
	return Vector3i(2, 0, rng.randi_range(1, 2))

func special_drops() -> Array[int]:
	var drops: Array[int] = []
	if rng.randf() < .35: drops.append(3)
	if rng.randf() < .15: drops.append(4)
	return drops
