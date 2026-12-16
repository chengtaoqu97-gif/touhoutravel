extends RefCounted
## One timetable entry and one small state machine per actor; never create or
## free actors during a shift. The encounter retains ownership of rewards, AI,
## defeat flags, animation and its hitboxes. Day zero is the first playable day.
const Clock = preload("res://scripts/env/day_cycle.gd")
enum Rule { NEVER, DAILY, ALTERNATE }
enum State { PRESENT, LEAVING, AWAY, RETURNING, RESTING }

# Dawn / day / dusk / midnight, in day_cycle.gd phase order.
const E := Rule.ALTERNATE
const D := Rule.DAILY
const N := Rule.NEVER
const DAYS := {
	"rumia": [E, E, E, D],
	"cirno": [E, E, E, N],
	"aya": [N, D, N, N],
	"meiling": [D, D, D, N],
	"patchouli": [D, D, D, D],
}
# Outbound path in world metres, duration in seconds. The gatekeeper
# follows the approach road; Aya ascends above the ridge; Cirno heads
# out over the water. Other characters may use the default flight.
const FLIGHTS := {
	"rumia": Vector4(-28., 35., -31., 4.5),
	"cirno": Vector4(-17., 14., -53., 4.2),
	"aya": Vector4(31., 49., -53., 3.5),
	"meiling": Vector4(-29., 10., 31., 4.5),
}
const DEFAULT_FLIGHT := Vector4(28., 24., -32., 4.0)

var id: String
var state := State.PRESENT
var velocity := Vector3.ZERO
var _flight: Vector4
var _progress := 0.0
var _anchor := Vector3.ZERO
var _offset := Vector3.ZERO

func _init(character: String) -> void:
	id = character
	_flight = FLIGHTS.get(id, DEFAULT_FLIGHT)

static func is_due(character: String, day: int, seconds: float) -> bool:
	# Unregistered characters keep their existing behaviour.
	if not DAYS.has(character): return true
	var rule: int = DAYS[character][Clock.phase_at(seconds)]
	return rule == D or (rule == E and day % 2 == 0)

static func clock(world: Node) -> float:
	# As for the existing forest/shore route, light previews can preview
	# a shift, but must never advance the persisted calendar or trust.
	if world.lighting_preview >= 0:
		return Clock.PREVIEW_TIMES[world.lighting_preview]
	return world.world_time

func present() -> bool:
	return state == State.PRESENT

func travelling() -> bool:
	return state == State.LEAVING or state == State.RETURNING

func reset(world: Node, body: Node3D) -> void:
	# Only on load or explicit recall; no one-frame flash at a closed site.
	if world.pack.rest_seconds.has(id):
		state = State.RESTING
	else:
		state = State.PRESENT if is_due(id, world.world_day, clock(world)) else State.AWAY
	body.visible = present()
	velocity = Vector3.ZERO
	_progress = 0.0 if present() else 1.0

func expected(world: Node) -> bool:
	var time := clock(world)
	# On an off-day the night shift starts its return leg just early
	# enough to reach the forest lookout by the midnight boundary.
	if id == "rumia" and time >= Clock.PHASE_ENDS[2] - _flight.w:
		return true
	return is_due(id, world.world_day, time)

static func migration_locked(world: Node) -> bool:
	return world.paused or world.suspended or world.dialogue_active or is_instance_valid(world.mansion_visit) or world.combat.current_boss().active

func advance(world: Node, body: Node3D, home: Vector3, dt: float) -> bool:
	# Call from idle AI only. No generic visibility writes in a battle:
	# several phases deliberately hide the model while collision stays live.
	if migration_locked(world):
		return present()
	if world.pack.rest_seconds.has(id) or state == State.RESTING:
		reset(world, body)
		return present()
	var due := expected(world)
	if (state == State.PRESENT and due) or (state == State.AWAY and not due):
		return present()
	var offset := Vector3(_flight.x, _flight.y, _flight.z)
	if state == State.PRESENT:
		_anchor = body.global_position
		# A patrol can already be dozens of metres from its original home.
		# Fly away, never end up hiding right back at the encounter marker.
		var radial := _anchor - home
		radial.y = 0.
		if radial.length_squared() > 16. and radial.dot(offset) < 0.:
			offset.x = -offset.x
			offset.z = -offset.z
		_offset = offset
		_progress = 0.0
	elif state == State.AWAY:
		_anchor = home
		_offset = offset
		_progress = 1.0
		body.global_position = _anchor + _offset
		body.show()
	# Reversing a light preview mid-flight just reverses the same arc.
	state = State.RETURNING if due else State.LEAVING
	_progress = move_toward(_progress, 0.0 if due else 1.0, minf(dt, .2) / _flight.w)
	var u := smoothstep(0., 1., _progress)
	var arc := sin(u * PI)
	var lateral := Vector3(-_offset.z, 0., _offset.x).normalized()
	var p := _anchor + _offset * u + (Vector3.UP * 6.0 + lateral * 2.4) * arc
	if id == "meiling":
		# Stay outside the ironwork and take the path to the left.
		p.x = _anchor.x + _offset.x * u
		p.z = _anchor.z + _offset.z * u + arc * 1.3
	if _progress > 0. and world.geo != null:
		p.y = maxf(p.y, world.geo.height(Vector2(p.x,p.z)) + .08)
	velocity = (p - body.global_position) / maxf(dt, .0001)
	body.global_position = p
	if _progress >= 1.0:
		state = State.AWAY
		velocity = Vector3.ZERO
		body.hide()
	elif _progress <= 0.0:
		state = State.PRESENT
		velocity = Vector3.ZERO
	return present()
