extends Node3D
## Dense swap-remove storage. Every animated effect is written into a fixed batch.
const WIND := preload("res://shaders/boss/aya_wind.gdshader")
const Field := preload("res://scripts/boss/ice_field.gd")
const LIMIT := 512
const MAPLE := 0
const SLASH := 1
const NEEDLE := 2
const JADE := 3
const CROW := 4
const SUN := 5
const LEAF := 6
const ECHO := 7
const BAND := 8
const MARK := 9
const RAIL := 10
const FRAME := 11
const VORTEX := 12
const BARRIER := 13
const SHAPE := [0.44,1.25,0.46,0.33,1.10,0.33,0.18,0.35,0.32]
var enemy: Node:
	get: return self
var count := 0
var positions := PackedVector3Array()
var speeds := PackedVector3Array()
var kinds := PackedInt32Array()
var life := PackedFloat32Array()
var roll := PackedFloat32Array()
var grazed := PackedByteArray()
var axes: Array[Basis] = []
var nearby_fire := false
var pending_cancel := -1.
var cancel_at := Vector3.ZERO
var batch: MultiMesh
var columns: MultiMesh
var quads := 0
var cylinders := 0
var budget := LIMIT
var origin: Vector3
var caster: Node
var low := false

func prepare(center: Vector3, fight: Node, mobile: bool, difficulty := 0) -> void:
	caster = fight
	origin = center
	global_position = origin
	low = mobile
	# Top rematches use the existing desktop pool on mobile; lowering the
	# cap here would silently drop late volleys during the faster special phases.
	budget = 320 if low and difficulty<3 else LIMIT
	if batch: return
	for a in [positions,speeds,kinds,life,roll,grazed,axes]:
		a.resize(LIMIT)
	var plane := QuadMesh.new()
	plane.size = Vector2(2.,2.)
	batch = _batch(plane, LIMIT+256)
	var column := CylinderMesh.new()
	column.cap_top = false
	column.cap_bottom = false
	column.height = 2.
	column.top_radius = 1.
	column.bottom_radius = 1.
	column.radial_segments = 40
	column.rings = 1
	columns = _batch(column, 9)

