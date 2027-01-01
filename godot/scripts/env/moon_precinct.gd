extends Node3D
## Load a distant silhouette first. Decorative meshes are released outside their cell.
const Site=preload("res://scripts/env/moon_sites.gd")
const Bounds=preload("res://scripts/env/moon_bounds.gd")
const Dressing=preload("res://scripts/env/moon_dressing.gd")
const ROOT:="res://architecture/moon/"
const MISS:=Vector4(0.,0.,0.,2.)
var temple:bool
var code:String
var view:Camera3D
var bounds:=Bounds.new()
var structures:ShaderMaterial
var leaves:ShaderMaterial
var low:bool
var far:MeshInstance3D
var cells:Dictionary
var bounds_by_id:Dictionary
var visible_meshes:Dictionary={}
var living:Dictionary={}
# Only the cells with detailed culms need a collision grid.
var stems:Dictionary={}
var stem_cells:Dictionary={}
var plant_meshes:Dictionary={}
var previous:=Vector3.INF
var clock:=0.
var settled:=false

func place(camera:Camera3D,at_temple:bool,lite:bool) -> void:
	view=camera
	temple=at_temple
	low=lite
	code="08_" if temple else "06_"
	var site:=Site.TEMPLE if temple else Site.ESTATE
	position=Vector3(site.x,Site.TERRACE if temple else Site.GARDEN,site.y)
	rotation.y=0. if temple else Site.ROTATION
	_materials()
	far=_make(code+"distant")
	far.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.visibility_range_end=1080.
	bounds_by_id=far.mesh.get_meta("details")
	bounds.setup(temple,far.mesh.get_meta("stairs"))
	_lanterns(far.mesh.get_meta("lamps",PackedVector3Array()))
	# Single batched high-craft architectural & garden dressing mesh per precinct.
	var dress:=MeshInstance3D.new()
	dress.name=code+"dressing"
	dress.mesh=Dressing.build(temple)
	dress.material_override=structures
	dress.visibility_range_end=165. if low else 260.
	dress.layers |= 4
	add_child(dress)
	if not temple:
		_make(code+"bank").cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pond:=MeshInstance3D.new()
		var water:=PlaneMesh.new()
		water.size=Vector2(23.,20.)
		pond.mesh=water
		pond.position=Vector3(-2.1,-.16,11.6)
		pond.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shader:=ShaderMaterial.new()
		shader.shader=preload("res://shaders/moon_pond.gdshader")
		shader.set_shader_parameter("brush",preload("res://atlas_brush.png"))
		shader.set_shader_parameter("court",preload("res://architecture/moon/mirror.png"))
		pond.material_override=shader
		add_child(pond)

func _materials() -> void:
	structures=ShaderMaterial.new()
	structures.shader=preload("res://shaders/moon_precinct.gdshader")
	structures.set_shader_parameter("temple",temple)
	structures.set_shader_parameter("brush",preload("res://atlas_brush.png"))
	structures.set_shader_parameter("glaze",preload("res://shrine_clay.webp"))
	structures.set_shader_parameter("timber",preload("res://shrine_timber.webp"))
	structures.set_shader_parameter("granite",preload("res://shrine_granite.webp"))
	structures.set_shader_parameter("bark_tex",preload("res://forest_bark.webp"))
	structures.set_shader_parameter("foliage_atlas",preload("res://architecture/moon/foliage_atlas.png"))
	leaves=structures.duplicate()
	leaves.set_shader_parameter("planted",true)

func _lanterns(points:PackedVector3Array) -> void:
	if points.is_empty():return
	var quad:=QuadMesh.new()
	quad.size=Vector2(2.85,2.85)
	var halo:=ShaderMaterial.new()
	halo.shader=preload("res://shaders/moon_halo.gdshader")
	quad.material=halo
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=quad
	batch.instance_count=points.size()
	for i in points.size():batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,points[i]))
	var inst:=MultiMeshInstance3D.new()
	inst.name="LanternMist"
	inst.multimesh=batch
	inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.visibility_range_end=156.
	add_child(inst)

