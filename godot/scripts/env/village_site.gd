extends RefCounted





const Blocks = preload("res://architecture/village/blocks.gd")
const CHANNEL := Rect2(-69.,8.35,138.,11.46)
const CROSSINGS := [-28.16,3.84,40.96]
const ORIGIN:= Vector2(-2520.0, -900.0)
const DECK:= 18.4

const HALF_WIDTH:= 112.0
const HALF_DEPTH:= 104.0
const REAR:= - HALF_DEPTH
const FRONT:= HALF_DEPTH
const CUT:= 18.0

const SHOULDER:= 6.0
const TERRACE_MARGIN:= 44.0
const GRADE_DROP:= 0.05


const IZAKAYA_LOCAL:= Vector2(140.0, -92.0)
const IZAKAYA_DECK:= 14.8
const IZAKAYA_RADIUS:= 20.0
const IZAKAYA_MARGIN:= 24.0

const KAPPA_LOCAL:= Vector2(-114.5, 31.0)
const KAPPA_RADIUS:= 12.5
const KAPPA_MARGIN:= 18.0
const INARI_LOCAL:= Vector2(81.5, 20.8)
const WELL_LOCAL:= Vector2(1.8, -16.8)


const BRIDGE_NORTH_Z:= 296.0
const BRIDGE_SPAN_START_Z:= 308.0
const BRIDGE_SPAN_END_Z:= 394.0
const BRIDGE_SOUTH_Z:= 406.0
const BRIDGE_ABUTMENT_Y:= 3.4
const BRIDGE_CROWN_Y:= 8.2
const BRIDGE_HALF_WALK:= 4.35

const GRADE_ENVELOPE:= Rect2(-158.0, -152.0, 352.0, 604.0)

const NE_PATH:= [
	Vector2(78.0, -48.0),
	Vector2(108.0, -56.0),
	Vector2(124.0, -73.0),
	Vector2(140.0, -92.0),
]

static func edge_distance(q: Vector2) -> float:
	var box:= q.abs() - Vector2(HALF_WIDTH, HALF_DEPTH)
	return maxf(maxf(box.x, box.y), (box.x + box.y + CUT) * 0.70710678)

static func on_deck(p: Vector2) -> bool:
	return edge_distance(p - ORIGIN) <= 0.0

static func izakaya_world() -> Vector2:
	return ORIGIN + IZAKAYA_LOCAL

static func kappa_world() -> Vector2:
	return ORIGIN + KAPPA_LOCAL

static func bridge_center_world() -> Vector2:
	return ORIGIN + Vector2(0.0, (BRIDGE_NORTH_Z + BRIDGE_SOUTH_Z) * 0.5)

static func south_gate_world() -> Vector2:
	return ORIGIN + Vector2(0.0, FRONT + 6.0)

static func ne_path_distance(q: Vector2) -> float:
	var best:= INF
	for i in NE_PATH.size() - 1:
		var c:= Geometry2D.get_closest_point_to_segment(q, NE_PATH[i], NE_PATH[i + 1])
		best = minf(best, q.distance_squared_to(c))
	return sqrt(best)

static func bridge_deck_height(local_z: float) -> float:
	if local_z < BRIDGE_NORTH_Z or local_z > BRIDGE_SOUTH_Z:
		return -1000.0
	if local_z <= BRIDGE_SPAN_START_Z:
		var t_n:= clampf((local_z - BRIDGE_NORTH_Z) / (BRIDGE_SPAN_START_Z - BRIDGE_NORTH_Z), 0.0, 1.0)
		return BRIDGE_ABUTMENT_Y + 0.35 * smoothstep(0.0, 1.0, t_n)
	if local_z >= BRIDGE_SPAN_END_Z:
		var t_s:= clampf((BRIDGE_SOUTH_Z - local_z) / (BRIDGE_SOUTH_Z - BRIDGE_SPAN_END_Z), 0.0, 1.0)
		return BRIDGE_ABUTMENT_Y + 0.35 * smoothstep(0.0, 1.0, t_s)
	var u:= (local_z - BRIDGE_SPAN_START_Z) / (BRIDGE_SPAN_END_Z - BRIDGE_SPAN_START_Z) * 2.0 - 1.0
	var arch:= 1.0 - u * u
	return (BRIDGE_ABUTMENT_Y + 0.35) + (BRIDGE_CROWN_Y - (BRIDGE_ABUTMENT_Y + 0.35)) * arch

static func on_bridge(p: Vector2) -> bool:
	var q:= p - ORIGIN
	return absf(q.x) <= BRIDGE_HALF_WALK + 0.9 and q.y >= BRIDGE_NORTH_Z - 1.0 and q.y <= BRIDGE_SOUTH_Z + 1.0

