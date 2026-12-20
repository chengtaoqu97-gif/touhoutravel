class_name WildEnemyBase
extends Node3D
## Shared logic for pooled wild yokai. The node only carries the hit-sphere centre and
## behaviour; its species' MultiMesh in wild_ecology.gd draws the body.
enum Species { FAIRY, KEDAMA, SUNFLOWER, PHANTOM }
enum Kind { RED = 6, BLUE = 7, GREEN = 8, GOLD = 9, PURPLE = 10, PEARL = 11, INDIGO = 12 }
const Field = preload("res://scripts/boss/ice_field.gd")
const FADE_SECONDS := .9
const POP_SECONDS := .32

var species: int = Species.FAIRY
var max_hp := 30
var hp := 0
var hit_radius := .5
var aggro_radius := 20.0
var leash := 12.0
var body_scale := 1.0
var cruise := 4.0
var variant := 0
var seed_value := 0.0
var in_use := false
var engaged := false
var leaving := false
var fade := 0.0
var age := 0.0
var hit_age := 9.0
var dying := -1.0
var fire_clock := 2.0
var anchor := Vector3.ZERO
var slot := Vector3.ZERO
var velocity := Vector3.ZERO
var yaw := 0.0
var bank := 0.0
var pitch := 0.0
var sway := 0.0
var _accel := Vector3.ZERO
var rng := RandomNumberGenerator.new()

func spawn(at: Vector3, offset: Vector3, kind_variant: int, seed_in: float) -> void:
	in_use = true
	engaged = false
	leaving = false
	dying = -1.0
	fade = 0.0
	age = seed_in * 9.0
	hit_age = 9.0
	hp = max_hp
	anchor = at
	slot = offset
	variant = kind_variant
	seed_value = seed_in
	rng.seed = int(seed_in * 100000.0) + 17
	velocity = Vector3.ZERO
	bank = 0.0
	pitch = 0.0
	sway = 0.0
	position = at + offset
	yaw = rng.randf_range(-PI, PI)
	fire_clock = first_volley()
	_configure()

func retire() -> void:
	in_use = false
	engaged = false
	position = Vector3(0, -9999, 0)

## Can be hit, homed on and draws aggro.
func live() -> bool:
	return in_use and hp > 0 and dying < 0.0 and not leaving and fade > .35

func gone() -> bool:
	return not in_use or (dying >= POP_SECONDS) or (leaving and fade <= 0.0)

## Returns true on the hit that defeats it.
func hit(amount: int) -> bool:
	if not live() or amount <= 0:
		return false
	hp = maxi(0, hp - amount)
	hit_age = 0.0
	_on_hit()
	if hp == 0:
		dying = 0.0
		return true
	return false

func advance(dt: float, player: Vector3, field: Field, calm: bool) -> void:
	age += dt
	hit_age += dt
	if dying >= 0.0:
		dying += dt
		return
	fade = move_toward(fade, 0.0 if leaving else 1.0, dt / FADE_SECONDS)
	var goal := _combat_goal(player) if engaged and not leaving else _idle_goal()
	_steer(dt, goal, player)
	_animate(dt)
	if engaged and not calm and not leaving and fade > .8:
		fire_clock -= dt
		_windup(dt, player)
		if fire_clock <= 0.0:
			fire_clock = _fire(field, player)

func _steer(dt: float, goal: Vector3, player: Vector3) -> void:
	var prior := velocity
	var desired := ((goal - position) * 1.6).limit_length(cruise * (1.8 if engaged else 1.0))
	velocity = velocity.lerp(desired, 1.0 - exp(-dt * 2.6))
	position += velocity * dt
	_accel = _accel.lerp((velocity - prior) / maxf(dt, .001), 1.0 - exp(-dt * 6.0))
	var heading := player - position if engaged else velocity
	if Vector2(heading.x, heading.z).length_squared() > .0004:
		var target := atan2(-heading.x, -heading.z)
		yaw = lerp_angle(yaw, target, 1.0 - exp(-dt * (5.0 if engaged else 2.2)))
	# Lean into the travel: forward pitch with speed, bank up to 15 degrees with lateral motion.
	var forward := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var along := velocity.dot(forward)
	var lateral := velocity.dot(right) + _accel.dot(right) * .25
	bank = lerpf(bank, clampf(-lateral * .07, -deg_to_rad(15.0), deg_to_rad(15.0)), 1.0 - exp(-dt * 4.0))
	pitch = lerpf(pitch, clampf(along * .045, -.12, .30), 1.0 - exp(-dt * 3.0))
	# Hair and hem lag behind the acceleration.
	sway = lerpf(sway, clampf(_accel.dot(forward) * .25 + along * .05, -1.0, 1.0), 1.0 - exp(-dt * 5.0))

func flash() -> float:
	return clampf(1.0 - hit_age / .16, 0.0, .99)

func visibility() -> float:
	if dying >= 0.0:
		return clampf(1.0 - dying / POP_SECONDS, 0.0, 1.0)
	return fade

func render_transform() -> Transform3D:
	var pop := 1.0 + .35 * smoothstep(0.0, POP_SECONDS, maxf(dying, 0.0))
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch) * Basis(Vector3.BACK, bank)
	return Transform3D(basis.scaled(Vector3.ONE * body_scale * pop * (.85 + .15 * fade)), position + _bob())

func render_custom() -> Color:
	return Color(float(variant) + flash(), seed_value, visibility(), sway)

## Drops ------------------------------------------------------------------------
## [small P, large P, blue points]
func power_drops() -> Vector3i:
	return Vector3i(2, 0, 1)

## Loot kinds from wild_loot.gd that this defeat yields.
func special_drops() -> Array[int]:
	return []

## Species hooks ----------------------------------------------------------------
func _configure() -> void:
	pass

func first_volley() -> float:
	return rng.randf_range(1.2, 2.2)

func _idle_goal() -> Vector3:
	return anchor + slot

func _combat_goal(player: Vector3) -> Vector3:
	# Hold a readable stand-off distance, staying within the leash of home.
	var home := anchor + slot
	var to_player := player - home
	var reach := clampf(to_player.length() - 11.0, 0.0, leash)
	return home + to_player.normalized() * reach + Vector3.UP * 1.2

func _animate(_dt: float) -> void:
	pass

func _bob() -> Vector3:
	return Vector3.ZERO

func _windup(_dt: float, _player: Vector3) -> void:
	pass

func _on_hit() -> void:
	pass

## Emits one volley and returns the wait before the next.
func _fire(_field: Field, _player: Vector3) -> float:
	return 3.0

## Aims `count` slow bullets in a fan about the direction to the player.
func fan(field: Field, from: Vector3, player: Vector3, count: int, spread: float, speed: float, kind: int, curve := 0.0) -> void:
	var dir := (player + Vector3.UP * .2 - from).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	for i in count:
		var t := 0.0 if count == 1 else (float(i) / (count - 1) - .5) * 2.0
		var aim := dir.rotated(Vector3.UP, t * spread).rotated(side, rng.randf_range(-.04, .04))
		field.emit(from, aim, speed, kind, curve * t)
