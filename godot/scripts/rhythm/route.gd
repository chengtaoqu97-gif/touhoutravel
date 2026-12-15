extends RefCounted
## Music fixes the arrival time at each landmark. Steering at the split
## changes the middle of the flight without seeking or changing tempo.
const Geography = preload("res://scripts/env/landscape.gd")
const Chart = preload("res://scripts/rhythm/chart.gd")
const SPLIT := 12.
const SAMPLES := 8
const NAMES := ["神社参道", "魔法森林", "雾之湖"]
const FORKS := [["西麓", "东岭"], ["北林", "南林"], ["西湾", "东岛"]]
const RADIUS := 1.65

var geo: Geography
var track: int
var end: float
var left := PackedVector3Array()
var right := PackedVector3Array()

func _init(map: Geography, index: int) -> void:
	geo = map
	track = index
	end = Chart.SONGS[index].beats
	left = _bake(false)
	right = _bake(true)

# One knot every eight beats. Both splines share the first three knots.
func _knots(take_right: bool) -> Array[Vector2]:
	var s := Geography.SHRINE
	var f := Geography.FOREST
	var lake := geo.islands
	match track:
		0:
			# Cross the mountain foothills and descend along the approach.
			return [s+Vector2(-55,1100), s+Vector2(-110,1000), s+Vector2(-115,900),
				s+Vector2(5 if take_right else -190,805), s+Vector2(90 if take_right else -295,700),
				s+Vector2(145 if take_right else -330,585), s+Vector2(130 if take_right else -308,476),
				s+Vector2(83 if take_right else -220,385), s+Vector2(32 if take_right else -98,328),
				s+Vector2(0,263), s+Vector2(0,182), s+Vector2(0,84), s+Vector2(0,-12)]
		1:
			return [f+Vector2(-1040,165), f+Vector2(-896,84), f+Vector2(-768,64),
				f+Vector2(-653,220 if take_right else -62), f+Vector2(-508,275 if take_right else -163),
				f+Vector2(-365,222 if take_right else -158), f+Vector2(-242,116 if take_right else -65),
				f+Vector2(-126,45), f+Vector2(6,5)]
		_:
			return [geo.lake_spawn+Vector2(-35,-60), lake[0]+Vector2(65,72), lake[0]+Vector2(90,-67),
				lake[1]+Vector2(8 if take_right else -245,-45), lake[2]+Vector2(-92 if take_right else -517,51),
				Vector2(268 if take_right else -82,115), Vector2(130,-12), Vector2(65,-165), Vector2(86,-343)]

func _bake(take_right: bool) -> PackedVector3Array:
	var knots := _knots(take_right)
	var points := PackedVector3Array()
	for i in range(int(end)*SAMPLES+1):
		var ratio := float(i)/(8*SAMPLES)
		var k := mini(floori(ratio),knots.size()-2)
		var a := knots[k]
		var b := knots[k+1]
		var prev := knots[k-1] if k else a*2.-b
		var next := knots[k+2] if k+2<knots.size() else b*2.-a
		# Use the same tangent into and out of the junction.
		var tangent := knots[2]-knots[1]
		if k==1: next = a+2.*tangent
		if k==2: prev = b-2.*tangent
		var p := a.cubic_interpolate(b,prev,next,ratio-k)
		# Include the wings of the playable corridor and leave room for
		# forest crowns, roofs and the descent to the surface of the lake.
		var side := (b-a).normalized().orthogonal()*11.
		var ground := maxf(geo.height(p),maxf(geo.height(p+side),geo.height(p-side)))
		var margin := 29. if track==1 else 25.
		if track==2: margin = lerpf(5.4,18.,smoothstep(-7.,1.,ground))
		points.append(Vector3(p.x,maxf(0.,ground)+margin,p.y))
	# Approach steep hills before the front of the broom reaches them.
	for i in range(1,points.size()):
		_raise_from(points,i,i-1)
	for i in range(points.size()-2,-1,-1):
		_raise_from(points,i,i+1)
	var raw := points.duplicate()
	for i in points.size():
		var total := 0.
		for j in range(-SAMPLES,SAMPLES+1):
			total += raw[clampi(i+j,0,raw.size()-1)].y
		points[i].y = total/(2*SAMPLES+1)
	return points

func _raise_from(points: PackedVector3Array, i: int, j: int) -> void:
	var d := points[i]-points[j]
	points[i].y = maxf(points[i].y,points[j].y-.36*Vector2(d.x,d.z).length())

func center(t: float, take_right: bool) -> Vector3:
	var path := right if take_right else left
	var sample := clampf(t,0.,end)*SAMPLES
	var i := mini(floori(sample),path.size()-2)
	return path[i].lerp(path[i+1], sample-i)

func frame(t: float, take_right: bool) -> Transform3D:
	var forward := center(t+.45,take_right)-center(t-.45,take_right)
	return Transform3D(Basis.looking_at(forward),center(t,take_right))

func seat(t: float, offset: Vector2, take_right: bool) -> Vector3:
	return frame(t,take_right)*Vector3(offset.x,offset.y,0.)

func clearance(p: Vector3) -> float:
	return p.y-maxf(0.,geo.height(Vector2(p.x,p.z)))

func low_pass(p: Vector3) -> bool:
	return clearance(p) < [24.,27.,2.8][track]

# Lift the intervening volleys on climbs and keep downbeat rings centred.
# Mirror the formation on the right fork to vary the same phrase.
func formation(t: float, take_right: bool) -> Transform3D:
	var pose := frame(t,take_right)
	pose.origin += pose.basis.y*clampf(-pose.basis.z.y*2.,-.65,.65)*pow(sin(t*PI*.25),2.)
	if take_right and t>SPLIT: pose.basis.x *= -1.
	return pose

func keeper(t: float, take_right: bool) -> Vector3:
	var pose := frame(t,take_right)
	return pose*Vector3(4.5*sin(t*.31),4.75+.42*sin(t*1.57),-29.)

# A terrain source for a whole wave. The air above a lake is open, while
# the land routes launch from bells above the hillside or the tree line.
func source(at: float, take_right: bool, side: float) -> Vector3:
	var p := frame(at,take_right)*Vector3(side*12.,0.,-13.)
	p.y = maxf(0.,geo.height(Vector2(p.x,p.z))) + [17.,21.,.25][track]
	return p
