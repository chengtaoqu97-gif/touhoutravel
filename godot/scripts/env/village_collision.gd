extends RefCounted



const Site = preload("res://scripts/env/village_site.gd")
const MISS:= Vector4(0.0, 0.0, 0.0, 2.0)
const EPS:= 1e-05

class Hull:
	var bounds: AABB
	var planes: Array[Plane] = []

var pieces: Array[Hull] = []
var envelope: AABB

func configure() -> void:
	pieces.clear()
	_canal_quarter()
	_build_south_market_and_gates()
	_build_outer_cottages()
	_build_izakaya_ne()
	_build_river_bridge()
	if not pieces.is_empty():
		envelope = pieces[0].bounds
		for h in pieces:
			envelope = envelope.merge(h.bounds)

func _plane(h: Hull, p: Vector3, q: Vector3, r: Vector3, inside: Vector3) -> void:
	var n:= (q - p).cross(r - p).normalized()
	if n.length_squared() < 0.5:
		return
	if n.dot(inside - p) > 0.0:
		n = - n
	h.planes.append(Plane(n, n.dot(p)))

func _loft(lower: Array[Vector3], upper: Array[Vector3]) -> void:
	var h:= Hull.new()
	var lo:= Vector3.INF
	var hi:= - Vector3.INF
	var center:= Vector3.ZERO
	for i in lower.size():
		center += lower[i] + upper[i]
		lo = lo.min(lower[i]).min(upper[i])
		hi = hi.max(lower[i]).max(upper[i])
	center /= float(2 * lower.size())
	h.bounds = AABB(lo, hi - lo)
	_plane(h, lower[0], lower[1], lower[2], center)
	_plane(h, upper[0], upper[1], upper[2], center)
	for i in lower.size():
		var j:= (i + 1) % lower.size()
		if lower[i].is_equal_approx(lower[j]):
			_plane(h, upper[i], upper[j], lower[i], center)
		else:
			_plane(h, lower[i], lower[j], upper[j], center)
	if h.planes.size() >= 4:
		pieces.append(h)

func _ring(x: float, z: float, radius: float, y: float, n: int) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for i in n:
		var a:= (float(i) - 0.5) * TAU / float(n)
		var r:= radius / cos(PI / float(n))
		pts.append(Vector3(x + r * sin(a), y, z + r * cos(a)))
	return pts

func _round(x: float, z: float, y0: float, y1: float, r0: float, r1: float, n: int = 8) -> void:
	_loft(_ring(x, z, r0, y0, n), _ring(x, z, r1, y1, n))

func _rect(x: float, z: float, w: float, d: float, y: float, yaw:= 0.0) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for v: Vector2 in [Vector2( - w, - d), Vector2(w, - d), Vector2(w, d), Vector2( - w, d)]:
		var p:= v.rotated(yaw) * 0.5
		pts.append(Vector3(x + p.x, y, z + p.y))
	return pts

func _box(x: float, z: float, w: float, d: float, y0: float, y1: float, yaw:= 0.0) -> void:
	_loft(_rect(x, z, w, d, y0, yaw), _rect(x, z, w, d, y1, yaw))

func _hip(x: float, z: float, y0: float, y1: float, w0: float, d0: float, w1: float, d1: float, yaw:= 0.0) -> void:
	_loft(_rect(x, z, w0, d0, y0, yaw), _rect(x, z, w1, d1, y1, yaw))

func _along(a: Vector2, b: Vector2, width: float, y0: float, y1: float) -> void:
	var mid:= a.lerp(b, 0.5)
	_box(mid.x, mid.y, a.distance_to(b), width, y0, y1, (b - a).angle())

func _house(x: float, z: float, w: float, d: float, wall_h: float, roof_top: float, ridge_along_x:= true, base_y:= 0.0, yaw:= 0.0) -> void:
	_box(x, z, w, d, base_y - 0.35, base_y + wall_h, yaw)
	var rw1:= (w * 0.48) if ridge_along_x else 0.45
	var rd1:= 0.45 if ridge_along_x else (d * 0.48)
	_hip(x, z, base_y + wall_h - 0.05, base_y + roof_top, w + 1.1, d + 1.1, rw1, rd1, yaw)

