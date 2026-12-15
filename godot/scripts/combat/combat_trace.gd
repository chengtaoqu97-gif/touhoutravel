extends RefCounted
## Shared visual collision index. World props are rendered as instanced meshes without physics bodies.
const CELL := 16.0
var world: Node
var cells: Dictionary = {}
var centers := PackedVector3Array()
var inverse_radii := PackedVector3Array()
const Volumes = preload("res://scripts/env/tree_volumes.gd")
# Only solid wood joins this index. Cache the bent trunk by mesh variant.
var trunks: Dictionary = {}
var visits := PackedInt32Array()
var serial := 0
var built_land: Node3D

func configure(scene: Node) -> void:
	world = scene
	if is_instance_valid(built_land) and built_land == world.land:
		return
	built_land = world.land
	cells.clear()
	centers.clear()
	trunks.clear()
	inverse_radii.clear()
	var placements: Dictionary = world.nature._placements
	for key: String in placements:
		var tree := key.begins_with("tree_")
		if not tree and not key.begins_with("rock_"):
			continue
		var mesh: Mesh = world.nature._library[key]
		var bounds := mesh.get_aabb()
		var wood := Volumes.new()
		if tree:
			var spine: Array = world.nature.trunks[key][0]
			var r: float = world.nature.trunks[key][1]
			var taper := [1.20,.94,.79,.68,.46,.27]
			for i in taper.size():
				wood.add_branch(spine[i],spine[i+1],r*taper[i])
		for transform: Transform3D in placements[key]:
			var bbox := transform * bounds
			if tree:
				var h := transform.basis.y.length()
				trunks[centers.size()] = [wood,transform.affine_inverse(),h]
				_add_shape(transform.origin+Vector3.UP*.4*h,Vector3(.24,.52,.24)*h)
			else:
				_add_shape(bbox.get_center(), bbox.size * 0.49)
	visits.resize(centers.size())
	visits.fill(0)

func _add_shape(center: Vector3, radii: Vector3) -> void:
	radii = radii.max(Vector3.ONE * 0.025)
	var id := centers.size()
	centers.append(center)
	inverse_radii.append(Vector3.ONE / radii)
	var lo := _cell(center - radii)
	var hi := _cell(center + radii)
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			var key := Vector2i(x, z)
			if not cells.has(key):
				cells[key] = []
			cells[key].append(id)

func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))

static func ellipsoid_fraction(a: Vector3, delta: Vector3, center: Vector3, inv: Vector3) -> float:
	var offset := (a - center) * inv
	var c := offset.length_squared() - 1.0
	if c <= 0.0:
		return 0.0
	var travel := delta * inv
	var b := offset.dot(travel)
	var aa := travel.length_squared()
	var discriminant := b*b - aa*c
	if aa < 0.00000001 or b >= 0.0 or discriminant < 0.0:
		return INF
	return (-b - sqrt(discriminant)) / aa

func _stem_hit(id: int, a: Vector3, delta: Vector3, radius: float) -> Vector4:
	var entry: Array = trunks[id]
	var wood: Volumes = entry[0]
	var inv: Transform3D = entry[1]
	var hit := wood.sweep(inv*a, inv.basis*delta, Vector3.ONE*radius/float(entry[2]))
	if hit.w>1.: return Volumes.MISS
	var n := (inv.basis.transposed()*Vector3(hit.x,hit.y,hit.z)).normalized()
	return Vector4(n.x,n.y,n.z,hit.w)

func rider_contact(a: Vector3, b: Vector3, radius: float) -> Vector4:
	var best := Vector4(0.,0.,0.,2.)
	var delta := b-a
	var lo := _cell(a.min(b)-Vector3.ONE*radius)
	var hi := _cell(a.max(b)+Vector3.ONE*radius)
	serial += 1
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			for id: int in cells.get(Vector2i(x,z),[]):
				if visits[id]==serial: continue
				visits[id]=serial
				var hit := Volumes.MISS
				if trunks.has(id):
					var offset := a-centers[id]
					var t := clampf(-offset.dot(delta)/maxf(.000001,delta.length_squared()),0.,1.)
					var span := 1./inverse_radii[id].y+radius
					if (offset+t*delta).length_squared()>span*span: continue
					hit=_stem_hit(id,a,delta,radius)
				else:
					hit=Volumes.ellipsoid(a,delta,centers[id],Vector3.ONE/inverse_radii[id]+Vector3.ONE*radius)
				if hit.w<best.w: best=hit
	return best

func _prop_fraction(a: Vector3, b: Vector3) -> float:
	serial += 1
	var cell := _cell(a)
	var last := _cell(b)
	var delta := b - a
	var step := Vector2i(signi(last.x-cell.x), signi(last.y-cell.y))
	var step_t := Vector2(CELL / maxf(0.00001,absf(delta.x)), CELL / maxf(0.00001,absf(delta.z)))
	var tx := (((cell.x + (1 if step.x > 0 else 0)) * CELL - a.x) / delta.x) if step.x != 0 else INF
	var tz := (((cell.y + (1 if step.y > 0 else 0)) * CELL - a.z) / delta.z) if step.y != 0 else INF
	var best := INF
	while true:
		if cells.has(cell):
			for id: int in cells[cell]:
				if visits[id] == serial:
					continue
				visits[id] = serial
				var entry := ellipsoid_fraction(a,delta,centers[id],inverse_radii[id])
				if entry<=1. and trunks.has(id):
					entry=_stem_hit(id,a,delta,0.).w
				best=minf(best,entry)
		if cell == last or best < minf(tx, tz):
			break
		if cell.y == last.y or (cell.x != last.x and tx <= tz):
			cell.x += step.x
			tx += step_t.x
		else:
			cell.y += step.y
			tz += step_t.y
	return best

func surface(p: Vector3) -> float:
	return world._camera_floor(p)

func solid_hit(a: Vector3, b: Vector3, sweep_estate := false) -> Dictionary:
	var delta := b-a
	var prop := _prop_fraction(a,b)
	# A 108 m rainbow ray near the gate can hit the estate, never the distant
	# shrine. Sweep its exact hulls once, not all hulls at each terrain sample.
	var estate: bool = (sweep_estate and delta.length_squared() <= 120.0 * 120.0
		and is_instance_valid(world.scarlet)
		and a.distance_squared_to(world.scarlet.global_position) < 240.0 * 240.0)
	if estate:
		prop = minf(prop, world.scarlet.contact(a,b,0.01).w)
	var limit := minf(1.0,prop)
	var length_m := delta.length() * limit
	# Small sweeps use their endpoints. Long beams bracket contacts then refine to centimetres.
	var steps := maxi(1, ceili(length_m / 3.0))
	var previous := 0.0
	for i in range(1, steps+1):
		var t := i * limit / steps
		var point := a + delta*t
		if point.y <= surface(point) or (not estate and world._solid_scenery(point)):
			for j in 8:
				var mid := (previous + t) * 0.5
				var probe := a + delta*mid
				if probe.y <= surface(probe) or (not estate and world._solid_scenery(probe)):
					t = mid
				else:
					previous = mid
			point = a + delta*t
			var water: bool = point.y < 0.12 and world.geo.height(Vector2(point.x,point.z)) < -0.015
			return {"position":point, "water":water, "target":null}
		previous = t
	if prop <= 1.0:
		return {"position":a + delta * prop, "water":false, "target":null}
	return {}