func _make(id:String) -> MeshInstance3D:
	var piece:=MeshInstance3D.new()
	piece.mesh=load(ROOT+id+".res")
	piece.name=id
	piece.material_override=structures
	piece.layers |= 4
	add_child(piece)
	return piece

func _process(delta:float) -> void:
	clock-=delta
	if clock>0. or not is_instance_valid(view):return
	clock=.11 if settled else .022
	refresh(to_local(view.global_position))

func refresh(p:Vector3,instant:=false) -> void:
	if settled and p.distance_squared_to(previous)<5. and not instant:return
	var shift:=p.distance_squared_to(previous)
	var jump:=instant or shift>110.*110.
	previous=p
	var distance_m:=p.length()
	var near:=distance_m<(150. if low else 222.)
	var wanted:Dictionary={}
	if near:
		wanted[code+"beams"]=true
		if not temple: wanted[code+"maple"]=true
		for id:String in bounds_by_id:
			var box:AABB=bounds_by_id[id]
			var closest:=p.clamp(box.position,box.end)
			var radius:=30. if low else 54.
			if visible_meshes.has(id):radius+=8.
			if closest.distance_squared_to(p)<radius*radius:wanted[id]=true
	for id:String in visible_meshes.keys():
		if not wanted.has(id):
			visible_meshes[id].queue_free()
			visible_meshes.erase(id)
	var capacity:=100 if instant else (5 if jump else 2)
	settled=true
	for id:String in wanted:
		if visible_meshes.has(id):continue
		if capacity<=0:
			settled=false
			break
		visible_meshes[id]=_make(id)
		capacity-=1
	far.visible=not visible_meshes.has(code+"beams")
	_groves(p)

func _groves(p:Vector3) -> void:
	var center:=Vector2(p.x,p.z)
	var outside:=p.length()>590. if temple else center.distance_to(Vector2(35.,350.))>1660. or absf(p.y)>1350.
	if outside:
		if not cells.is_empty():
			for inst:MultiMeshInstance3D in living.values(): inst.queue_free()
			living.clear()
			stems.clear()
			stem_cells.clear()
			cells.clear()
			plant_meshes.clear()
		return
	if cells.is_empty():
		var groves:ArrayMesh=load(ROOT+code+"groves.res")
		cells=groves.get_meta("cells").duplicate()
	var keep:Dictionary={}
	if temple:
		for style:String in ["cedar","sprig","sakura","fern"]:
			var reach:=480. if style=="cedar" else (58. if style=="fern" else 235.)
			_zone(style,center,36 if style=="cedar" else 32,0.,reach,keep)
	else:
		var high:=38. if low else 55.
		var middle:=123. if low else 182.
		_zone("bamboo",center,36,0.,high,keep)
		_zone("reed",center,36,high,middle,keep)
		_zone("tuft",center,72,middle-45.,660. if low else 920.,keep)
		_zone("fern",center,24,0.,64.,keep)
	for id:String in living.keys():
		if not keep.has(id):
			if stem_cells.has(id):
				for bucket:Vector2i in stem_cells[id]:stems.erase(bucket)
				stem_cells.erase(id)
			living[id].queue_free()
			living.erase(id)

