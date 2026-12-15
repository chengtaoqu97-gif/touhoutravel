extends RefCounted
## Small convex envelopes match the outdoor building, not a giant bounding box.
## Model-space dimensions mirror the two deterministic glTF bakers. All shapes
## are converted once to world metres (relative to the unscaled estate pivot).
const MISS := Vector4(0.,0.,0.,2.)
const EPS := .00001
class Hull:
	var bounds: AABB
	var planes: Array[Plane] = []
var pieces: Array[Hull] = []
var envelope: AABB
var factor := Vector3.ONE

func configure(mansion: Vector3, grounds: Vector3) -> void:
	pieces.clear()
	factor=grounds
	_build_garden()
	factor=mansion
	_build_palace()
	envelope=pieces[0].bounds
	for h in pieces:
		envelope=envelope.merge(h.bounds)

func _plane(h: Hull,p: Vector3,q: Vector3,r: Vector3,inside: Vector3) -> void:
	var n := (q-p).cross(r-p).normalized()
	if n.length_squared()<.5:return
	if n.dot(inside-p)>0.:n=-n
	h.planes.append(Plane(n,n.dot(p)))

# Extrusion between matching convex sections. The upper section may end in a
# ridge or a point; degenerate end planes are discarded by _plane().
func _loft(lower: Array[Vector3], upper: Array[Vector3]) -> void:
	var h := Hull.new()
	var lo := Vector3.INF
	var hi := -Vector3.INF
	var center := Vector3.ZERO
	var a: Array[Vector3] = []
	var b: Array[Vector3] = []
	for i in lower.size():
		a.append(lower[i]*factor)
		b.append(upper[i]*factor)
		center+=a[i]+b[i]
		lo=lo.min(a[i]).min(b[i])
		hi=hi.max(a[i]).max(b[i])
	center/=float(2*a.size())
	h.bounds=AABB(lo,hi-lo)
	_plane(h,a[0],a[1],a[2],center)
	_plane(h,b[0],b[1],b[2],center)
	for i in a.size():
		var j := (i+1)%a.size()
		if a[i].is_equal_approx(a[j]):
			_plane(h,b[i],b[j],a[i],center)
		else:
			_plane(h,a[i],a[j],b[j],center)
	if h.planes.size()>=4:
		pieces.append(h)

func _ring(x: float,z: float,radius: float,y: float,n: int) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for i in n:
		var a := (i-.5)*TAU/float(n)
		var r := radius/cos(PI/float(n))
		points.append(Vector3(x+r*sin(a),y,z+r*cos(a)))
	return points

func _round(x: float,z: float,y0: float,y1: float,r0: float,r1: float,n: int=12) -> void:
	_loft(_ring(x,z,r0,y0,n),_ring(x,z,r1,y1,n))

func _rect(x: float,z: float,w: float,d: float,y: float,a:=0.) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for v: Vector2 in [Vector2(-w,-d),Vector2(w,-d),Vector2(w,d),Vector2(-w,d)]:
		var p := v.rotated(a)*.5
		points.append(Vector3(x+p.x,y,z+p.y))
	return points

func _box(x: float,z: float,w: float,d: float,y0: float,y1: float,a:=0.) -> void:
	_loft(_rect(x,z,w,d,y0,a),_rect(x,z,w,d,y1,a))

func _hip(x: float,z: float,y0: float,y1: float,w0: float,d0: float,w1: float,d1: float) -> void:
	_loft(_rect(x,z,w0,d0,y0),_rect(x,z,w1,d1,y1))

func _along(a: Vector2,b: Vector2,width: float,y0: float,y1: float) -> void:
	var mid := a.lerp(b,.5)
	_box(mid.x,mid.y,a.distance_to(b),width,y0,y1,(b-a).angle())

func _extruded_arch_strip(a: Vector2,b: Vector2,aa: Vector2,bb: Vector2, origin: Vector2,
		half_depth: float,yaw: float) -> void:
	var face: Array[Vector3] = []
	var back: Array[Vector3] = []
	for p: Vector2 in [a,b,bb,aa]:
		var u := Vector2(p.x,-half_depth).rotated(yaw)+origin
		var v := Vector2(p.x,half_depth).rotated(yaw)+origin
		face.append(Vector3(u.x,p.y,u.y))
		back.append(Vector3(v.x,p.y,v.y))
	_loft(face,back)

