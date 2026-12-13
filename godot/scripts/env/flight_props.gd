extends RefCounted

const MeshUpload = preload("res://scripts/mobile/mesh_upload.gd")
## Original props for the flight and crafting loop. The broom travels along -Z.

static func broom() -> Node3D:
	var root := Node3D.new()
	root.name = "SpellworkBroom"
	var wood := _paint(Color("#764b34"))
	var grip := _paint(Color("#382a40"))
	var binding := _paint(Color("#c8aa71"))
	var handle := [
		Vector3(.025,.17,-1.45), Vector3(.005,.09,-1.16),
		Vector3(-.029,.038,-.78), Vector3(-.032,.009,-.46),
		Vector3(0.,.0,-.14), Vector3(.028,-.032,.29), Vector3(.03,-.046,.57),
	]
	for i in range(handle.size()-1):
		var thickness := lerpf(.026,.041,i/float(handle.size()-2))
		_rod(root,handle[i],handle[i+1],thickness,thickness+.003,wood,9)
	_ball(root,handle[0],Vector3(.030,.031,.037),wood)
	_rod(root,Vector3(-.003,.076,-1.15),Vector3(-.025,.046,-.89),.038,.035,grip,10)
	for i in 6:
		var z := -.91 - .044*i
		var y := .048 + .005*i
		_rod(root,Vector3(-.018,y,z-.012),Vector3(-.018,y,z+.012),.039,.039,binding,10)
	var straw := SurfaceTool.new()
	straw.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stream := RandomNumberGenerator.new()
	stream.seed=3901
	var straw_palette := [
		Color("#91643a"),Color("#b47e43"),Color("#d09a57"),Color("#d9ad6e"),Color("#e4c18a")
	]
	for i in 54:
		var angle := i * 2.39996323
		var spread := sqrt(stream.randf()) * .93 + .07
		var start := Vector3(.03+cos(angle)*.042,-.038+sin(angle)*.046,.29+stream.randf_range(-.03,.06))
		var elbow := Vector3(.03+cos(angle)*.10*spread,-.058+sin(angle)*.075*spread,.61)
		var end := Vector3(.045+cos(angle)*.205*spread,-.085+sin(angle)*.128*spread,.99+stream.randf_range(-.09,.09))
		var straw_color: Color = straw_palette[i%straw_palette.size()]
		_straw_segment(straw,start,elbow,.009,.012,straw_color.darkened(.16))
		_straw_segment(straw,elbow,end,.012,.005,straw_color)
	straw.generate_normals()
	var straw_mat := _paint(Color.WHITE)
	straw_mat.vertex_color_use_as_albedo=true
	straw.set_material(straw_mat)
	_mesh(root,straw.commit(),null)
	for i in 9:
		var z := .37+.014*i
		var width := .058 + .004*i
		_rod(root,Vector3(.025,-.040,z-.009),Vector3(.025,-.041,z+.009),
			width,width+.004,binding if i%3!=1 else grip,12)
	_batch(root)
	return root