func _zone(style:String,center:Vector2,span:int,inner:float,outer:float,keep:Dictionary) -> void:
	var bottom:=Vector2i(((center-Vector2.ONE*outer)/span).floor())
	var top:=Vector2i(((center+Vector2.ONE*outer)/span).ceil())
	for ix in range(bottom.x,top.x):
		for iz in range(bottom.y,top.y):
			var distance2:=center.distance_squared_to(Vector2(ix+.5,iz+.5)*span)
			if distance2<inner*inner or distance2>=outer*outer:continue
			var id:=style+"_"+str(ix*1000+iz)
			if not cells.has(id):continue
			keep[id]=true
			if living.has(id): continue
			if not plant_meshes.has(style): plant_meshes[style]=load(ROOT+style+".res")
			var batch:=MultiMesh.new()
			batch.mesh=plant_meshes[style]
			batch.transform_format=MultiMesh.TRANSFORM_3D
			var buffer:PackedFloat32Array=cells[id]
			batch.instance_count=buffer.size()/12
			batch.buffer=buffer
			if style=="bamboo" or style=="cedar":_trunk_grid(id,buffer,style=="cedar")
			var inst:=MultiMeshInstance3D.new()
			inst.multimesh=batch
			inst.material_override=leaves
			inst.extra_cull_margin=1.
			if style in ["tuft","reed","fern"] or low: inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(inst)
			living[id]=inst

func _trunk_grid(id:String,buffer:PackedFloat32Array,cedar:bool) -> void:
	# 36 m cells are exact multiples of the 2 m collision grid.
	var keys:Array[Vector2i]=[]
	for i in range(0,buffer.size(),12):
		var x:=buffer[i+3]
		var z:=buffer[i+11]
		var key:=Vector2i(floori(x*.5),floori(z*.5))
		if not stems.has(key):
			stems[key]=[]
			keys.append(key)
		stems[key].append(Vector4(x,z,buffer[i+7],buffer[i+5]*(14. if not cedar else 16.)))
	stem_cells[id]=keys

func _trunk_hit(p:Vector3,delta:Vector3,margin:float) -> Vector4:
	if stems.is_empty():return MISS
	var start:=Vector2(p.x,p.z)
	var move:=Vector2(delta.x,delta.z)
	var end:=start+move
	var radius:=margin+(.21 if temple else .078)
	var lo:=Vector2i(((start.min(end)-Vector2.ONE*radius)*.5).floor())
	var hi:=Vector2i(((start.max(end)+Vector2.ONE*radius)*.5).floor())
	var d2:=move.length_squared()
	var hit:=MISS
	for x in range(lo.x,hi.x+1):
		for z in range(lo.y,hi.y+1):
			var key:=Vector2i(x,z)
			if not stems.has(key):continue
			for stem:Vector4 in stems[key]:
				if maxf(p.y,p.y+delta.y)<stem.z-.13 or minf(p.y,p.y+delta.y)>stem.z+stem.w:continue
				var rel:=start-Vector2(stem.x,stem.y)
				var c:=rel.length_squared()-radius*radius
				var t:=0.
				if d2>.000001:
					var along:=rel.dot(move)
					var discr:=along*along-d2*c
					if along>=0. or discr<0.:continue
					t=maxf(0.,(-along-sqrt(discr))/d2)
					if t>1. or t>=hit.w:continue
				elif c>0.:continue
				var normal:=(rel+t*move).normalized()
				hit=Vector4(normal.x,0.,normal.y,t)
	return hit

func blocks(pos:Vector3) -> bool:
	if not temple and stems.is_empty() and global_position.distance_squared_to(pos)>110.*110.:return false
	var p:=to_local(pos)
	return bounds.contains(p) or _trunk_hit(p,Vector3.ZERO,.14).w<1.

func contact(a:Vector3,b:Vector3,radius:float) -> Vector4:
	if stems.is_empty() and global_position.distance_squared_to(a)>180.*180.:return MISS
	var p:=to_local(a)
	var delta:=global_basis.transposed()*(b-a)
	var hit:=bounds.sweep(p,delta,radius)
	var trunk:=_trunk_hit(p,delta,radius)
	if trunk.w<hit.w:hit=trunk
	if hit.w>1. or temple:return hit
	var normal:=global_basis*Vector3(hit.x,hit.y,hit.z)
	return Vector4(normal.x,normal.y,normal.z,hit.w)

func walk_height(p:Vector3) -> float:
	if global_position.distance_squared_to(p)>110.*110.:return -1000.
	return global_position.y+bounds.walk_height(to_local(p))