# A real doorway/open arch remains open under its masonry. Piecewise hulls
# follow the same segment count as the sculpted arch rather than walling it off.
func _spandrel(x: float,z: float,y: float,radius: float,depth: float,top: float,yaw:=0.) -> void:
	for i in 14:
		var a := i*PI/14.
		var b := (i+1)*PI/14.
		var p := Vector2(radius*cos(a),y+radius*sin(a))
		var q := Vector2(radius*cos(b),y+radius*sin(b))
		_extruded_arch_strip(p,q,Vector2(p.x,top),Vector2(q.x,top),Vector2(x,z),depth*.5,yaw)

func _build_garden() -> void:
	# Matching chamfered boundary sections include the diagonal corner runs.
	var corners: Array[Vector2] = [
		Vector2(-1.82,49.31),Vector2(-34.86,49.31),Vector2(-37.40,46.96),
		Vector2(-37.40,-11.96),Vector2(-34.99,-14.45),Vector2(34.99,-14.45),
		Vector2(37.40,-11.96),Vector2(37.40,46.96),Vector2(34.86,49.31),Vector2(1.82,49.31),
	]
	for i in corners.size()-1:
		var a := corners[i]
		var b := corners[i+1]
		_along(a,b,.638,-.05,3.084)
		var n:=maxi(1,roundi(a.distance_to(b)/12.4))
		for j in n:
			if i in [0,8] and j==0 and i!=8:continue
			var p := a.lerp(b,float(j)/n)
			_box(p.x,p.y,1.01,1.01,0.,3.27)
	for k: float in [-1.,1.]:
		_box(k*2.24,49.17,1.41,1.42,0.,3.327)
		# Iron gates are held open, never close the central walkway.
		_box(k*1.82,48.25,.162,1.80,.15,3.21)
		_box(k*35.54,17.13,1.18,59.34,.03,2.35)
		_along(Vector2(k*1.66,44.85),Vector2(k*35.53,44.85),.94,.04,2.12)
		_box(k*2.07,44.85,.82,.87,.04,2.245)
	_along(Vector2(-35.38,-12.54),Vector2(35.38,-12.54),1.39,.04,2.21)
	for i in 16:
		var a:=i*PI/16.
		var b:=(i+1)*PI/16.
		var p := Vector2(1.66*cos(a),2.12+1.692*sin(a))
		var q := Vector2(1.66*cos(b),2.12+1.692*sin(b))
		var u := Vector2(2.13*cos(a),2.12+2.172*sin(a))
		var v := Vector2(2.13*cos(b),2.12+2.172*sin(b))
		_extruded_arch_strip(p,q,u,v,Vector2(0.,44.85),.42,0.)
	# Fountain rim and water are safe from foot/broom penetration, but broom
	# can pass in the air above the low bowl and around the narrower pedestal.
	_round(0.,32.6,0.,.182,4.09,3.94,24)
	_round(0.,32.6,.176,.63,3.94,3.95,24)
	_round(0.,32.6,.49,.82,1.17,.72,12)
	_round(0.,32.6,.81,1.43,.72,.38,12)
	_round(0.,32.6,1.42,1.75,.39,1.20,16)
	_round(0.,32.6,1.68,2.31,.235,.11,10)

