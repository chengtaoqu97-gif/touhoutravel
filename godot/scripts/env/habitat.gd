extends Node3D
## Stream the understory and the littoral band independently of tree LOD.
## Fixed world cells and a private seed keep pickups and saves unchanged.
const Geography = preload("res://scripts/env/landscape.gd")
const Library = preload("res://scripts/env/habitat_meshes.gd")
const K = Library.Kind
const UP := Vector3.UP
const CELL := 8.
const INVALID := Vector2i(99999,99999)
const SHADOW := K.COUNT
const LIMITS := [106,72,68,78,39,115,85,93,46,44,62,410]
var geo: Geography
var batches: Array[MultiMesh] = []
var _paint := ShaderMaterial.new()
var _pads: ShaderMaterial
var _rng := RandomNumberGenerator.new()
var _cached := {}
var _protected := {}
var _last := INVALID
var _radius := 0
var _lite := false

func setup(world: Node) -> void:
	name = "WoodlandAndShore"
	geo = world.geo
	_lite = world.low or world.mobile
	for c in world.shrines.circles: _reserve(c.pos,4.7)
	for e in world.chests.entries: _reserve(e.pos,2.2)
	for item in world.items: _reserve(item.anchor,1.1)
	for pos in world.CAMP_OFFSETS: _reserve(geo.point(geo.FOREST+world.COTTAGE_OFFSET+pos),4.0)
	_reserve(geo.point(geo.FOREST+world.COTTAGE_OFFSET),8.)
	_reserve(geo.point(world.combat.rumia.Routine.shore_site(geo)),3.4)
	_reserve(geo.point(world.combat.rumia.Routine.forest_site(geo)),7.5)
	_paint.shader = preload("res://shaders/habitat.gdshader")
	_paint.set_shader_parameter("bark",preload("res://forest_bark.webp"))
	_paint.set_shader_parameter("stone",preload("res://stream_stone.webp"))
	_pads = _paint.duplicate()
	_pads.set_shader_parameter("floating",true)
	var library := Library.new()
	for kind in K.COUNT:
		var model := library.build(kind,_pads if kind==K.LILY else _paint)
		_batch(model,kind)
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.,2.)
	var shade := ShaderMaterial.new()
	shade.shader = preload("res://shaders/contact_shade.gdshader")
	shade.render_priority = -3
	plane.material = shade
	_batch(plane,SHADOW)

