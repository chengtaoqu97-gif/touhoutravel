extends RefCounted
## 0 is the south shore, 1 is the air over the forest entrance.
const Clock = preload("res://scripts/env/day_cycle.gd")
const TRAVEL_SECONDS := 20.0
const ORBIT_RADIUS := 5.5
const ORBIT_PERIOD := 18.0
var angle := 0.0
var orbit_rate := 0.0
var roam_time := 0.0
const APPROACH_RADIUS := 27.0
const LINES := [
	"魔理莎，太阳落到湖里以后，水底也会变成晚上吗？",
	"是～这样吗？那我把这片水遮黑一点，你再数数，有几个月亮？",
	"上次你说十根手指是十进制。那只青蛙伸出脚来，又该怎么算呀？",
	"白天我想看看水里的云。等到夜里，你来森林入口抬头找我呀。",
]
var shore := Vector3.ZERO
var forest := Vector3.ZERO
var progress := 0.0
var speaking := 0.0
var line_index := 0

static func forest_site(geo: RefCounted) -> Vector2:
	var spawn: Vector2 = geo.forest_entry
	var forward := spawn.direction_to(geo.trail.sample_baked(42.))
	return spawn + forward * 46.

static func shore_site(geo: RefCounted) -> Vector2:
	var x: float = geo.lake_spawn.x + 4.
	return Vector2(x, geo.shore_z(x) + 2.8)

static func night(time: float) -> bool:
	return Clock.phase_at(time) == 3

static func scheduled(time: float) -> float:
	if time < TRAVEL_SECONDS: return 1. - time / TRAVEL_SECONDS
	return clampf((time - (Clock.PHASE_ENDS[2] - TRAVEL_SECONDS)) / TRAVEL_SECONDS, 0., 1.)

func configure(geo: RefCounted, time: float) -> void:
	forest = geo.point(forest_site(geo))
	forest.y = maxf(forest.y + 19., geo.point(geo.forest_entry).y + 21.)
	shore = geo.point(shore_site(geo)) + Vector3.UP * 1.25
	angle = 0.
	orbit_rate = 0.
	roam_time = 0.
	progress = scheduled(time)
	speaking = 0.

func travel(dt: float, time: float, smooth_night := false) -> void:
	# A manual clock preview still lets her fly between both places.
	if night(time) and not smooth_night:
		progress=1.
	else:
		progress=move_toward(progress, 1. if night(time) else scheduled(time), dt / 8.)
	speaking = maxf(0., speaking - dt)

func advance_orbit(dt: float, casting: bool) -> void:
	var desired := 0. if casting else TAU/ORBIT_PERIOD
	# Integrate the eased angular speed so pauses do not move her off the circle.
	var damping := 1.-exp(-dt*7.5)
	angle=fposmod(angle+desired*dt+(orbit_rate-desired)*damping/7.5,TAU)
	orbit_rate=lerpf(orbit_rate,desired,damping)

func orbit() -> Vector3:
	return forest + Vector3(cos(angle)*ORBIT_RADIUS, .65*sin(2.*angle), sin(angle)*ORBIT_RADIUS)

func point(geo: RefCounted) -> Vector3:
	var a := smoothstep(0.,1.,progress)
	var point_on_route := shore.lerp(orbit(),a)
	var lift := sin(PI*a)
	point_on_route.z -= 65.*lift*lift
	point_on_route.y = maxf(point_on_route.y, geo.height(Vector2(point_on_route.x,point_on_route.z))+36.*lift) + 48.*lift
	return point_on_route

## Peaceful roaming stays in the two existing neighborhoods and uses the
## safe migration route between them. The second harmonic varies her route
## without visible teleports or tying her movement to the player.
func neutral_point(dt: float, geo: RefCounted) -> Vector3:
	roam_time = fposmod(roam_time + dt, 180.0)
	var p := point(geo)
	var travel_blend := smoothstep(.0,.18,progress) * (1.-smoothstep(.82,1.,progress))
	if progress < .5:
		var t := roam_time * TAU/30.
		var radius := 3.2 + .7 * sin(t*2.)
		p.x += cos(t)*radius*(1.-travel_blend)
		p.z += sin(t+.28*sin(t*2.))*2.5*(1.-travel_blend)
		p.y = maxf(p.y,geo.height(Vector2(p.x,p.z))+1.20)
	else:
		var t := roam_time * TAU/36.
		p += Vector3(cos(t)*2.8,sin(t*2.)*.72,sin(t)*2.1)*(1.-travel_blend)
	return p

func dialogue() -> String:
	var text: String = LINES[line_index]
	line_index = (line_index + 1) % LINES.size()
	speaking = 3.6
	return "露米娅：「" + text + "」"