func _canal_quarter() -> void:
	for block: Array in Site.Blocks.HOUSES:
		_house(block[0],block[1],block[2],block[3],block[4],block[5],block[2]>=block[3])
	for x: float in [-58.,58.]:
		_house(x,-74.,14.,12.,5.2,8.6)
	# Restored Gensokyo-3D landmarks: Unshou-an, village well, Inari Shrine + Torii, Kappa Warehouse + Mouse Hokora
	_house(-24.7,-23.5,5.2,11.4,3.8,5.5,false)
	_box(1.8,-16.8,2.3,2.3,-.25,3.3)
	_box(81.5,20.8,2.8,2.8,-.25,3.3)
	_box(78.2,19.52,0.42,0.42,-.2,3.6)
	_box(78.2,22.08,0.42,0.42,-.2,3.6)
	_house(-114.6,31.0,13.4,11.2,3.8,7.6,true)
	_box(-107.1,25.2,2.2,3.8,-.2,3.6)
	_round(-25.65,2.88,-.25,3.85,1.72,.85)
	_box(-8.5,2.7,3.1,.65,-.25,2.25)
	_box(19.9,34.2,3.25,3.25,-.25,15.5)
	# Foot traffic crosses on the three bridge decks and steps out onto the Willow Bridge cooling terrace.
	var edge := Site.CHANNEL.position.x
	for x: float in Site.CROSSINGS:
		var span := 1.95 if x==3.84 else 1.52
		if is_equal_approx(x, 40.96):
			# Split canal blocker around the walkable riverside cooling deck (X=13.9..25.8, Z=8.35..15.4)
			_box((edge+13.9)*.5,14.08,13.9-edge,11.4,-1.,.26)
			_box((13.9+25.8)*.5,17.6,11.9,4.4,-1.,.26)
			_box((25.8+x-span)*.5,14.08,x-span-25.8,11.4,-1.,.26)
			# Cooling terrace perimeter railings (keep north entry X=18.5..21.15 open)
			_box(13.94,11.85,.22,7.1,-.2,1.32)
			_box(25.74,11.85,.22,7.1,-.2,1.32)
			_box(19.84,15.38,11.9,.22,-.2,1.32)
			_box(16.22,8.35,4.55,.22,-.2,1.32)
			_box(23.45,8.35,4.55,.22,-.2,1.32)
		else:
			_box((edge+x-span)*.5,14.08,x-span-edge,11.4,-1.,.26)
		for side in [-1,1]:
			_box(x+side*span,14.08,.20,11.78,-.4,1.43)
		edge = x+span
	_box((edge+69.)*.5,14.08,69.-edge,11.4,-1.,.26)

func _build_south_market_and_gates() -> void:

	_box(-7.6, 98.0, 7.0, 7.6, -0.4, 5.4)
	_box(7.6, 98.0, 7.0, 7.6, -0.4, 5.4)
	_box(0.0, 98.0, 22.2, 7.4, 5.2, 8.6)
	_hip(0.0, 98.0, 8.5, 13.4, 24.0, 9.2, 11.5, 0.6)

	_along(Vector2(-68.0, 98.0), Vector2(-11.2, 98.0), 1.1, -0.3, 3.4)
	_along(Vector2(11.2, 98.0), Vector2(68.0, 98.0), 1.1, -0.3, 3.4)


	for g: Vector3 in [Vector3(-101.0, 0.0, 0.0), Vector3(101.0, 0.0, 0.0), Vector3(101.0, -52.0, 0.0)]:
		_box(g.x, g.y - 4.8, 1.4, 1.4, -0.3, 5.8)
		_box(g.x, g.y + 4.8, 1.4, 1.4, -0.3, 5.8)
		_hip(g.x, g.y, 4.7, 7.6, 3.6, 12.2, 0.4, 6.2)


	for sx: float in [-1.0, 1.0]:
		for sz: float in [62.0, 73.0, 84.0]:
			_box(sx * 13.5, sz, 5.0, 4.0, 0.0, 3.2)


	_house(36.0, 72.0, 22.0, 14.5, 6.6, 11.0, true)
	_house(60.0, 72.0, 14.5, 12.5, 5.4, 8.8, true)
	_house(-36.0, 72.0, 21.0, 14.0, 6.0, 10.2, true)
	_house(-60.0, 72.0, 14.5, 12.5, 5.2, 8.6, true)

func _build_outer_cottages() -> void:
	_house(-92.0, 28.0, 12.0, 10.0, 4.5, 7.6, false)
	_house(-92.0, -28.0, 12.0, 10.0, 4.6, 7.8, false)
	_house(92.0, 28.0, 12.0, 10.0, 4.5, 7.6, false)
	_house(92.0, -24.0, 12.5, 10.5, 4.7, 7.9, false)

