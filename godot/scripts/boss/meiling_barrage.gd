extends Node3D
## Dense, swap-removed shot records. A single indexed 3D gem batch draws
## all live bullets; two auxiliary batches handle telegraphs and the barrier.
const Rules = preload("res://scripts/boss/ice_field.gd")
const SHOTS = preload("res://shaders/boss/meiling_qi.gdshader")
const WARD = preload("res://shaders/boss/meiling_ward.gdshader")
const LIMIT := 512
const COLORS := [
	Color(1.0,.045,.095), Color(1.0,.35,.018), Color(1.0,.86,.055),
	Color(.11,1.,.29), Color(.02,.92,1.), Color(.14,.31,1.), Color(.78,.09,1.)]
enum Kind { ORB, PETAL, NEEDLE, PULSE, GUIDED, SPIRAL }
const RADII := [.16,.17,.115,.285,.19,.16]
const NEEDLE_HALF := .28
const UP_RING := Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP)
var enemy: Node:
	get: return self
var caster: Node
var origin: Vector3
var budget := LIMIT
var count := 0
var dropped := 0
var emitted := 0
var positions := PackedVector3Array()
var velocities := PackedVector3Array()
var kinds := PackedByteArray()
var colors := PackedByteArray()
var turns := PackedFloat32Array()
var lifts := PackedFloat32Array()
var ages := PackedFloat32Array()
var lifetimes := PackedFloat32Array()
var grazed := PackedByteArray()
var nearby_fire := false
var pending_cancel := -1.
var cancel_at := Vector3.ZERO
var shots: MultiMesh
var marks: MultiMesh
var walls: MultiMesh
var _quads := 0
var _cylinders := 0

func prepare(center: Vector3, fight: Node, low: bool, difficulty: int) -> void:
	caster = fight
	origin = center
	global_position = center
	budget = 320 if low and difficulty < 3 else LIMIT
	dropped = 0
	emitted = 0
	if shots: return
	for store in [positions,velocities,kinds,colors,turns,lifts,ages,lifetimes,grazed]:
		store.resize(LIMIT)
	shots = _batch(shot_mesh(),LIMIT,SHOTS,true)
	var quad := QuadMesh.new()
	quad.size = Vector2(2.,2.)
	marks = _batch(quad,48,WARD,false)
	var tube := CylinderMesh.new()
	tube.cap_top = false
	tube.cap_bottom = false
	tube.top_radius = 1.
	tube.bottom_radius = 1.
	tube.height = 2.
	tube.radial_segments = 48
	tube.rings = 1
	walls = _batch(tube,3,WARD,false)

