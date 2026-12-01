extends RefCounted
## Gameplay values shared by every visible grass and water material.

const Geography = preload("res://scripts/env/landscape.gd")
const POSITION := &"genso_rider_position"
const VELOCITY := &"genso_flight_velocity"
const ACTIVE := &"genso_flight_active"
const TAKEOFF_ORIGIN := &"genso_takeoff_position"
const TAKEOFF_STRENGTH := &"genso_takeoff_impulse"
const TAKEOFF_RADIUS := &"genso_takeoff_radius"
const WATER_CONTACT := &"genso_water_contact"

static func update(geo: Geography, position: Vector3, velocity: Vector3,
		flying: bool, launch_position: Vector3, launch_strength: float, launch_age: float) -> float:
	var contact := water_contact(geo, position) if flying else 0.0
	RenderingServer.global_shader_parameter_set(POSITION, position)
	RenderingServer.global_shader_parameter_set(VELOCITY, velocity)
	RenderingServer.global_shader_parameter_set(ACTIVE, float(flying))
	RenderingServer.global_shader_parameter_set(WATER_CONTACT, contact)
	RenderingServer.global_shader_parameter_set(TAKEOFF_ORIGIN, launch_position)
	RenderingServer.global_shader_parameter_set(TAKEOFF_STRENGTH, launch_strength)
	RenderingServer.global_shader_parameter_set(TAKEOFF_RADIUS, 0.9 + 18.0 * clampf(launch_age, 0.0, 0.9))
	return contact


static func water_contact(geo: Geography, position: Vector3) -> float:
	if position.y >= 2.8 or position.y < 0.0:
		return 0.0
	var map_position := Vector2(position.x, position.z)
	if not Rect2(geo.MIN_BOUND, geo.MAX_BOUND - geo.MIN_BOUND).has_point(map_position):
		return 0.0
	var depth := -geo.height(map_position)
	return smoothstep(0.12, 0.65, depth) * (1.0 - smoothstep(0.9, 2.8, position.y))


static func clear() -> void:
	RenderingServer.global_shader_parameter_set(VELOCITY, Vector3.ZERO)
	RenderingServer.global_shader_parameter_set(ACTIVE, 0.0)
	RenderingServer.global_shader_parameter_set(WATER_CONTACT, 0.0)
	RenderingServer.global_shader_parameter_set(TAKEOFF_STRENGTH, 0.0)