static func height(p: Vector2, base: float) -> float:
	var q:= p - ORIGIN
	if not GRADE_ENVELOPE.has_point(q):
		return base
	var y:= base


	var d_town:= edge_distance(q)
	if d_town < TERRACE_MARGIN:
		var w_town:= 1.0 - smoothstep(SHOULDER, TERRACE_MARGIN, d_town)
		y = lerpf(y, DECK - GRADE_DROP, w_town)


	var d_kappa:= q.distance_to(KAPPA_LOCAL) - KAPPA_RADIUS
	if d_kappa < KAPPA_MARGIN:
		var w_kappa:= 1.0 - smoothstep(0.0, KAPPA_MARGIN, maxf(0.0, d_kappa))
		y = lerpf(y, DECK - GRADE_DROP, w_kappa)


	var d_iza:= q.distance_to(IZAKAYA_LOCAL) - IZAKAYA_RADIUS
	if d_iza < IZAKAYA_MARGIN:
		var w_iza:= 1.0 - smoothstep(0.0, IZAKAYA_MARGIN, maxf(0.0, d_iza))
		y = lerpf(y, IZAKAYA_DECK - GRADE_DROP, w_iza)
	if q.x > 72.0 and q.x < 152.0 and q.y > -104.0 and q.y < -36.0:
		var d_lane:= ne_path_distance(q)
		if d_lane < 18.0:
			var t_ne:= clampf((q.x - 104.0) / 34.0, 0.0, 1.0)
			var lane_y:= lerpf(DECK - GRADE_DROP, IZAKAYA_DECK - GRADE_DROP, smoothstep(0.0, 1.0, t_ne))
			var w_lane:= 1.0 - smoothstep(5.0, 18.0, d_lane)
			y = lerpf(y, lane_y, w_lane)


	if q.y > 96.0 and q.y < 308.0 and absf(q.x) < 28.0:
		var t_ramp:= clampf((q.y - 104.0) / 192.0, 0.0, 1.0)
		var ease_t:= t_ramp * t_ramp * (3.0 - 2.0 * t_ramp)
		var ramp_y:= lerpf(DECK - GRADE_DROP, BRIDGE_ABUTMENT_Y, ease_t)
		var w_x:= 1.0 - smoothstep(8.5, 28.0, absf(q.x))
		var w_z:= smoothstep(96.0, 112.0, q.y) * (1.0 - smoothstep(297.0, 308.0, q.y))
		y = lerpf(y, ramp_y, w_x * w_z)


	if q.y > 392.0 and q.y < 444.0 and absf(q.x) < 22.0:
		var t_sb:= clampf((q.y - 404.0) / 36.0, 0.0, 1.0)
		var sb_y:= lerpf(BRIDGE_ABUTMENT_Y, 7.2, smoothstep(0.0, 1.0, t_sb))
		var w_sb:= (1.0 - smoothstep(7.5, 22.0, absf(q.x))) * smoothstep(392.0, 401.0, q.y) * (1.0 - smoothstep(414.0, 444.0, q.y))
		y = lerpf(y, sb_y, w_sb)

	return y

static func street_weight(p: Vector2) -> float:
	var q:= p - ORIGIN
	if not GRADE_ENVELOPE.has_point(q):
		return 0.0
	var w:= 0.0
	if edge_distance(q) < 4.0:

		var plaza:= maxf(maxf(absf(q.x), absf(q.y)) - 22.5, (absf(q.x) + absf(q.y) - 32.0) * 0.70710678)
		w = maxf(w, 1.0 - smoothstep(0.0, 2.2, plaza))

		if q.y >= -84.0 and q.y <= 105.0:
			w = maxf(w, 1.0 - smoothstep(6.8, 8.2, absf(q.x)))
		if absf(q.x) <= 105.0:
			w = maxf(w, 1.0 - smoothstep(6.0, 7.4, absf(q.y)))

		if absf(q.x) <= 84.0:
			w = maxf(w, 1.0 - smoothstep(4.4, 5.6, absf(q.y - 48.0)))
			w = maxf(w, 1.0 - smoothstep(4.4, 5.6, absf(q.y + 48.0)))

		if absf(q.y) <= 80.0:
			w = maxf(w, 1.0 - smoothstep(4.0, 5.2, absf(absf(q.x) - 78.0)))

	if q.x > 72.0 and q.x < 164.0 and q.y > -116.0 and q.y < -36.0:
		w = maxf(w, 1.0 - smoothstep(3.2, 4.8, ne_path_distance(q)))
		w = maxf(w, 1.0 - smoothstep(13.5, 17.5, q.distance_to(IZAKAYA_LOCAL)))

	if q.distance_to(KAPPA_LOCAL) < KAPPA_RADIUS + 4.0:
		w = maxf(w, 1.0 - smoothstep(9.0, 14.0, q.distance_to(KAPPA_LOCAL)))

	if q.y >= 100.0 and q.y <= 304.0:
		w = maxf(w, 1.0 - smoothstep(5.8, 7.5, absf(q.x)))
	if q.y >= 398.0 and q.y <= 442.0:
		w = maxf(w, 1.0 - smoothstep(5.4, 7.2, absf(q.x)))
	return clampf(w, 0.0, 1.0)

static func excludes_grass(p: Vector2) -> bool:
	var q:= p - ORIGIN
	if not GRADE_ENVELOPE.has_point(q):
		return false
	if edge_distance(q) <= 3.5:
		return true
	if q.distance_to(IZAKAYA_LOCAL) <= IZAKAYA_RADIUS + 1.5:
		return true
	if q.distance_to(KAPPA_LOCAL) <= KAPPA_RADIUS + 2.0:
		return true
	return street_weight(p) > 0.22

static func excludes_tree(p: Vector2, crown_margin: float) -> bool:
	var q:= p - ORIGIN
	if not GRADE_ENVELOPE.grow(crown_margin).has_point(q):
		return false
	if edge_distance(q) < crown_margin + 3.0:
		return true
	if q.distance_to(IZAKAYA_LOCAL) < IZAKAYA_RADIUS + crown_margin * 0.85:
		return true
	if q.distance_to(KAPPA_LOCAL) < KAPPA_RADIUS + crown_margin * 0.85:
		return true
	if q.distance_to(INARI_LOCAL) < 4.5 + crown_margin * 0.45:
		return true
	if q.distance_to(WELL_LOCAL) < 3.0 + crown_margin * 0.4:
		return true
	var lane_clear:= clampf(crown_margin * 0.65, 5.5, 13.0)
	if q.x > 68.0 and q.x < 160.0 and q.y > -112.0 and q.y < -32.0 and ne_path_distance(q) < lane_clear:
		return true
	if absf(q.x) < 11.0 + crown_margin * 0.65 and q.y > 95.0 and q.y < 445.0:
		return true
	return false