## A single six-sided, five-rung, closed axial gem mesh. Kind-specific
## vertex morphs preserve the topology without extra render passes.
static func shot_mesh() -> ArrayMesh:
	const SIDES := 6
	const LATITUDES := [-.84,-.45,0.,.45,.84]
	var verts := PackedVector3Array([Vector3.FORWARD])
	var facets := PackedInt32Array()
	for j in LATITUDES.size():
		var z: float = LATITUDES[j]
		var r := sqrt(1.-z*z)
		for i in SIDES:
			var azimuth := TAU*(i+(.16 if j%2 else 0.))/SIDES
			verts.append(Vector3(r*cos(azimuth),r*sin(azimuth),z))
	verts.append(Vector3.BACK)
	var end := verts.size()-1
	for i in SIDES:
		var following := (i+1)%SIDES
		facets.append_array([0,1+i,1+following])
		for j in LATITUDES.size()-1:
			var a := 1+j*SIDES+i
			var b := 1+j*SIDES+following
			var c := a+SIDES
			var d := b+SIDES
			facets.append_array([a,c,b,b,c,d] if (i+j)%2==0 else [a,d,b,a,c,d])
		facets.append_array([end,end-SIDES+following,end-SIDES+i])
	# Godot front faces wind clockwise, as viewed from outside.
	var shell := verts.duplicate() # Unit directions are the smooth reference normals.
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = shell
	arrays[Mesh.ARRAY_INDEX] = facets
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func _batch(shape: Mesh, size: int, shader: Shader, use_colors: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = use_colors
	mm.use_custom_data = true
	mm.mesh = shape
	mm.instance_count = size
	mm.visible_instance_count = 0
	var renderer := MultiMeshInstance3D.new()
	renderer.multimesh = mm
	renderer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	renderer.layers = Rules.PROJECTILE_LAYER
	renderer.custom_aabb = AABB(Vector3(-88.,-88.,-88.),Vector3.ONE*176.)
	var mat := ShaderMaterial.new()
	mat.shader = shader
	renderer.material_override = mat
	add_child(renderer)
	return mm

func clear_enemy() -> void:
	count = 0
	nearby_fire = false
	pending_cancel = -1.
	_quads = 0
	_cylinders = 0
	if shots:
		shots.visible_instance_count = 0
		marks.visible_instance_count = 0
		walls.visible_instance_count = 0

func request_cancel(at: Vector3, radius: float) -> void:
	cancel_at = at
	pending_cancel = maxf(pending_cancel,radius)

func _cancel() -> void:
	var spots := PackedVector3Array()
	for i in range(count-1,-1,-1):
		if positions[i].distance_squared_to(cancel_at) <= pending_cancel*pending_cancel:
			if spots.size() < 260: spots.append(positions[i])
			_remove(i)
	pending_cancel = -1.
	if not spots.is_empty(): caster.combat.pool.cancel_points(spots)

func fire(at: Vector3, velocity: Vector3, color: int, kind := Kind.ORB, ttl := 3.25, turn := 0., lift := 0.) -> void:
	if count >= budget:
		dropped += 1
		return
	var i := count
	count += 1
	emitted += 1
	positions[i] = at
	velocities[i] = velocity
	kinds[i] = kind
	colors[i] = posmod(color,7)
	turns[i] = turn
	lifts[i] = lift
	ages[i] = 0.
	lifetimes[i] = ttl
	grazed[i] = 0

func _remove(i: int) -> void:
	count -= 1
	if i == count: return
	positions[i] = positions[count]
	velocities[i] = velocities[count]
	kinds[i] = kinds[count]
	colors[i] = colors[count]
	turns[i] = turns[count]
	lifts[i] = lifts[count]
	ages[i] = ages[count]
	lifetimes[i] = lifetimes[count]
	grazed[i] = grazed[count]

## Relative motion: both the waist and projectile sweep within the same dt.
static func sweep_sq(a: Vector3, b: Vector3) -> float:
	var d := b-a
	return (a+d*clampf(-a.dot(d)/maxf(.00000001,d.length_squared()),0.,1.)).length_squared()

static func _needle_sq(a: Vector3, b: Vector3, axis: Vector3) -> float:
	var cross_a := a.slide(axis)
	var delta := (b-a).slide(axis)
	var t := clampf(-cross_a.dot(delta)/maxf(.00000001,delta.length_squared()),0.,1.)
	if absf(a.lerp(b,t).dot(axis)) <= NEEDLE_HALF:
		return (cross_a+t*delta).length_squared()
	var tip := axis*NEEDLE_HALF
	return minf(sweep_sq(a+tip,b+tip),sweep_sq(a-tip,b-tip))

func simulate(dt: float, before: Vector3, now: Vector3) -> void:
	if pending_cancel > 0.: _cancel()
	for i in range(count-1,-1,-1):
		var start := positions[i]
		var v := velocities[i]
		var kind := kinds[i]
		ages[i] += dt
		if kind == Kind.GUIDED and ages[i] < .62:
			v = v.lerp(start.direction_to(now)*v.length(),dt*2.25)
		if kind == Kind.SPIRAL:
			v *= 1.+dt*1.35*cos(ages[i]*6.+float(colors[i]))
		if turns[i] != 0.: v = v.rotated(Vector3.UP,turns[i]*dt)
		v.y += lifts[i]*dt
		velocities[i] = v
		var finish := start+v*dt
		var local := finish-origin
		# Only discard beyond the playable volume, not at the player boundary.
		if ages[i]>=lifetimes[i] or local.x*local.x+local.z*local.z>40.*40. or absf(local.y)>61.:
			_remove(i)
			continue
		positions[i] = finish
		var a := before-start
		var b := now-finish
		if a.length_squared() > 36. and (b-a).length_squared() < 1.: continue
		var r: float = RADII[kind]
		var dist := _needle_sq(a,b,v.normalized()) if kind == Kind.NEEDLE else sweep_sq(a,b)
		if dist > (Rules.NEAR_RADIUS+r)*(Rules.NEAR_RADIUS+r): continue
		nearby_fire = true
		if dist <= (Rules.HIT_RADIUS+r)*(Rules.HIT_RADIUS+r):
			_remove(i)
			caster.strike()
			if not caster.active: return
		elif dist <= (Rules.GRAZE_RADIUS+r)*(Rules.GRAZE_RADIUS+r) and grazed[i]==0:
			grazed[i] = 1
			caster.graze()
	if pending_cancel > 0.: _cancel()

func _quad(at: Vector3, basis: Basis, form: int, alpha: float, offset := 0.) -> void:
	if _quads >= marks.instance_count: return
	marks.set_instance_transform(_quads,Transform3D(basis,at-origin))
	marks.set_instance_custom_data(_quads,Color(form,caster.clock,alpha,offset))
	_quads += 1

func ring(at: Vector3, radius: float, alpha: float, bagua := false) -> void:
	_quad(at,UP_RING.scaled_local(Vector3(radius,radius,1.)),2 if bagua else 1,alpha)

func rail(path: PackedVector3Array, width: float, alpha: float, camera: Vector3, first := 0, last := -1) -> void:
	for i in range(first+1,path.size() if last<0 else last+1):
		var a := path[i-1]
		var b := path[i]
		var y := b-a
		if y.length_squared() < .00001: continue
		var x := y.cross(camera-a)
		if x.length_squared() < .00001: x = y.cross(Vector3.UP if absf(y.normalized().y)<.95 else Vector3.RIGHT)
		x = x.normalized()
		_quad((a+b)*.5,Basis(x*width,y*.514,x.cross(y).normalized()),0,alpha,float(i))

func column(at: Vector3, radius: float, height: float, alpha: float, tornado := false) -> void:
	if _cylinders >= walls.instance_count: return
	var scale3 := Vector3(radius,height*.5,radius)
	walls.set_instance_transform(_cylinders,Transform3D(Basis.from_scale(scale3),at-origin))
	walls.set_instance_custom_data(_cylinders,Color(4 if tornado else 3,caster.clock,alpha,0.))
	_cylinders += 1

static func shot_basis(kind: int, velocity: Vector3) -> Basis:
	if kind==Kind.ORB or kind==Kind.SPIRAL or velocity.length_squared()<=.00001:
		return Basis.IDENTITY
	var axis := velocity.normalized()
	return Basis.looking_at(-axis,Vector3.RIGHT if absf(axis.y)>.96 else Vector3.UP)

static func shot_style(kind: int, age: float, hue: int) -> Color:
	return Color(RADII[kind],kind,NEEDLE_HALF,age*3.2+float(hue))

func draw_shots() -> void:
	for i in count:
		var kind := kinds[i]
		shots.set_instance_transform(i,Transform3D(shot_basis(kind,velocities[i]),positions[i]-origin))
		shots.set_instance_color(i,COLORS[colors[i]])
		shots.set_instance_custom_data(i,shot_style(kind,ages[i],colors[i]))
	shots.visible_instance_count = count
	marks.visible_instance_count = _quads
	walls.visible_instance_count = _cylinders
	_quads = 0
	_cylinders = 0
