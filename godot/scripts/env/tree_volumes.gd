extends RefCounted
## Normalised collision geometry recorded while building each near tree mesh.
## Contact.xyz is the outward normal; contact.w is the fraction of this step.
const MISS := Vector4(0, 0, 0, 2)
var branches: Array[Vector3] = []
var branch_radii := PackedFloat32Array()
var crowns: Array[Vector3] = []
var crown_radii: Array[Vector3] = []

func add_branch(a: Vector3, b: Vector3, radius: float) -> void:
	branches.append(a)
	branches.append(b)
	branch_radii.append(radius)

func add_crown(center: Vector3, extent: Vector3) -> void:
	crowns.append(center)
	crown_radii.append(extent)

static func quadratic_entry(offset: Vector3, travel: Vector3, radius: float) -> float:
	var b := offset.dot(travel)
	if b >= 0.: return 2.
	var c := offset.length_squared() - radius*radius
	if c <= 0.: return 0.
	var a := travel.length_squared()
	var det := b*b - a*c
	if det < 0. or a < 1e-14: return 2.
	return c / (-b + sqrt(det))

static func ellipsoid(a: Vector3, delta: Vector3, center: Vector3, radii: Vector3) -> Vector4:
	var offset := (a-center)/radii
	var travel := delta/radii
	var t := quadratic_entry(offset,travel,1.)
	if t>1.: return MISS
	var n := ((offset+travel*t)/radii).normalized()
	return Vector4(n.x,n.y,n.z,t)

static func capsule(a: Vector3, delta: Vector3, start: Vector3, end: Vector3, radius: float) -> Vector4:
	var axis := start.direction_to(end)
	var offset := a-start
	var height := offset.dot(axis)
	var along := delta.dot(axis)
	var radial := offset-axis*height
	var across := delta-axis*along
	var t := quadratic_entry(radial,across,radius)
	var y := height + along*t
	var best := MISS
	if t<=1. and y>=0. and y<=start.distance_to(end):
		var n := (radial+across*t).normalized()
		best = Vector4(n.x,n.y,n.z,t)
	for endpoint: Vector3 in [start,end]:
		var cap := ellipsoid(a,delta,endpoint,Vector3.ONE*radius)
		if cap.w<best.w: best = cap
	return best

func sweep(a: Vector3, delta: Vector3, pad: Vector3) -> Vector4:
	var best := MISS
	for i in branch_radii.size():
		var hit := capsule(a,delta,branches[i*2],branches[i*2+1],branch_radii[i]+maxf(pad.x,maxf(pad.y,pad.z)))
		if hit.w < best.w: best = hit
	for i in crowns.size():
		var hit := ellipsoid(a,delta,crowns[i],crown_radii[i]+pad)
		if hit.w < best.w: best = hit
	return best
