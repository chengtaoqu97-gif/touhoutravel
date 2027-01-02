extends "res://scripts/env/moon_precinct.gd"
## Garden of the Sun. Share the building shader, light clock and swept trunk grid
## with the other imported precincts. The flower banks stream independently.
const SUN_ROOT:="res://architecture/sun/"
const ORIGIN:=Vector3(Site.SUN.x,Site.SUN_Y,Site.SUN.y)
const TILE:=8
var reach:float
var meadow:ShaderMaterial
var soil:ShaderMaterial
var petals:ShaderMaterial
var tier_by_tile:Dictionary={}

class StageBounds extends Bounds:
	func build() -> void:
		_box(-12.,-6.76,5.28,.22,.91,4.65)
		_box(-12.,-8.9,2.4,.57,.93,1.74)
		for x:float in [-16.57,-7.43]:
			for z:float in [-1.4,-6.55]:_box(x,z,.28,.28,0.,5.36)
		_hip(-12.,-4.,4.58,8.38,12.74,10.2,.4,8.08)
		for i in 7:
			var z:=1.61+1.06*i
			_box(-14.91-.036*i,z,3.82,.4,-.06,.45)
			var width:=minf(3.82,4.72-.63*i)
			_box(-11.+.036*i+width*.5,z,width,.4,-.06,.45)
		for side in [-1,1]:
			_box(7.74+side*1.07,-26.,.24,.32,4.15,7.12)
			_box(7.74+side*2.51,-30.56,.15,7.94,3.7,5.01)
		_box(7.74,-26.,3.25,1.1,6.86,7.58)
		envelope=pieces[0].bounds
		for h in pieces:envelope=envelope.merge(h.bounds)

	func walk_height(p:Vector3) -> float:
		if absf(p.x+12.)<.96 and p.z>=-1. and p.z<=.65:
			return .16*clampi(1+floori((.65-p.z)/.33),1,5)
		if absf(p.x+18.72)<.76 and p.z>=-4. and p.z<=-2.35:
			return .16*clampi(1+floori((-2.35-p.z)/.33),1,5)
		if absf(p.x+12.)<4.83 and p.z<=-1. and p.z>=-9.33:return .96
		if absf(p.x+12.)<8.1 and p.z<=-4. and p.z>=-6.7:return .96
		if absf(p.x-7.74)<2.58 and p.z<=-25.76 and p.z>=-35.:
			return lerpf(4.31,3.82,smoothstep(27.,34.,-p.z))
		return -1000.

func place_sun(camera:Camera3D,lite:bool) -> void:
	view=camera
	low=lite
	reach=44. if low else 64.
	position=ORIGIN
	bounds=StageBounds.new()
	bounds.build()
	temple=true # broadleaf/cedar trunk radius, open-air lighting
	_materials()
	meadow=ShaderMaterial.new()
	meadow.shader=preload("res://shaders/sun_meadow.gdshader")
	meadow.set_shader_parameter("brush",preload("res://atlas_brush.png"))
	meadow.set_shader_parameter("sun_probes",preload("res://architecture/sun/horizon.res"))
	meadow.set_shader_parameter("sun_paths",preload("res://sun_paths.png"))
	petals=meadow.duplicate()
	petals.set_shader_parameter("textured",true)
	petals.set_shader_parameter("reach",reach)
	petals.set_shader_parameter("floret",preload("res://architecture/sun/floret.res"))
	soil=meadow.duplicate()
	soil.set_shader_parameter("sward",preload("res://terrain_grass.webp"))
	soil.set_shader_parameter("trail",preload("res://terrain_trail.webp"))
	soil.set_shader_parameter("clusters",preload("res://architecture/sun/clusters.res"))
	soil.set_shader_parameter("ground",true)
	refresh(to_local(view.global_position),true)

func _piece(id:String,show_piece:bool,material:ShaderMaterial,shadow:=true) -> void:
	if show_piece==visible_meshes.has(id):return
	if not show_piece:
		visible_meshes[id].queue_free()
		visible_meshes.erase(id)
		return
	var piece:=MeshInstance3D.new()
	piece.mesh=load(SUN_ROOT+id+".res")
	piece.material_override=material
	piece.name=id
	if not shadow:piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:piece.layers |= 4
	add_child(piece)
	visible_meshes[id]=piece