func _batch(model: Mesh,kind: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = model
	mm.instance_count = LIMITS[kind]
	for i in mm.instance_count: mm.set_instance_color(i,Color.WHITE)
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.name = "Contact" if kind==SHADOW else str(K.keys()[kind])
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	batches.append(mm)

func _cell(p: Vector2) -> Vector2i:
	return Vector2i((p/CELL).floor())

func _reserve(pos: Vector3,r: float) -> void:
	var p := Vector2(pos.x,pos.z)
	var lo := _cell(p-Vector2.ONE*r)
	var hi := _cell(p+Vector2.ONE*r)
	for z in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var key := Vector2i(x,z)
			if not _protected.has(key): _protected[key] = []
			_protected[key].append(Vector3(p.x,p.y,r*r))

func _clear(p: Vector2,key: Vector2i) -> bool:
	if _protected.has(key):
		for disc: Vector3 in _protected[key]:
			if p.distance_squared_to(Vector2(disc.x,disc.y)) < disc.z: return false
	return true

func _grove(t: float,patch: float) -> int:
	if t<.31: return K.FERN
	if t<.52: return K.BERRIES if patch>.25 else K.LUPINE
	if t<.68: return K.LUPINE if patch<.73 else K.FERN
	if t<.84: return K.BOULDER
	if t<.94: return K.STUMP
	return K.LOG

func _beach(h: float,t: float,patch: float) -> int:
	if h<-.27: return K.LILY if h> -1.8 and patch>.28 and t<.54 else -1
	if h<.18: return K.RUSH if t<.52 else (K.IRIS if t<.78 else K.SHINGLE)
	if h<1.25:
		if t<.28: return K.SHINGLE
		if t<.34: return K.DRIFT
		if t<.74: return K.IRIS if patch>.48 else K.RUSH
		return K.BOULDER if t<.86 else K.LUPINE
	if h<4.7 and t<.32:
		return K.LUPINE if t<.12 else (K.BERRIES if t<.23 else K.BOULDER)
	return -1

func _tile(key: Vector2i) -> Array:
	var out := []
	var corner := Vector2(key)*CELL
	var middle := corner+Vector2.ONE*CELL*.5
	var forest := geo.forest_weight(middle)>.28
	if not forest and (middle.x< -1040. or middle.x>1060. or middle.y< -2190. or middle.y>1230. or absf(geo.atlas_height(middle))>8.): return out
	_rng.seed = hash(key)^390137
	var side := 3 if forest else 4
	for i in side*side:
		var jitter := Vector2(_rng.randf_range(.11,.89),_rng.randf_range(.11,.89))
		var p := corner+(Vector2(i%side,floorf(float(i)/side))+jitter)*(CELL/side)
		var h := geo.height(p)
		if not forest and (h>4.7 or h< -1.8): continue
		var patch := .5+.28*sin(p.x*.36+p.y*.22)+.22*cos(p.y*.71-p.x*.19)
		var t := _rng.randf()
		if forest and (h<.16 or _rng.randf()>.27+.65*patch): continue
		var kind := _grove(t,patch) if forest else _beach(h,t,patch)
		if kind<0 or not _clear(p,key): continue
		var heavy := kind in [K.LOG,K.DRIFT,K.STUMP,K.BOULDER]
		if geo.road_clearance(p)<(4.7 if heavy else 3.15): continue
		if not forest and (geo.Scarlet.excludes_tree(p, 1.0) or geo.Village.excludes_tree(p, 1.0)): continue
		var scale := _rng.randf_range(.65,1.32)
		if kind==K.BERRIES or kind==K.FERN: scale *= 1.25
		if kind==K.BOULDER: scale *= lerpf(.71,1.63,patch)
		if kind==K.RUSH: scale *= lerpf(.61,1.08,patch)
		var pos := Vector3(p.x,h,p.y)
		var angle := _rng.randf_range(-PI,PI)
		var up := UP
		if kind==K.LILY:
			pos.y = .038
		else:
			var dx := geo.height(p+Vector2(.7,0.))-h
			var dz := geo.height(p+Vector2(0.,.7))-h
			up = Vector3(-dx,.7,-dz).normalized()
			if up.y<.84: continue
			if not heavy and kind!=K.SHINGLE: up = up.lerp(UP,.72).normalized()
		var x := Vector3.RIGHT.rotated(UP,angle).slide(up).normalized()
		var frame := Basis(x,up,x.cross(up))
		var tint := Color(_rng.randf(),clampf(-h*.5,0.,1.),0.,0.)
		var model := frame.scaled_local(Vector3(scale,scale*_rng.randf_range(.85,1.24),scale))
		out.append([kind,Transform3D(model,pos),tint])
		if h>.07 and kind!=K.LILY:
			var extent := Vector3(.53,1.,.53)
			if kind in [K.LOG,K.DRIFT]: extent = Vector3(1.78,1.,.62)
			elif kind in [K.BOULDER,K.STUMP]: extent = Vector3(1.49,1.,1.21)
			elif kind in [K.BERRIES,K.FERN,K.SHINGLE]: extent = Vector3(.92,1.,.91)
			var shadow := frame.scaled_local(extent*scale)
			out.append([SHADOW,Transform3D(shadow,pos+up*.042),Color.WHITE])
	return out

func stream(camera: Vector3,tier: int,seconds: float,wind: float) -> void:
	var p := Vector2(camera.x,camera.z)
	var centre := _cell(p)
	var radius := (3 if tier==2 else 4) if _lite else (4 if tier==2 else 6)
	if camera.y-geo.atlas_height(p)>radius*CELL or camera.y< -3.:
		hide()
		return
	show()
	if batches[K.LILY].visible_instance_count>0 or centre!=_last:
		_pads.set_shader_parameter("sea_state",Vector4(seconds,wind,0.,0.))
	if centre==_last and radius==_radius: return
	_last = centre
	_radius = radius
	var fade := Vector2(radius*CELL*.72,radius*CELL-1.)
	_paint.set_shader_parameter("detail_range",fade)
	_pads.set_shader_parameter("detail_range",fade)
	var counts := PackedInt32Array()
	counts.resize(batches.size())
	var keep := {}
	var local_centre := (Vector2(centre)+Vector2(.5,.5))*CELL
	var far_sq := pow(fade.y+CELL*.71,2)
	# Near tiles have first access to each fixed pool, including on teleport.
	for ring in radius+1:
		for z in range(-ring,ring+1):
			for x in range(-ring,ring+1):
				if maxi(absi(x),absi(z))!=ring or x*x+z*z>(radius+1)*(radius+1): continue
				var key := centre+Vector2i(x,z)
				var rows: Array = _cached[key] if _cached.has(key) else _tile(key)
				keep[key] = rows
				for entry in rows:
					var k: int = entry[0]
					if counts[k]>=LIMITS[k]: continue
					var root: Vector3 = entry[1].origin
					if Vector2(root.x,root.z).distance_squared_to(local_centre)>far_sq: continue
					var data: Color = entry[2] if k!=SHADOW else Color(fade.x/1024.,fade.y/1024.,0.,0.)
					batches[k].set_instance_transform(counts[k],entry[1])
					batches[k].set_instance_custom_data(counts[k],data)
					counts[k] += 1
	for k in batches.size():
		batches[k].visible_instance_count = counts[k]
	_cached = keep
