extends RefCounted
## Misty Lake north-east hillside, entirely above the surveyed shoreline.
## Keep TERRACE_* and approach sampling in step with atlas_ground.gdshader.
const PREVIOUS_ORIGIN := Vector2(185.0, -1768.0)
const ORIGIN := Vector2(370.0, -1880.0)
const DECK := 22.75
const HALF_WIDTH := 38.
const REAR := -15.
const FRONT := 50.
const CUT := 2.8
const TERRACE_MARGIN := 23.0
const GRADE_ENVELOPE := Rect2(-62.0,-39.0,124.0,113.0)
# From the open front gate to a traveler-accessible dry grass bank. These
# are local offsets, shared by the texture baker, tree exclusions and tests.
const PATH := [
	Vector2(0.,50.), Vector2(0.,56.), Vector2(-1.,62.), Vector2(-4.,68.),
	Vector2(-10.,74.), Vector2(-22.,82.), Vector2(-39.,90.), Vector2(-53.,99.),
	Vector2(-60.,109.), Vector2(-64.,122.), Vector2(-71.,135.), Vector2(-81.,145.),
	Vector2(-94.,154.), Vector2(-108.,162.), Vector2(-120.,171.),
	Vector2(-128.,181.), Vector2(-137.,186.),
]
const TRAIL_RECT := Rect2(-149.,46.,155.,151.)
const TRAIL_SIGN := Vector2(-136.,191.)

static func footprint() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-HALF_WIDTH+CUT,REAR), Vector2(HALF_WIDTH-CUT,REAR), Vector2(HALF_WIDTH,REAR+CUT),
		Vector2(HALF_WIDTH,FRONT-CUT), Vector2(HALF_WIDTH-CUT,FRONT), Vector2(-HALF_WIDTH+CUT,FRONT),
		Vector2(-HALF_WIDTH,FRONT-CUT), Vector2(-HALF_WIDTH,REAR+CUT),
	])

static func edge_distance(q: Vector2) -> float:
	var box := (q-Vector2(0.,17.5)).abs()-Vector2(HALF_WIDTH,32.5)
	return maxf(maxf(box.x,box.y),(box.x+box.y+CUT)*.70710678)

static func on_deck(p: Vector2) -> bool:
	return edge_distance(p-ORIGIN)<=0.

static func approach_distance(q: Vector2) -> float:
	var d := INF
	for i in PATH.size()-1:
		var closest := Geometry2D.get_closest_point_to_segment(q,PATH[i],PATH[i+1])
		d = minf(d,q.distance_squared_to(closest))
	return sqrt(d)

static func height(p: Vector2, base: float) -> float:
	var q := p-ORIGIN
	if not GRADE_ENVELOPE.has_point(q):
		return base
	# No retaining strip: grade the existing ground right into the courtyard
	# at deck height. Only alter high, dry ground, using a gentle feather.
	var distance := edge_distance(q)
	return lerpf(base,DECK-.05,1.-smoothstep(0.,TERRACE_MARGIN,distance))

static func grove(p: Vector2) -> float:
	var q := p-ORIGIN
	if absf(q.x)>=132. or q.y<=-110. or q.y>=28.:
		return 0.
	# Irregular bands of mature trees behind and past both side walls.
	# Never add or enlarge trees directly in front of the facade/gate.
	var sides := smoothstep(48.,69.,absf(q.x)) * (1.-smoothstep(100.,132.,absf(q.x)))
	sides *= (1.-smoothstep(9.,28.,q.y)) * (1.-smoothstep(60.,88.,-q.y))
	var rear := smoothstep(23.,39.,-q.y) * (1.-smoothstep(76.,110.,-q.y))
	rear *= 1.-smoothstep(77.,117.,absf(q.x))
	return maxf(sides,rear)

static func excludes_tree(p: Vector2, crown_margin: float) -> bool:
	var q := p-ORIGIN
	if absf(q.x)<=HALF_WIDTH+crown_margin and q.y>=REAR-crown_margin and q.y<=FRONT+crown_margin:
		if edge_distance(q)<crown_margin:
			return true
	if q.y>43. and q.y<100.+crown_margin*.4 and absf(q.x)<10.+crown_margin*.56:
		return true
	var clearance := clampf(crown_margin*.56,4.0,11.5)
	return TRAIL_RECT.grow(clearance).has_point(q) and approach_distance(q)<clearance
