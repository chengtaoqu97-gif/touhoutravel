extends Node3D
## Residents are scenery, never combat targets or physics obstacles.
## Each lane is surveyed in town coordinates. Opposite pavements use separate lanes.
const LANES := [
	[Vector2(-58,5.1),Vector2(54,5.1)],
	[Vector2(3.84,3.8),Vector2(3.84,26)],
	[Vector2(-55,24.2),Vector2(53,24.2)],
	[Vector2(1.4,58),Vector2(1.4,96)],
	[Vector2(58,6.35),Vector2(-52,6.35)],
	[Vector2(-28.16,25),Vector2(-28.16,4.4)],
	[Vector2(49,22.85),Vector2(-48,22.85)],
	[Vector2(-2,105),Vector2(-2,58)],
	[Vector2(-19,4.25),Vector2(51,4.25)],
	[Vector2(40.96,5.5),Vector2(40.96,25.)],
	[Vector2(-49,25.18),Vector2(46,25.18)],
	[Vector2(-77,-57),Vector2(-77,73)],
	[Vector2(54,-60),Vector2(-56,-60)],
	[Vector2(-52,44.15),Vector2(43,44.15)],
	[Vector2(75,77),Vector2(75,-63)],
	[Vector2(1.5,302),Vector2(1.5,402)],
	[Vector2(-39,5.55),Vector2(52,5.55)],
	[Vector2(-1.5,400),Vector2(-1.5,301)],
	[Vector2(-50,23.62),Vector2(47,23.62)],
	[Vector2(-63,-14.),Vector2(60,-14.)],
]
const CLOTH := ["b44347","3a617c","456951","775284"]
const TRIM := ["efbb62","eeebe0","d28049","e7aca2"]
const SKIN := Color("f9c69b")
const HAIR := Color("30202a")
const Site = preload("res://scripts/env/village_site.gd")
var groups: Array[MultiMesh] = []
var clock := 0.
var material := ShaderMaterial.new()
var st := SurfaceTool.new()
var vertex_count := 0
var robe_weight := 0.

func _ready() -> void:
	material.shader = preload("res://shaders/passers.gdshader")
	material.set_shader_parameter("street_light",preload("res://architecture/village/street_light.png"))
	var ink_pass := ShaderMaterial.new()
	ink_pass.shader = preload("res://shaders/passers_ink.gdshader")
	material.next_pass = ink_pass
	for kind in 4:
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_custom_data = true
		mesh.use_colors = true
		mesh.mesh = _person(kind)
		mesh.instance_count = LANES.size()/4
		mesh.visible_instance_count = 0
		var node := MultiMeshInstance3D.new()
		node.multimesh = mesh
		node.material_override = material
		node.layers |= 4
		add_child(node)
		groups.append(mesh)

func step(dt: float, eye: Vector3, night: bool, low: bool) -> void:
	clock += dt
	var local := eye-global_position
	visible = absf(local.x)<185. and absf(local.y)<95. and local.z>-185. and local.z<490.
	if not visible: return
	var counts := [0,0,0,0]
	for i in LANES.size():
		if night and i%3!=0: continue
		var start: Vector2 = LANES[i][0]
		var end: Vector2 = LANES[i][1]
		var speed := 1.07+.083*(i%6)
		var travel := start.distance_to(end)/speed
		var pause := 1.5+.35*(i%4)
		var cycle := travel+pause
		var t := fposmod(clock+travel*fposmod(.435+.618034*i,1.),cycle*2.)
		if t>=cycle:
			var temp := end
			end = start
			start = temp
			t -= cycle
		var q := start.lerp(end,minf(1.,t/travel))
		var pos := Vector3(q.x,0,q.y)
		if pos.distance_squared_to(local)>(4900. if low else 8464.): continue
		var foot: float = get_parent().walk_height(global_position+pos)
		if foot>-900.: pos.y=foot-Site.DECK
		var dir := end-start
		var angle := atan2(-dir.x,-dir.y)+PI*smoothstep(travel+.18,cycle-.16,t)
		var stride := (1.-smoothstep(travel-.4,travel,t))*smoothstep(0.,.4,t)
		var phase := t*speed*5.1+float(i)
		var style := i%4
		var index: int = counts[style]
		var scale_factor := .96+.035*((i*3)%4)
		var basis := Basis(Vector3.UP,angle).scaled(Vector3.ONE*scale_factor)
		groups[style].set_instance_color(index,Color.WHITE)
		groups[style].set_instance_transform(index,Transform3D(basis,pos))
		groups[style].set_instance_custom_data(index,Color(.5+.5*sin(phase)*stride,.5+.5*cos(phase)*stride,.5+.5*sin(clock*.86+i),1.))
		counts[style]+=1
	for i in 4: groups[i].visible_instance_count=counts[i]