static func camp(alchemy:bool) -> Node3D:
	var root := Node3D.new()
	root.name = "AlchemyBench" if alchemy else "MushroomHotpot"
	var stone := _paint(Color("#6d7172"))
	var fieldstone := _paint(Color("#8b8a7f"))
	var ash := _paint(Color("#464039"))
	var cedar := _paint(Color("#765944"))
	var rim := _paint(Color("#a98567") if alchemy else Color("#4a4946"))
	var pot := _paint(Color("#364653") if alchemy else Color("#645249"))
	var surface_y := .78 if alchemy else .47
	if alchemy:
		for x:float in [-.89,.89]:
			for z:float in [-.36,.36]:
				_box(root,Vector3(x,.34,z),Vector3(.13,.68,.13),cedar)
				_box(root,Vector3(x,.065,z),Vector3(.19,.13,.20),fieldstone)
		_box(root,Vector3(0.,.68,0.),Vector3(2.18,.12,.91),cedar)
		for z:float in [-.45,.45]:
			_box(root,Vector3(0.,.60,z),Vector3(2.12,.075,.045),ash)
		_jar(root,Vector3(-.79,.75,-.13),.205,.110,Color("#a45c87"))
		_jar(root,Vector3(-.51,.75,-.25),.235,.092,Color("#547aab"))
		_jar(root,Vector3(.83,.75,.19),.158,.113,Color("#c2a270"))
	else:
		var stream := RandomNumberGenerator.new()
		stream.seed=9403
		_disk(root,Vector3(0.,.015,0.),.49,.028,ash,18)
		for i in 10:
			var a := TAU*i/10.
			var radius := .50 + stream.randf_range(-.05,.045)
			_ball(root,Vector3(cos(a)*radius,.055,sin(a)*radius),Vector3(
				stream.randf_range(.105,.16),stream.randf_range(.078,.13),stream.randf_range(.10,.15)),
				stone if i%4==1 else fieldstone)
		for a:float in [.4,2.45,4.53]:
			var support := Vector3(cos(a)*.37,.17,sin(a)*.37)
			_rod(root,support*.93+Vector3.DOWN*.09,support+Vector3.UP*.27,.038,.029,ash,7)
		_rod(root,Vector3(-.33,.11,-.17),Vector3(.34,.14,.11),.070,.052,cedar,7)
		_rod(root,Vector3(.10,.10,-.31),Vector3(-.12,.12,.30),.066,.054,cedar,7)
		_fire(root)
	var lowest := surface_y-.175
	var profile := [
		Vector2(0.,lowest),Vector2(.27,lowest),Vector2(.339,surface_y-.125),
		Vector2(.401,surface_y-.055),Vector2(.417,surface_y+.094),
		Vector2(.410,surface_y+.175),Vector2(.417,surface_y+.194),
		Vector2(.385,surface_y+.196),Vector2(.378,surface_y+.162),Vector2(.38,surface_y+.072),
		Vector2(.10,surface_y-.101),Vector2(0.,surface_y-.102)
	]
	_mesh(root,_bowl(profile),pot)
	_hoop(root,Vector3(0.,surface_y+.183,0.),.398,.017,rim,24)
	for side:float in [-1.,1.]:
		var x := side*.42
		var y := surface_y+.092
		_rod(root,Vector3(x,y,-.12),Vector3(side*.53,y+.008,-.09),.017,.018,rim,7)
		_rod(root,Vector3(side*.53,y+.008,-.09),Vector3(side*.53,y+.008,.09),.018,.018,rim,7)
		_rod(root,Vector3(side*.53,y+.008,.09),Vector3(x,y,.12),.016,.017,rim,7)
	if alchemy:
		var broth := _paint(Color("#61aa94"),Color("#63d4b0"),.2)
		_disk(root,Vector3(0.,surface_y+.137,0.),.376,.008,broth,24)
		_hoop(root,Vector3(.066,surface_y+.143,-.017),.126,.008,_paint(Color("#a6e7ba"),Color("#a6e7ba"),.35),15)
		_hoop(root,Vector3(-.134,surface_y+.144,.1),.064,.008,broth,10)
	else:
		_disk(root,Vector3(0.,surface_y+.141,0.),.372,.014,_paint(Color("#b37d48")),24)
		var colored := [_paint(Color("#ddc095")),_paint(Color("#e8ceb0")),_paint(Color("#91a161"))]
		for i in 12:
			var a := i*2.39996
			var position := Vector3(cos(a)*.29,surface_y+.151,sin(a)*.27)*Vector3(.56+(i%3)*.17,1.,.56+(i%3)*.17)
			_ball(root,position,Vector3(.049+(i%3)*.015,.022,.049),colored[i%3])
		_rod(root,Vector3(-.68,.071,.27),Vector3(-.41,.083,.56),.018,.028,cedar,7)
	_batch(root)
	return root


static func _batch(root:Node3D) -> void:
	# Meshes are static relative to these props, even when the broom moves.
	var groups: Dictionary[Material, SurfaceTool] = {}
	for part:MeshInstance3D in root.get_children():
		for surface in part.mesh.get_surface_count():
			var paint := part.material_override
			if paint==null:
				paint=part.mesh.surface_get_material(surface)
			if not groups.has(paint):
				var geometry := SurfaceTool.new()
				geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
				groups[paint]=geometry
			groups[paint].append_from(part.mesh,surface,part.transform)
		part.free()
	var combined := ArrayMesh.new()
	for paint in groups:
		var geometry := groups[paint]
		geometry.set_material(paint)
		geometry.index()
		geometry.commit(combined)
	_mesh(root,combined,null)


static func _paint(color:Color, emission:=Color.BLACK, intensity:=0.) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color=color
	mat.diffuse_mode=BaseMaterial3D.DIFFUSE_TOON
	mat.roughness=.88
	if intensity>0.:
		mat.emission_enabled=true
		mat.emission=emission
		mat.emission_energy_multiplier=intensity
	return mat