func _batch(shape: Mesh, capacity: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = shape
	mm.instance_count = capacity
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.layers = Field.PROJECTILE_LAYER
	node.custom_aabb = AABB(Vector3.ONE*(-140.),Vector3.ONE*280.)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = WIND
	node.material_override = mat
	add_child(node)
	return mm

func clear_enemy() -> void:
	count = 0
	nearby_fire = false
	pending_cancel = -1.
	quads = 0
	cylinders = 0
	if batch:
		batch.visible_instance_count = 0
		columns.visible_instance_count = 0

func request_cancel(at: Vector3, radius: float) -> void:
	cancel_at = at
	pending_cancel = radius

static func frame(dir: Vector3) -> Basis:
	var forward := dir.normalized() if dir.length_squared() > .0001 else Vector3.FORWARD
	return Basis.looking_at(forward,Vector3.RIGHT if absf(forward.y)>.97 else Vector3.UP)

func fire(pos: Vector3, v: Vector3, kind: int, tilt := 0., ttl := 6.) -> void:
	if count >= budget: return
	var i := count
	count += 1
	positions[i] = pos
	speeds[i] = v
	life[i] = ttl
	roll[i] = tilt
	kinds[i] = kind
	grazed[i] = 0
	axes[i] = frame(v).rotated(v.normalized(),tilt) if kind==SLASH else Basis.IDENTITY

func _remove(i: int) -> void:
	count -= 1
	if i == count: return
	positions[i] = positions[count]
	speeds[i] = speeds[count]
	life[i] = life[count]
	roll[i] = roll[count]
	grazed[i] = grazed[count]
	axes[i] = axes[count]
	kinds[i] = kinds[count]

static func sweep(a: Vector3, b: Vector3) -> float:
	var delta := b-a
	return (a+delta*clampf(-a.dot(delta)/maxf(.0000001,delta.length_squared()),0.,1.)).length()

# Closest distance of the relative sweep to the four sections of the painted blade.
static func _section(a: Vector3,b: Vector3,p: Vector3,q: Vector3) -> float:
	var edge := q-p
	var direction := edge.normalized()
	var from := a-p
	var delta := b-a
	var across := delta.slide(direction)
	var t := clampf(-from.slide(direction).dot(across)/maxf(.0000001,across.length_squared()),0.,1.)
	var projected := (from+t*delta).dot(direction)
	if projected>=0. and projected<=edge.length():
		return (from+t*delta).slide(direction).length()
	return minf(sweep(a-p,b-p),sweep(a-q,b-q))

static func blade_distance(a: Vector3,b: Vector3) -> float:
	var nearest := INF
	var p := Vector3(-1.12,-.09,0.)
	for q: Vector3 in [Vector3(-.625,.135,0.),Vector3(0.,.21,0.),Vector3(.625,.135,0.),Vector3(1.12,-.09,0.)]:
		nearest = minf(nearest,_section(a,b,p,q))
		p = q
	return nearest

func simulate(dt: float, before: Vector3, now: Vector3) -> void:
	for i in range(count-1,-1,-1):
		var at := positions[i]
		var tip := at + speeds[i]*dt
		life[i] -= dt
		if life[i]<=0. or tip.distance_squared_to(origin)>115.*115.:
			_remove(i)
			continue
		var kind := kinds[i]
		if kind==CROW and int((life[i]+dt)*6.) != int(life[i]*6.):
			fire(tip,speeds[i].normalized().cross(Vector3.UP)*sin(roll[i]+life[i]*22.)*6.+Vector3.DOWN*2.,NEEDLE,life[i],2.2)
		positions[i] = tip
		var a := before-at
		var b := now-tip
		if a.length_squared()>pow(5.3+(b-a).length(),2.): continue
		var d := sweep(a,b)
		var radius := .24
		match kind:
			SLASH:
				d = blade_distance(a*axes[i],b*axes[i])
				radius = .11
			NEEDLE: radius = .125
			CROW: radius = .285
			MAPLE: radius = .19
		nearby_fire = nearby_fire or d <= Field.NEAR_RADIUS+radius
		if d<=Field.HIT_RADIUS+radius:
			_remove(i)
			caster.strike()
			if not caster.active: return
		elif d<=Field.GRAZE_RADIUS+radius and not grazed[i]:
			grazed[i] = 1
			caster.graze()
	if pending_cancel>0.:
		var spots := PackedVector3Array()
		for i in range(count-1,-1,-1):
			if positions[i].distance_squared_to(cancel_at)<pending_cancel*pending_cancel:
				spots.append(positions[i])
				_remove(i)
		pending_cancel = -1.
		if not spots.is_empty(): caster.combat.pool.cancel_points(spots)

func quad(at: Vector3, basis: Basis, motif: int, alpha := 1., spin := 0., warm := 0.) -> void:
	if quads>=batch.instance_count: return
	batch.set_instance_transform(quads,Transform3D(basis,at-origin))
	batch.set_instance_custom_data(quads,Color(motif,spin,alpha,warm))
	quads+=1

func strip(a: Vector3,b: Vector3,width: float,kind: int,alpha: float) -> void:
	var y := b-a
	if y.length_squared()<.0001:return
	var x: Vector3 = y.cross(caster.stage.cam.global_position-a)
	if x.length_squared()<.000001: x=frame(y).x
	x=x.normalized()
	quad((a+b)*.5,Basis(x*width,y*.5,x.cross(y).normalized()),kind,alpha)

func column(center: Vector3, radius: float, height: float, kind: int, alpha: float) -> void:
	columns.set_instance_transform(cylinders,Transform3D(Basis.from_scale(Vector3(radius,height*.5,radius)),center-origin))
	columns.set_instance_custom_data(cylinders,Color(kind,cylinders*1.7,alpha,0.))
	cylinders+=1

func draw_shots() -> void:
	for i in count:
		var kind := kinds[i]
		var r: float = SHAPE[kind]
		var size := Vector3(r,.50 if kind==SLASH else r,r)
		var angle := roll[i] + (life[i]*3. if kind==MAPLE else 0.)
		quad(positions[i],axes[i].scaled_local(size),kind,1.,angle)
	batch.visible_instance_count = quads
	columns.visible_instance_count = cylinders
	quads=0
	cylinders=0