func _build_izakaya_ne() -> void:
	var by:= Site.IZAKAYA_DECK - Site.DECK

	_house(144.5, -96.5, 11.5, 8.5, 4.2, 7.4, true, by, -0.32)
	_box(137.0, -89.5, 3.8, 2.4, by, by + 2.8, 0.25)
	_box(133.5, -97.0, 2.6, 2.6, by, by + 0.85)

func _build_river_bridge() -> void:


	var segs:= 14
	var z0:= Site.BRIDGE_NORTH_Z
	var z1:= Site.BRIDGE_SOUTH_Z
	for i in segs:
		var za:= lerpf(z0, z1, float(i) / float(segs))
		var zb:= lerpf(z0, z1, float(i + 1) / float(segs))
		var zm:= (za + zb) * 0.5
		var ym:= Site.bridge_deck_height(zm) - Site.DECK
		var dz:= zb - za + 0.15
		for side: float in [-1.0, 1.0]:
			_box(side * 4.72, zm, 0.62, dz, ym - 0.8, ym + 1.18)

	for pz: float in [306.0, 326.0, 351.0, 376.0, 396.0]:
		var py_top:= Site.bridge_deck_height(pz) - Site.DECK - 0.35
		_box(0.0, pz, 10.2, 2.8, -26.5, py_top)

func walk_height(world_pos: Vector3) -> float:
	var q:= Vector2(world_pos.x, world_pos.z) - Site.ORIGIN

	if absf(q.x) <= Site.BRIDGE_HALF_WALK + 0.25 and q.y >= Site.BRIDGE_NORTH_Z - 0.6 and q.y <= Site.BRIDGE_SOUTH_Z + 0.6:
		var zc:= clampf(q.y, Site.BRIDGE_NORTH_Z, Site.BRIDGE_SOUTH_Z)
		return Site.bridge_deck_height(zc)

	if q.x >= 13.9 and q.x <= 25.8 and q.y >= 8.1 and q.y <= 15.4:
		return Site.DECK + 0.17

	for x: float in Site.CROSSINGS:
		if absf(q.x-x)<2.28 and absf(q.y-14.08)<6.55:
			var u := (q.y-14.08)/6.55
			return Site.DECK+(.56 if x==3.84 else .30)*(1.-u*u)
	if Site.on_deck(q+Site.ORIGIN) or q.distance_to(Site.KAPPA_LOCAL) <= Site.KAPPA_RADIUS + 2.0:
		return Site.DECK
	return -1000.0

func contains(local_point: Vector3) -> bool:
	if not envelope.has_point(local_point):
		return false
	for h in pieces:
		if not h.bounds.has_point(local_point):
			continue
		var inside:= true
		for face in h.planes:
			if face.distance_to(local_point) > EPS:
				inside = false
				break
		if inside:
			return true
	return false

func sweep(local_point: Vector3, delta: Vector3, radius: float) -> Vector4:
	var end:= local_point + delta
	var extent:= Vector3.ONE * radius
	var lo:= local_point.min(end) - extent
	var hi:= local_point.max(end) + extent
	var span:= AABB(lo, hi - lo)
	if not span.intersects(envelope):
		return MISS
	var best:= MISS
	for h in pieces:
		if not span.intersects(h.bounds):
			continue
		var hit:= _sweep_hull(h, local_point, delta, radius)
		if hit.w < best.w:
			best = hit
	return best

func _sweep_hull(h: Hull, point: Vector3, delta: Vector3, radius: float) -> Vector4:
	var enter:= - INF
	var exit:= 1.0
	var normal:= Vector3.ZERO
	var push_depth:= - INF
	var push:= Vector3.ZERO
	for face in h.planes:
		var distance:= face.distance_to(point) - radius
		var velocity:= face.normal.dot(delta)
		if distance > push_depth:
			push_depth = distance
			push = face.normal
		if absf(velocity) < EPS:
			if distance > 0.0:
				return MISS
			continue
		var t:= - distance / velocity
		if velocity < 0.0 and t > enter:
			enter = t
			normal = face.normal
		elif velocity > 0.0 and t < exit:
			exit = t
		if enter > exit:
			return MISS
	if enter > 1.0 or exit < 0.0:
		return MISS
	if enter < 0.0:
		if push_depth >= - maxf(0.065, radius) and push.dot(delta) < - EPS:
			return Vector4(push.x, push.y, push.z, 0.0)
		return MISS
	return Vector4(normal.x, normal.y, normal.z, enter)
