extends "res://scripts/wild/wild_enemy_base.gd"
const Catalog = preload("res://scripts/wild/regional_catalog.gd")
const Loot = preload("res://scripts/wild/wild_loot.gd")
enum Motion { DRIFT, HOP, SWOOP, HOVER }
enum Shot { FAN, TWIN, CROSS, CURL, RING }
# Palette, motion, volley, colour, HP, speed, cooldown. Projectiles use the shared field.
const PROFILES := [
	[1, Motion.DRIFT, Shot.FAN, Kind.RED, 32, 10.0, 3.0],
	[2, Motion.HOP, Shot.TWIN, Kind.GREEN, 36, 11.0, 2.7],
	[3, Motion.SWOOP, Shot.CURL, Kind.GOLD, 24, 9.4, 3.1],
	[3, Motion.HOVER, Shot.RING, Kind.PEARL, 44, 9.2, 3.7],
	[0, Motion.DRIFT, Shot.TWIN, Kind.BLUE, 26, 10.5, 2.6],
	[0, Motion.HOVER, Shot.CROSS, Kind.INDIGO, 45, 9.0, 3.6],
	[2, Motion.HOP, Shot.FAN, Kind.GREEN, 32, 10.2, 2.9],
	[0, Motion.DRIFT, Shot.CURL, Kind.PEARL, 28, 9.3, 3.2],
	[1, Motion.SWOOP, Shot.CROSS, Kind.PEARL, 24, 11.0, 3.0],
	[3, Motion.HOVER, Shot.RING, Kind.GOLD, 38, 9.0, 3.6],
	[3, Motion.HOP, Shot.CURL, Kind.RED, 36, 10.6, 3.3],
	[1, Motion.DRIFT, Shot.FAN, Kind.GOLD, 30, 10.2, 2.8],
	[0, Motion.SWOOP, Shot.TWIN, Kind.PURPLE, 26, 11.4, 2.5],
	[3, Motion.DRIFT, Shot.CURL, Kind.GOLD, 30, 10.0, 3.1],
	[1, Motion.HOVER, Shot.RING, Kind.RED, 40, 9.6, 3.5],
	[0, Motion.HOP, Shot.CROSS, Kind.INDIGO, 46, 10.8, 3.3],
	[0, Motion.SWOOP, Shot.CURL, Kind.PEARL, 28, 11.2, 3.1],
	[0, Motion.HOP, Shot.FAN, Kind.INDIGO, 48, 10.4, 3.0],
	[1, Motion.SWOOP, Shot.TWIN, Kind.RED, 26, 11.6, 2.5],
	[3, Motion.HOVER, Shot.RING, Kind.GOLD, 44, 10.0, 3.6],
	[3, Motion.DRIFT, Shot.CURL, Kind.PEARL, 24, 9.6, 3.2],
	[2, Motion.SWOOP, Shot.TWIN, Kind.BLUE, 26, 11.0, 2.6],
	[3, Motion.HOP, Shot.FAN, Kind.GOLD, 30, 10.3, 2.8],
	[2, Motion.HOVER, Shot.CROSS, Kind.GREEN, 42, 9.8, 3.3],
]
var profile: Array
var motion: int
var home_area: String

func _configure() -> void:
	species = Catalog.FIRST + variant
	home_area = Catalog.area_of(species)
	profile = PROFILES[variant]
	motion = profile[1]
	max_hp = profile[4]
	hp = max_hp
	body_scale = .95 + .005 * (max_hp - 24)
	hit_radius = .48 * body_scale
	cruise = [3.2, 3.8, 5.4, 2.2][motion]
	aggro_radius = 19.0 if motion != Motion.SWOOP else 22.0

func render_custom() -> Color:
	return Color(float(profile[0]) + flash(), seed_value, visibility(), sway)

func _idle_goal() -> Vector3:
	var t := age + seed_value * TAU
	var home := anchor + slot
	match motion:
		Motion.HOP: return home + Vector3(sin(t) * 1.7, absf(sin(t * 2.8)) * 1.25, cos(t) * .8)
		Motion.SWOOP: return home + Vector3(cos(t) * 3.2, sin(t * 2.0) * .8, sin(t) * 2.6)
		Motion.HOVER: return home + Vector3.UP * sin(t * 1.4) * .45
	return home + Vector3(sin(t * .75) * 2.1, cos(t * 1.4) * .55, cos(t * .5) * 1.5)

func _combat_goal(player: Vector3) -> Vector3:
	var dir := (player - anchor).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var windup := 1.0 - smoothstep(0.0, .85, fire_clock)
	match motion:
		Motion.SWOOP: return _idle_goal() + dir * (2.8 * windup) + Vector3.UP * (1.0 - windup)
		Motion.HOP: return _idle_goal() + side * sin(age * 1.6) + Vector3.UP * windup
		Motion.HOVER: return _idle_goal() + Vector3.UP * windup * 1.6
	return _idle_goal() + side * (1.8 * cos(age)) + dir * windup

func _steer(dt: float, goal: Vector3, player: Vector3) -> void:
	var previous := position
	super._steer(dt, goal, player)
	# Guard the actual moving centre too, including the lakeside mansion boundary.
	if get_parent().region_at(Vector2(position.x, position.z)) != home_area:
		position = previous
		velocity = Vector3.ZERO

func _fire(field: Field, player: Vector3) -> float:
	var kind: int = profile[3]
	var speed: float = profile[5]
	var aim := (player - position).normalized()
	var side := aim.cross(Vector3.UP).normalized()
	if side.is_zero_approx(): side = Vector3.RIGHT
	match profile[2]:
		Shot.FAN: fan(field, position, player, 3, .29, speed, kind)
		Shot.TWIN:
			for sign_side: float in [-1.0, 1.0]:
				fan(field, position + sign_side * side * .45, player, 1, 0, speed + sign_side * .8, kind)
		Shot.CURL: fan(field, position, player, 5, .4, speed, kind, -.22)
		Shot.CROSS, Shot.RING:
			var ring: bool = profile[2] == Shot.RING
			var count := 6 if ring else 4
			for i in count:
				var ray := aim.rotated(side, .24 if ring else .14).rotated(aim, TAU * i / count + (age if ring else 0.0))
				field.emit(position, ray, speed, kind)
			field.emit(position, aim, speed * .82, kind)
	return float(profile[6]) + rng.randf_range(-.15, .25)

func special_drops() -> Array[int]:
	var drops: Array[int] = []
	if rng.randf() < .35:
		drops.append([Loot.Kind.NECTAR, Loot.Kind.DEW, Loot.Kind.COIN, Loot.Kind.ECTOPLASM, Loot.Kind.FLUFF, Loot.Kind.DEW][variant / Catalog.PER_AREA])
	return drops
