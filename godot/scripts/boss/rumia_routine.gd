extends RefCounted
## 0 is the south shore, 1 is the air over the forest entrance.
const Clock = preload("res://scripts/env/day_cycle.gd")
const TRAVEL_SECONDS := 20.0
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
	progress = scheduled(time)
	speaking = 0.

func travel(dt: float, time: float) -> void:
	# A manual clock preview still lets her fly between both places.
	progress = move_toward(progress, scheduled(time), dt / 8.)
	speaking = maxf(0., speaking - dt)

func point(geo: RefCounted) -> Vector3:
	var a := smoothstep(0.,1.,progress)
	var point_on_route := shore.lerp(forest,a)
	var lift := sin(PI*progress)
	point_on_route.z -= 65.*lift*lift
	point_on_route.y = maxf(point_on_route.y, geo.height(Vector2(point_on_route.x,point_on_route.z))+36.*lift) + 48.*lift
	return point_on_route

func dialogue() -> String:
	var text: String = LINES[line_index]
	line_index = (line_index + 1) % LINES.size()
	speaking = 3.6
	return "露米娅：「" + text + "」"
