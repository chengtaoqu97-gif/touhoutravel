extends RefCounted
## Misty Lake north-east hillside, entirely above the surveyed shoreline.
## Authoring units are local to the models; all site, route and world units are metres.
const PREVIOUS_ORIGIN := Vector2(185.0, -1768.0)
const ORIGIN := Vector2(370.0, -1880.0)
const DECK := 22.75
const SPAN := 1.55
const MANSION_SCALE := Vector3(SPAN,SPAN,SPAN)
const GROUNDS_SCALE := Vector3(SPAN,.82,SPAN)
const HALF_WIDTH := 38.0*SPAN
const REAR := -15.0*SPAN
const FRONT := 50.0*SPAN
const CENTER_Z := (REAR+FRONT)*.5
const HALF_DEPTH := (FRONT-REAR)*.5
const CUT := 2.8*SPAN
# The 4 m level grassy shoulder prevents terrain triangles cutting across the
# low courtyard mesh where the baked atlas and deck meet at lower terrain LODs.
const SHOULDER := 4.0
const TERRACE_MARGIN := 32.0
const GRADE_DROP := .075
const GRADE_ENVELOPE := Rect2(-HALF_WIDTH-TERRACE_MARGIN,REAR-TERRACE_MARGIN,
	2.*(HALF_WIDTH+TERRACE_MARGIN),FRONT-REAR+2.*TERRACE_MARGIN)
# Upper switchback starts at the new gate. Lower surveyed trail and sign at
# the bank stay put so access and existing outdoor saves still make sense.
const PATH := [
	Vector2(0.,77.5), Vector2(0.,83.), Vector2(-4.,90.), Vector2(-12.,96.),
	Vector2(-25.,101.), Vector2(-41.,107.), Vector2(-52.,116.), Vector2(-61.,126.),
	Vector2(-71.,135.), Vector2(-81.,145.), Vector2(-94.,154.), Vector2(-108.,162.),
	Vector2(-120.,171.), Vector2(-128.,181.), Vector2(-137.,186.),
]
const TRAIL_RECT := Rect2(-149.,72.,155.,125.)
const TRAIL_SIGN := Vector2(-136.,191.)

static func footprint() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-HALF_WIDTH+CUT,REAR), Vector2(HALF_WIDTH-CUT,REAR), Vector2(HALF_WIDTH,REAR+CUT),
		Vector2(HALF_WIDTH,FRONT-CUT), Vector2(HALF_WIDTH-CUT,FRONT), Vector2(-HALF_WIDTH+CUT,FRONT),
		Vector2(-HALF_WIDTH,FRONT-CUT), Vector2(-HALF_WIDTH,REAR+CUT),
	])

static func edge_distance(q: Vector2) -> float:
	var box := (q-Vector2(0.,CENTER_Z)).abs()-Vector2(HALF_WIDTH,HALF_DEPTH)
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
	return lerpf(base,DECK-GRADE_DROP,1.-smoothstep(SHOULDER,TERRACE_MARGIN,distance))

static func grove(p: Vector2) -> float:
	var q := (p-ORIGIN)/SPAN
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
	if q.y>FRONT-7.*SPAN and q.y<FRONT+55.+crown_margin*.4 and absf(q.x)<10.*SPAN+crown_margin*.60:
		return true
	var clearance := clampf(crown_margin*.56,4.0,11.5)
	return TRAIL_RECT.grow(clearance).has_point(q) and approach_distance(q)<clearance