func _build_palace() -> void:
	# Main three-storey wing plus closed front pavilion and its panelling.
	_box(0.,.6,42.,14.26,0.,13.69)
	_box(0.,1.,12.4,20.,0.,8.36)
	_box(0.,11.13,4.81,.55,1.03,5.35)
	_hip(0.,.6,13.68,16.76,42.86,14.96,39.1,10.72)
	_hip(0.,.6,16.75,17.63,39.16,10.78,37.88,9.77)
	_box(0.,4.34,8.8,9.66,8.37,15.52)
	_box(0.,12.96,7.36,4.38,8.19,8.50)
	_box(0.,14.94,7.1,.37,8.45,9.40)
	_spandrel(0.,14.59,4.88,3.03,.52,8.21)
	for k: float in [-1.,1.]:
		_round(k*3.34,14.62,1.05,1.70,.48,.33,10)
		_round(k*3.34,14.62,1.64,4.41,.32,.28,10)
		_round(k*3.34,14.62,4.36,4.96,.30,.44,10)
		_box(k*3.34,14.59,.62,.52,4.91,8.21)
		_spandrel(k*3.34,12.61,5.07,1.72,.53,8.21,-k*PI*.5)
		_box(k*4.97,12.29,2.64,3.29,0.,8.5)
		_box(k*5.48,9.1,1.72,3.9,8.45,15.08)
		_box(k*4.24,8.76,.40,4.65,15.46,16.65)
		var x := k*22.96
		_box(x,5.12,7.6,9.3,0.,18.63)
		_hip(x,5.12,18.61,19.72,8.41,10.13,6.74,8.46)
		_hip(x,5.12,19.70,26.15,6.74,8.46,.24,.32)
		_dome(k*22.18,-6.32,3.34,16.21)
		_dome(k*13.12,7.27,2.31,17.29)
		_box(k*21.68,-1.8,2.18,5.03,0.,14.11)
		_box(k*8.49,-2.15,1.41,1.12,15.7,20.9)
		_box(k*17.74,-3.09,1.41,1.12,14.5,19.75)
	# Bowed upper arcade: three open archways with a roof and deep glass back.
	var chords := [Vector2(-4.4,11.04),Vector2(-1.625,12.6),Vector2(1.625,12.6),Vector2(4.4,11.04)]
	for i in chords.size()-1:
		var a: Vector2 = chords[i]
		var b: Vector2 = chords[i+1]
		var mid:=a.lerp(b,.5)
		var yaw:=(b-a).angle()
		var width:=a.distance_to(b)
		_spandrel(mid.x,mid.y,13.21,1.22,.38,15.72,yaw)
		_along(a,b,.37,15.62,16.73)
		for side: float in [-1.,1.]:
			var p := mid+(b-a).normalized()*side*(width*.5+1.22)*.5
			_box(p.x,p.y,width*.5-1.22,.40,8.47,13.23,yaw)
	_box(0.,9.41,8.54,4.58,15.50,15.70)
	# Lakeward rear gable and turrets. Roofs use true sloped envelopes.
	_box(0.,-7.41,11.86,3.9,0.,14.89)
	_hip(0.,-7.33,14.72,21.16,12.86,4.91,.065,4.91)
	_round(0.,-.32,17.47,34.61,4.75,4.75)
	_round(0.,-.32,34.50,35.49,5.53,4.55)
	_round(0.,-.32,35.48,43.98,4.55,.16)
	_round(0.,-.32,43.86,46.57,.21,.017,8)

func _dome(x: float,z: float,r: float,h: float) -> void:
	_round(x,z,0.,h,r+.1,r+.1,10)
	_round(x,z,h,h+.12*r,r+.21,r+.21,10)
	_round(x,z,h+.12*r,h+.44*r,r+.21,r*.93,10)
	_round(x,z,h+.44*r,h+.75*r,r*.93,r*.69,10)
	_round(x,z,h+.75*r,h+.95*r,r*.69,r*.31,10)
	_round(x,z,h+.95*r,h+1.53*r,r*.31,r*.25,8)
	_round(x,z,h+1.53*r,h+1.92*r,r*.25,.04,8)

func contains(point: Vector3) -> bool:
	if not envelope.has_point(point):return false
	for h in pieces:
		if not h.bounds.has_point(point):continue
		var inside := true
		for face in h.planes:
			if face.distance_to(point)>EPS:
				inside=false
				break
		if inside:return true
	return false

func sweep(point: Vector3, delta: Vector3, radius: float) -> Vector4:
	var end := point+delta
	var extent := Vector3.ONE*radius
	var lo := point.min(end)-extent
	var hi := point.max(end)+extent
	var span := AABB(lo,hi-lo)
	if not span.intersects(envelope):return MISS
	var best := MISS
	for h in pieces:
		if not span.intersects(h.bounds):continue
		var hit:=_sweep_hull(h,point,delta,radius)
		if hit.w<best.w:best=hit
	return best

func _sweep_hull(h: Hull,point: Vector3,delta: Vector3,radius: float) -> Vector4:
	var enter := -INF
	var exit := 1.
	var normal := Vector3.ZERO
	var push_depth := -INF
	var push := Vector3.ZERO
	for face in h.planes:
		var distance := face.distance_to(point)-radius
		var velocity := face.normal.dot(delta)
		if distance > push_depth:
			push_depth=distance
			push=face.normal
		if absf(velocity)<EPS:
			if distance>0.:return MISS
			continue
		var t := -distance/velocity
		if velocity<0. and t>enter:
			enter=t
			normal=face.normal
		elif velocity>0. and t<exit:exit=t
		if enter>exit:return MISS
	if enter>1. or exit<0.:return MISS
	# Preserve migrated saves: a ray from inside is never pinned in place;
	# a point brushing a side still rejects a move further into that side.
	if enter<0.:
		if push_depth>=-maxf(.065,radius) and push.dot(delta)<-EPS:
			return Vector4(push.x,push.y,push.z,0.)
		return MISS
	return Vector4(normal.x,normal.y,normal.z,enter)