# One shared mesh per outfit. The first UV is a rigid joint or cloth weight
# for passers.gdshader. Profiles are (relative height, relative radius).
const TUBE := [Vector2(-1.,0.),Vector2(-.95,1.),Vector2(.95,1.),Vector2(1.,0.)]
const OVAL := [Vector2(-1.,0.),Vector2(-.85,.54),Vector2(-.5,.87),Vector2(0.,1.),
	Vector2(.5,.87),Vector2(.85,.54),Vector2(1.,0.)]
const FACE := [Vector2(-1.,0.),Vector2(-.92,.43),Vector2(-.72,.76),Vector2(-.31,.969),
	Vector2(.15,1.),Vector2(.49,.9),Vector2(.83,.61),Vector2(1.,0.)]
const KIMONO := [Vector2(-1.,0.),Vector2(-.986,1.),Vector2(-.5,.939),Vector2(.29,.814),
	Vector2(.72,.79),Vector2(.97,.702),Vector2(1.,0.)]
const SLEEVE := [Vector2(-1.,0.),Vector2(-.985,1.),Vector2(-.62,1.027),Vector2(.295,.84),
	Vector2(.73,.794),Vector2(.92,.539),Vector2(1.,0.)]

func _shape(p: Vector3, size: Vector3, dye: Color, joint:=0., profile:=TUBE,
		segments:=10, lean:=0., pleat:=0.) -> void:
	var base := vertex_count
	vertex_count += profile.size()*segments
	st.set_uv(Vector2(joint,robe_weight))
	for j in profile.size():
		var ring: Vector2 = profile[j]
		var diff: Vector2 = profile[mini(j+1,profile.size()-1)]-profile[maxi(j-1,0)]
		var slope := -diff.y*size.x/maxf(.0001,diff.x*size.y)
		if ring.y==0.:
			slope = signf(ring.x)*48.
		for i in segments:
			var a := TAU*i/segments
			var fold := pleat*(i%2)*(.6-.4*ring.x)
			var radius := ring.y*(1.-fold)
			var turn := a+(.076 if i%2==0 else -.076)*pleat*10.
			st.set_color(dye.darkened(fold*1.74+.10*(1.-ring.x)))
			st.set_normal(Vector3(cos(turn),slope,sin(turn)*size.x/size.z).normalized())
			st.add_vertex(p+Vector3(radius*size.x*cos(a)+lean*ring.x,ring.x*size.y,radius*size.z*sin(a)))
			if j>0:
				var l := base+(j-1)*segments+i
				var h := base+(j-1)*segments+(i+1)%segments
				if profile[j-1].y>0.:
					st.add_index(l)
					st.add_index(h)
					st.add_index(h+segments)
				if ring.y>0.:
					st.add_index(l)
					st.add_index(h+segments)
					st.add_index(l+segments)