static func _mesh(parent:Node3D, mesh:Mesh, material:Material, point:=Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh=mesh
	part.material_override=material
	parent.add_child(part)
	part.position=point
	return part


static func _rod(parent:Node3D, a:Vector3, b:Vector3, radius_a:float, radius_b:float,
		material:Material, sides:int) -> void:
	var shape := CylinderMesh.new()
	shape.top_radius=radius_b
	shape.bottom_radius=radius_a
	shape.height=a.distance_to(b)
	shape.radial_segments=sides
	shape.rings=0
	var node := _mesh(parent,shape,material,(a+b)*.5)
	node.quaternion=Quaternion(Vector3.UP,(b-a).normalized())


static func _box(parent:Node3D,p:Vector3,dimensions:Vector3,material:Material) -> void:
	var shape := BoxMesh.new()
	shape.size=dimensions
	_mesh(parent,shape,material,p)


static func _ball(parent:Node3D,p:Vector3,radii:Vector3,material:Material) -> void:
	var shape := SphereMesh.new()
	shape.radial_segments=10
	shape.rings=4
	var node := _mesh(parent,shape,material,p)
	node.scale=radii*2.


static func _disk(parent:Node3D,p:Vector3,radius:float,height:float,material:Material,sides:int) -> void:
	var shape := CylinderMesh.new()
	shape.top_radius=radius
	shape.bottom_radius=radius
	shape.height=height
	shape.radial_segments=sides
	shape.rings=0
	_mesh(parent,shape,material,p)


static func _hoop(parent:Node3D,p:Vector3,radius:float,tube:float,material:Material,sides:int) -> void:
	var shape := TorusMesh.new()
	shape.inner_radius=radius-tube
	shape.outer_radius=radius+tube
	shape.rings=sides
	shape.ring_segments=6
	_mesh(parent,shape,material,p)


static func _straw_segment(mesh:SurfaceTool,start:Vector3,end:Vector3,base:float,tip:float,tint:Color) -> void:
	for i in 3:
		var a := Vector2.from_angle(TAU*i/3.)
		var b := Vector2.from_angle(TAU*(i+1)/3.)
		var a0 := start+Vector3(a.x,a.y,0.)*base
		var b0 := start+Vector3(b.x,b.y,0.)*base
		var a1 := end+Vector3(a.x,a.y,0.)*tip
		var b1 := end+Vector3(b.x,b.y,0.)*tip
		for vertex:Vector3 in [a0,a1,b0,b0,a1,b1]:
			mesh.set_color(tint.lightened(.07*i))
			mesh.add_vertex(vertex)


static func _bowl(profile:Array) -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(profile.size()-1):
		var lower: Vector2=profile[i]
		var upper: Vector2=profile[i+1]
		for j in 24:
			var a := Vector2.from_angle(TAU*j/24.)
			var b := Vector2.from_angle(TAU*(j+1)/24.)
			var a0 := Vector3(a.x*lower.x,lower.y,a.y*lower.x)
			var b0 := Vector3(b.x*lower.x,lower.y,b.y*lower.x)
			var a1 := Vector3(a.x*upper.x,upper.y,a.y*upper.x)
			var b1 := Vector3(b.x*upper.x,upper.y,b.y*upper.x)
			for vertex:Vector3 in [a0,b0,a1,b0,b1,a1]:
				mesh.add_vertex(vertex)
	mesh.generate_normals()
	mesh.index()
	return MeshUpload.commit(mesh)


static func _jar(root:Node3D,p:Vector3,height:float,radius:float,paint:Color) -> void:
	var profile := [
		Vector2(0,0),Vector2(radius*.72,0),Vector2(radius*.94,height*.20),Vector2(radius,height*.66),
		Vector2(radius*.59,height*.89),Vector2(radius*.59,height),Vector2(0,height),
	]
	_mesh(root,_bowl(profile),_paint(paint),p)
	_disk(root,p+Vector3.UP*(height+.014),radius*.63,.029,_paint(Color("#8b684c")),10)


static func _fire(root:Node3D) -> void:
	var ember := _paint(Color("#f9883d"),Color("#f86128"),.65)
	var heart := _paint(Color("#f5bb59"),Color("#ffa542"),.7)
	for i in 7:
		var angle := TAU*i/7.
		var base := Vector3(cos(angle)*.13,.096,sin(angle)*.13)
		var tip := Vector3(cos(angle+.20)*.063,.263+.061*(i%3),sin(angle+.20)*.063)
		_rod(root,base,tip,.075,.002,heart if i%3==0 else ember,5)