func refresh(p:Vector3,instant:=false) -> void:
	if not instant and previous.distance_squared_to(p)<2.:return
	previous=p
	settled=true
	var distance_m:=p.length()
	# The landscape below is recessed. Keep the cap even at long flight distances.
	var close:=distance_m<348.
	_piece("highland",not close,soil,false)
	_piece("land",close,soil,false)
	var detail:=distance_m<(72. if low else 112.)
	_piece("skyline",not detail and distance_m<740.,structures,false)
	_piece("stage",detail,structures)
	_piece("strings",p.distance_to(Vector3(-12,1,-8))<(16. if low else 29.),structures,false)
	_piece("gate",p.distance_to(Vector3(8,4,-30))<(48. if low else 78.),structures)
	if distance_m>610.:
		if not cells.is_empty():
			for inst:Node3D in living.values():inst.queue_free()
			living.clear()
			plant_meshes.clear()
			stems.clear()
			stem_cells.clear()
			tier_by_tile.clear()
			cells.clear()
		return
	var keep:Dictionary={}
	if not cells.has("tree"):
		cells["tree"]=load(SUN_ROOT+"tree.res").get_meta("cells")
		for key:Vector3i in cells.tree:
			_trunk_grid(str(key),cells.tree[key],true)
	for key:Vector3i in cells.tree:
		var at:=Vector3(key.x*64+32,13,key.y*64+32)
		if p.distance_squared_to(at)>pow(285. if low else 395.,2):continue
		keep[key]=true
		if not living.has(key):_batch(key,"tree"+str(key.z),cells.tree[key],leaves,false)
	if distance_m<292.:
		if not cells.has("flowers"):
			for kind:String in ["flowers","grass"]:
				cells[kind]=load(SUN_ROOT+kind+".res").get_meta("cells")
		_flower_tiles(p,keep)
	for key in living.keys():
		if not keep.has(key):
			living[key].queue_free()
			living.erase(key)
			tier_by_tile.erase(key)

func _flower_tiles(p:Vector3,keep:Dictionary) -> void:
	var center:=Vector2(p.x,p.z)
	var lo:=Vector2i(((center-Vector2.ONE*reach)/TILE).floor())
	var hi:=Vector2i(((center+Vector2.ONE*reach)/TILE).ceil())
	for ix in range(lo.x,hi.x):
		for iz in range(lo.y,hi.y):
			var key:=Vector2i(ix,iz)
			var field:bool=cells.flowers.has(key)
			if not field and not cells.grass.has(key):continue
			var sample_buffer:PackedFloat32Array=cells.flowers[key][1] if field else cells.grass[key][1]
			var d:=p.distance_to(Vector3(ix*TILE+4,sample_buffer[7]+1.,iz*TILE+4))
			if d>reach:continue
			if d<19. and cells.grass.has(key):
				var edge:=Vector3i(ix,iz,2)
				keep[edge]=true
				if not living.has(edge):_batch(edge,"grass"+str(cells.grass[key][0]),cells.grass[key][1],meadow,false)
			if not field:continue
			var variant:=str(cells.flowers[key][0])
			var tier:="distant"
			if d<(14. if low else 19.):tier="corolla"
			elif d<(28. if low else 39.):tier="bloom"
			# Each plant is drawn once. Preserve folded petals on just a few close stems.
			var hero:=Vector3i(ix,iz,3)
			var count:=mini(sample_buffer.size(),12*(4 if low else 9)) if d<6.5 else 0
			var state:=tier if count==0 else "hero"+tier
			if count:
				keep[hero]=true
				if not living.has(hero):
					_batch(hero,"near"+variant,sample_buffer.slice(0,count),meadow,true)
			if count==sample_buffer.size():continue
			keep[key]=true
			if tier_by_tile.get(key,"")!=state:
				if living.has(key):living[key].queue_free()
				tier_by_tile[key]=state
				_batch(key,tier,sample_buffer.slice(count) if count else sample_buffer,petals,false)
				if tier=="distant":
					living[key].multimesh.visible_instance_count=ceili(sample_buffer.size()/31.)

func _batch(key,style:String,buffer:PackedFloat32Array,shader:ShaderMaterial,shadow:bool) -> void:
	if not plant_meshes.has(style):plant_meshes[style]=load(SUN_ROOT+style+".res")
	var mesh:=MultiMesh.new()
	mesh.mesh=plant_meshes[style]
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.instance_count=buffer.size()/12
	if not buffer.is_empty():mesh.buffer=buffer
	var node:=MultiMeshInstance3D.new()
	node.multimesh=mesh
	node.material_override=shader
	node.extra_cull_margin=.65
	if not shadow or low:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	living[key]=node