func _head(kind: int, trim: Color, hair: Color) -> void:
	var pinned := kind in [0,3]
	var white := Color("fff2d8")
	_shape(Vector3(0,1.527,-.018),Vector3(.147,.189,.147),SKIN,3.,FACE,20)
	_shape(Vector3(0,1.63,.021),Vector3(.177,.135,.184),hair,3.,OVAL,18)
	_shape(Vector3(0,1.536,.084),Vector3(.168,.183,.112),hair,3.,OVAL,16)
	_shape(Vector3(0,1.422,-.14),Vector3(.019,.004,.005),Color("a15145"),3.,OVAL,6)
	_shape(Vector3(0,1.466,-.157),Vector3(.008,.012,.009),SKIN,3.,OVAL,6)
	for sign_x: float in [-1.,1.]:
		var x := sign_x*.057
		_shape(Vector3(x,1.499,-.152),Vector3(.031,.027,.009),white,3.,OVAL)
		_shape(Vector3(x,1.50,-.16),Vector3(.019,.028,.008),hair,3.,OVAL)
		_shape(Vector3(x-.005,1.51,-.168),Vector3(.005,.006,.003),white,3.,OVAL,5)
		_shape(Vector3(x,1.522,-.157),Vector3(.032,.006,.006),HAIR,3.,OVAL,6)
		_shape(Vector3(x,1.552,-.154),Vector3(.033,.005,.005),hair,3.,OVAL,6)
		_shape(Vector3(.142*sign_x,1.486,.009),Vector3(.021,.035,.019),SKIN,3.,OVAL,8)
		_shape(Vector3(.136*sign_x,1.54,-.072),Vector3(.034,.15 if pinned else .081,.059),hair,3.,OVAL,8,.016*sign_x)
		if kind==3:
			_shape(Vector3(.152*sign_x,1.417,.066),Vector3(.058,.208,.076),hair,3.,FACE,9,-.022*sign_x)
	# Overlapping tapered locks sweep across the forehead and around the crown.
	for j in range(-3,4):
		var side := absf(j/3.)
		_shape(Vector3(j*.039,1.627,-.149+side*side*.052),
			Vector3(.034,.076+.017*side+.008*(j%2),.032),hair.lightened(.034*(j%3)),3.,FACE,8,.018 if kind<2 else -.018)
	if pinned:
		_shape(Vector3(0,1.731,.101),Vector3(.103,.105,.103),hair,3.,OVAL,14)
		_shape(Vector3(0,1.738,.094),Vector3(.108,.014,.113),trim,3.,TUBE,14)
		for j in 5:
			var a := j*TAU/5.
			_shape(Vector3(.134+.034*cos(a),1.69+.034*sin(a),.024),Vector3(.025,.024,.019),trim,3.,OVAL,6)
		_shape(Vector3(.134,1.69,.005),Vector3(.02,.019,.015),white,3.,OVAL,6)
	elif kind==1:
		_shape(Vector3(0,1.634,.017),Vector3(.186,.025,.196),trim,3.,TUBE,16)
		for i: float in [-1.,1.]:
			_shape(Vector3(i*.04,1.571,.193),Vector3(.033,.09,.019),trim,3.,SLEEVE,6,-i*.042)
	else:
		var straw := Color("d7af66")
		_shape(Vector3(0,1.772,.012),Vector3(.345,.126,.345),straw,3.,
			[Vector2(-1.,0.),Vector2(-.94,1.),Vector2(.90,.134),Vector2(1.,0.)],24)
		for i in 5:
			var radius := .346-.053*i
			_shape(Vector3(0,1.655+.042*i,.012),Vector3(radius,.004,radius),straw.darkened(.19),3.,TUBE,24)

func _person(kind: int) -> ArrayMesh:
	vertex_count = 0
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var coat := Color(CLOTH[kind])
	var trim := Color(TRIM[kind])
	var long_robe := kind in [0,3]
	robe_weight = 1. if long_robe else 0.
	var hair := Color(["43232b","232332","482d25","2a1d27"][kind])
	var linen := Color("f4e4cc")
	var cord := Color("753443")
	for i: float in [-1.,1.]:
		var x := i*.091
		_shape(Vector3(x,.43,0),Vector3(.066,.402,.076),Color("393647"),i,SLEEVE)
		_shape(Vector3(x,.035,-.04),Vector3(.075,.028,.147),Color("66412e"),i)
		_shape(Vector3(x,.091,-.038),Vector3(.065,.046,.133),linen,i,OVAL)
		_shape(Vector3(x,.148,0),Vector3(.064,.075,.069),linen,i)
		_shape(Vector3(x,.106,-.084),Vector3(.071,.034,.024),cord,i,OVAL)
		_shape(Vector3(i*.229,1.062,0),Vector3(.105,.27,.14),coat,i*2.,SLEEVE,14,-.053*i,.056)
		_shape(Vector3(i*.28,.814,0),Vector3(.114,.022,.151),trim,i*2.,TUBE,14)
		_shape(Vector3(i*.276,.861,0),Vector3(.112,.007,.151),trim,i*2.,TUBE,14)
		_shape(Vector3(i*.28,.756,-.032),Vector3(.049,.092,.049),SKIN,i*2.,OVAL)
		_shape(Vector3(i*.251,.749,-.068),Vector3(.019,.036,.021),SKIN,i*2.,OVAL,6)
		if long_robe:
			# Petal embroidery on each sleeve, skinned with its cuff.
			for j in 5:
				var a := j*TAU/5.
				_shape(Vector3(i*.264+.021*cos(a),.943+.021*sin(a),-.138),
					Vector3(.014,.014,.004),trim,i*2.,TUBE,5)
			_shape(Vector3(i*.264,.943,-.142),Vector3(.013,.013,.004),linen,i*2.,TUBE,6)
	_shape(Vector3(0,1.079,0),Vector3(.197,.265,.138),coat,0.,SLEEVE,16)
	_shape(Vector3(0,1.327,0),Vector3(.071,.126,.073),SKIN,0.,TUBE,12)
	for i: float in [-1.,1.]:
		_shape(Vector3(.038*i,1.191,-.116),Vector3(.026,.155,.024),linen,0.,TUBE,8,.074*i)
		_shape(Vector3(.066*i,1.183,-.126),Vector3(.021,.151,.023),trim,0.,TUBE,8,.074*i)
	var hem := .192 if long_robe else .566
	_shape(Vector3(0,(hem+.876)*.5,0),Vector3(.259,(.876-hem)*.5,.211),coat,4.,KIMONO,32,0.,.057)
	for n in 2:
		_shape(Vector3(0,hem+.033+n*.051,0),Vector3(.261-n*.003,.018-n*.012,.214-n*.003),trim,4.,TUBE,32,0.,.057)
	_shape(Vector3(0,.958,0),Vector3(.213,.101,.158),trim,0.,TUBE,16)
	_shape(Vector3(0,.95,0),Vector3(.216,.018,.161),cord,0.,TUBE,16)
	_shape(Vector3(0,.95,-.17),Vector3(.032,.031,.017),Color("f2cb68"),0.,OVAL)
	_head(kind,trim,hair)
	if long_robe:
		for i: float in [-1.,1.]:
			_shape(Vector3(.105*i,.96,.155),Vector3(.1,.089,.066),trim,0.,OVAL,12,.023*i)
			_shape(Vector3(.081*i,.818,.173),Vector3(.046,.127,.022),trim,0.,SLEEVE,8,-.043*i)
		_shape(Vector3(0,.964,.194),Vector3(.067,.066,.058),cord,0.,OVAL)
	elif kind==1:
		_shape(Vector3(0,1.133,.221),Vector3(.224,.194,.128),Color("b08454"),0.,TUBE,8)
		for i: float in [-1.,1.]:
			_shape(Vector3(.102*i,1.133,.221),Vector3(.022,.201,.134),cord)
	else:
		_shape(Vector3(0,1.092,.247),Vector3(.211,.273,.138),Color("a97942"),0.,TUBE,14)
		for n in 8:
			_shape(Vector3(0,.848+.068*n,.247),Vector3(.214,.012,.145),Color("6b4730"),0.,TUBE,14)
		for n in 9:
			_shape(Vector3(.168*cos(n*2.4),1.355+.009*n,.247+.088*sin(n*2.4)),Vector3(.06,.066,.058),
				Color("aec561") if n%3 else Color("da5836"),0.,OVAL,6)
	return st.commit()
