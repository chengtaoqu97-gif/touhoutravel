extends RefCounted
## A separate, deterministic garden dressing. Never edits a source mesh, the
## terrain heightfield, the original placement RNG, save data or player logic.
const Upload = preload("res://scripts/mobile/mesh_upload.gd")
const Boughs = preload("res://scripts/env/leaf_boughs.gd")
const GARDEN := preload("res://shaders/shrine_grove.gdshader")
const TURN := 2.39996323
const BARK := 0.0
# 1 = the project's leaf sprigs on forked branches
const CEDAR := 2.0
const FLOWER := 3.0
const BOULDER := 4.0
const FERN := 5.0
var rng := RandomNumberGenerator.new()
var holder: Node3D
var mat := ShaderMaterial.new()
var st := SurfaceTool.new()


func build(shrine: Node3D) -> void:
	holder = Node3D.new()
	holder.name = "HakureiGrove"
	shrine.add_child(holder)
	mat.shader = GARDEN
	var needles := ImageTexture.create_from_image(preload("res://architecture/hakurei/cedar_needles.res"))
	mat.set_shader_parameter("needles",needles)
	mat.set_shader_parameter("sprigs",preload("res://canopy_sprigs.png"))
	mat.set_shader_parameter("grain",preload("res://shrine_granite.webp"))
	mat.set_shader_parameter("bark",preload("res://forest_bark.webp"))
	var layout := placements()
	_cedar()
	_batch("Cryptomeria",layout.cedars,265.,true)
	_blossom()
	_batch("Camellias",layout.camellias,123.,true)
	_rock()
	_batch("MossyBank",layout.rocks,112.,false)
	_fern()
	_batch("Understory",layout.ferns,68.,false)
	_lanterns(shrine)

# CPU poses are also inspectable in headless tests, where reading back a
# MultiMesh transform from the dummy driver returns an identity matrix.
func placements() -> Dictionary:
	rng.seed = 634981
	# The 25 m torii, stair handrails, bell, drum, east-west path, old
	# teleport circle (0,48), residence and stream remain unobstructed.
	var cedars: Array[Transform3D] = []
	var camellias: Array[Transform3D] = []
	var rocks: Array[Transform3D] = []
	var ferns: Array[Transform3D] = []
	for row in 3:
		for column in 10:
			var x := (column-4.5)*6.6 + rng.randf_range(-1.8,1.8)
			var z := -33.6-row*5.78+rng.randf_range(-1.45,1.45)
			cedars.append(_tree(x,z,rng.randf_range(16.,25.)))
	for q in [Vector2(-11.4,-18.),Vector2(-7.4,-12.8),Vector2(-1.8,-16.8),
			Vector2(3.7,-12.),Vector2(8.1,-12.0),Vector2(-10.6,-3.7),Vector2(9.6,-5.8),
			Vector2(-13.7,6.3),Vector2(-11.8,15.),Vector2(-15.3,19.4),Vector2(12.9,18.6)]:
		cedars.append(_tree(q.x,q.y,rng.randf_range(14.4,21.)))
	for side: float in [-1.,1.]:
		for i in 7:
			var x := side*rng.randf_range(9.8,15.)
			var z := 23.6+i*4.55+rng.randf_range(-1.35,1.35)
			var height := rng.randf_range(12.,21.)*(.68 if side<0. else .9)
			cedars.append(_tree(x,z,height))
		for i in 5:
			var z := 24.1+i*6.7+rng.randf_range(-1.4,1.4)
			cedars.append(_tree(side*rng.randf_range(5.7,8.),z,rng.randf_range(8.5,12.3)))
		# Flowering forks frame the approach, not the interactive entries.
		for q in [Vector3(6.6,4.6,3.04),Vector3(6.55,4.1,15.7),Vector3(5.94,4.45,22.4),
				Vector3(5.36,4.48,29.65),Vector3(4.78,4.6,36.7),Vector3(5.08,5.5,44.0),
				Vector3(5.5,4.9,51.2)]:
			var x: float = q.x*side
			var z: float = q.z+rng.randf_range(-.32,.32)
			var scale: float = q.y*rng.randf_range(.94,1.12)/5.
			camellias.append(_pose(x,z,Vector3.ONE*scale))
			for i in 9:
				var a := TURN*i
				var r := rng.randf_range(.46,1.39)
				_bank(rocks,ferns,x+cos(a)*r,z+sin(a)*r,rng.randf_range(.31,.63))
		# Staggered runs of retaining stones follow the existing graded banks.
		# Even the nearest rock lies outside the outside face of the balustrade.
		for row in 3:
			for i in 21:
				var z := 29.3+i*1.29+rng.randf_range(-.37,.37)
				var x := side*(3.91+row*1.29+rng.randf_range(-.30,.28))
				_bank(rocks,ferns,x,z,rng.randf_range(.81,1.22))
		for i in 32:
			var z := rng.randf_range(1.87,28.8)
			if absf(z-12.)<1.8 or absf(z-16.2)<1.92 or absf(z-6.13)<1.15: continue
			var x := side*rng.randf_range(3.55,5.77)
			_bank(rocks,ferns,x,z,rng.randf_range(.23,.46))
		for i in 31:
			var z := rng.randf_range(3.21,28.75)
			if absf(z-12.)<1.69 or absf(z-16.2)<1.7: continue
			ferns.append(_pose(side*rng.randf_range(2.28,2.61),z,Vector3.ONE*rng.randf_range(.19,.43)))
	# The lateral gardens do not overlap any door sill, pavilion or stone route.
	for q in [Vector2(19.6,-3.7),Vector2(35.,1.6),Vector2(36.7,15.6),Vector2(23.4,17.1),
			Vector2(-25.8,2.3),Vector2(-12.6,-7.5),Vector2(-14.,15.)]:
		camellias.append(_pose(q.x,q.y,Vector3.ONE*rng.randf_range(.77,1.03)))
		for j in 6:
			_bank(rocks,ferns,q.x+cos(j*TURN)*1.21,q.y+sin(j*TURN),rng.randf_range(.39,.71))
	return {"cedars":cedars, "camellias":camellias, "rocks":rocks, "ferns":ferns}


# These are decorative inserts batched with the original wood, bronze and
# paper, not independent lights or a new real-time shadow pass.
func _lanterns(shrine: Node3D) -> void:
	for side: float in [-1.,1.]:
		for row in 60:
			var bed := Vector3(side*.805,-row*.16-.066,30.+row*.4)
			shrine._box(bed,Vector3(.17,.194,.385),Color("#666259"),2)
		var x := side*3.53
		var wood := Color("#4d3028")
		var brass := Color("#b29459")
		var origin := Vector3(x,2.68,1.12)
		shrine._column(origin+Vector3.UP*.69,.033,1.02,wood)
		shrine._column(origin,.28,.39,Color("#f1c383"),8)
		for y: float in [-.215,.215]:
			shrine._column(origin+Vector3.UP*y,.36,.055,wood)
			shrine._column(origin+Vector3.UP*y*.79,.30,.021,brass,6)
		for i in 6:
			var at := origin+_dir(i*TAU/6.)*.143
			shrine._column(at,.021,.39,wood)
		shrine._orb(origin-Vector3.UP*.29,Vector3(.092,.135,.092),brass,6)
		# Split indigo valances in the outer bays. Their ties clear the
		# moving bell and the sightline to the offertory chest.
		for i in 4:
			var dx := side*(2.51+i*.55)
			shrine._box(Vector3(dx,3.13,.74),Vector3(.542,.57+.041*sin(i*2.7),.044),Color("#44355b"),7)
			shrine._box(Vector3(dx,2.886-.0205*sin(i*2.7),.768),Vector3(.532,.019,.012),brass,6)
		for i in 2:
			var crest := Vector3(side*(2.51+i*1.65),3.11,.779)
			for j in 5:
				var a := j*TAU/5.
				shrine._orb(crest+Vector3(cos(a),sin(a),0.)*.064,Vector3(.087,.087,.02),Color("#ded7bd"),4)
			shrine._orb(crest+Vector3(0,0,.008),Vector3(.056,.056,.022),brass,6)
		for z: float in [5.6,12.4,19.9,29.]:
			# A frosted insert behind the existing stone chamber grille.
			shrine._column(Vector3(side*2.97,1.445,z),.321,.235,Color("#baa06d"),8)


func _dir(a: float) -> Vector3:
	return Vector3(cos(a),0,sin(a))


func _floor_at(x: float,z: float) -> float:
	# Local, flat plateau: match landscape.height inside the original stair cut.
	return -.085-clampf(z-30.,0.,24.)*.4*(1.-smoothstep(4.,10.,absf(x)))*(1.-smoothstep(54.,81.,z))


func _pose(x: float,z: float,s: Vector3) -> Transform3D:
	var b := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(s)
	return Transform3D(b,Vector3(x,_floor_at(x,z),z))


func _tree(x: float,z: float,h: float) -> Transform3D:
	var width := rng.randf_range(.68,1.04)*(.64+.36*h/16.)*(1.15 if z< -11. else 1.)
	return _pose(x,z,Vector3(width,h/16.,width))


func _bank(rocks: Array[Transform3D],ferns: Array[Transform3D],x: float,z: float,r: float) -> void:
	var scale := Vector3(r*rng.randf_range(.83,1.21),r*rng.randf_range(.61,1.06),r)
	var xf := _pose(x,z,scale)
	# Keep the exposed crowns low at the path and bury the rear on slopes.
	xf.origin.y -= .11*r
	rocks.append(xf)
	var f := rng.randf_range(.43,1.13)*sqrt(r)
	var fz := z+rng.randf_range(-r,r)
	var fx := signf(x)*maxf(absf(x)-r*.74,3.54 if fz>=29. else 2.26)
	ferns.append(_pose(fx,fz,Vector3.ONE*f))


func _batch(label: String, transforms: Array[Transform3D], reach: float, shadow: bool) -> void:
	st.index()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = Upload.commit(st)
	batch.instance_count = transforms.size()
	for i in transforms.size():
		batch.set_instance_transform(i,transforms[i])
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = batch
	node.material_override = mat
	node.visibility_range_end = reach
	node.visibility_range_end_margin = 8.
	if not shadow: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(node)


func _point(p: Vector3,n: Vector3,c: Color,kind: float,weight: float=0.) -> void:
	st.set_normal(n)
	st.set_color(c)
	st.set_uv(Vector2.ZERO)
	st.set_uv2(Vector2(kind,weight))
	st.add_vertex(p)


func _tri(a: Vector3,b: Vector3,c: Vector3,n: Vector3,col: Color,kind: float) -> void:
	_point(a,n,col,kind)
	_point(b,n,col,kind)
	_point(c,n,col,kind)


func _limb(a: Vector3,b: Vector3,r0: float,r1: float,sides: int) -> void:
	var axis := (b-a).normalized()
	var e := axis.cross(Vector3.BACK if absf(axis.z)<.92 else Vector3.RIGHT).normalized()
	var f := axis.cross(e)
	for i in sides:
		var normal := e*cos(i*TAU/sides)+f*sin(i*TAU/sides)
		var next := e*cos((i+1)*TAU/sides)+f*sin((i+1)*TAU/sides)
		var tint := Color("#635343").darkened(.12*(i%3))
		for k: int in [0,1,2,0,2,3]:
			var n := normal if k in [0,3] else next
			var p := a+n*r0 if k<2 else b+n*r1
			_point(p,n,tint,BARK)


func _cedar() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_limb(Vector3(0,-1.,0),Vector3(0,.5,0),.53,.32,9)
	_limb(Vector3(0,.5,0),Vector3(0,6.,0),.32,.20,9)
	_limb(Vector3(0,6.,0),Vector3(0,15.5,0),.20,.036,7)
	# Curved, two-sided fronds sweep around a slender bole. Each branch
	# has a raised spine and two downturned wings. No view-facing geometry.
	for i in 61:
		var t := i/61.
		var y := 2.96+12.94*t
		var length := (3.26-2.95*pow(t,2.14))*rng.randf_range(.57,1.1)
		var dir := _dir(TURN*i+rng.randf_range(-.21,.21))
		var wing := dir.cross(Vector3.UP)
		var arm := dir*length+Vector3.UP*((t-.42)*.96+rng.randf_range(-.35,.4))
		var start := Vector3.UP*y
		var tone := Color("#293b2d").lerp(Color("#697656"),clampf(.36*t+rng.randf_range(.05,.59),0.,1.))
		for side: float in [-1.,1.]:
			var n := (dir*.58+Vector3.UP*.62+wing*side*.5).normalized()
			var tilt := Vector3.DOWN*(.54+.18*sin(float(i)*3.3))+wing*side*.66
			var edge := (tilt+dir*.19)*length*.94
			for k: int in [0,1,2,0,2,3]:
				var u := 1. if k in [1,2] else .0
				var v := 1. if k>=2 else .0
				st.set_uv(Vector2(u,.5+v*side*.5))
				st.set_uv2(Vector2(CEDAR,u))
				st.set_normal((n+dir*(u-.5)*.36).normalized())
				st.set_color(tone.darkened(.28-.21*u+.11*v))
				st.add_vertex(start+arm*u+edge*v*(1.-u*.42))


func _blossom() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fork := Vector3(-.14,1.55,.25)
	_limb(Vector3(0,-.6,0),Vector3(.07,.8,.06),.31,.195,8)
	_limb(Vector3(.07,.8,.06),fork,.195,.15,8)
	for i in 8:
		var dir := _dir(i*TURN)
		_limb(Vector3(0,.49,0),dir*rng.randf_range(.54,1.08)-Vector3.UP*.06,.112,.064,5)
		var rise := dir*(1.64-i*.133)+Vector3.UP*(.91+.26*i)
		var elbow := fork+rise*.58-Vector3.UP*.21
		var crown := fork+rise
		_limb(fork,elbow,.12,.067,6)
		_limb(elbow,crown,.067,.023,5)
		var spur := elbow+dir.rotated(Vector3.UP,.72)*.89+Vector3.UP*.36
		_limb(elbow,spur,.058,.02,5)
		for end: Vector3 in [crown,spur]:
			var radius := Vector3(1.02,.86,.98)*rng.randf_range(.83,1.08)
			Boughs.cluster(st,end,radius,Color("#1d342d"),Color("#4e5d45"),rng.randf()*TAU,13,2)
			for j in 3:
				var normal := (_dir(j*TURN+float(i))+Vector3.UP*rng.randf_range(-.12,.75)).normalized()
				var center := end+normal*radius*rng.randf_range(.87,1.17)
				var u := normal.cross(Vector3.UP).normalized()
				var v := normal.cross(u)
				var tint := Color("#c07086").lerp(Color("#fdcbd2"),rng.randf())
				var size := rng.randf_range(.056,.106)
				for k in 5:
					var ray := u*cos(k*TAU/5.)+v*sin(k*TAU/5.)
					var point := center+ray*size+normal*.052
					var tangent := normal.cross(ray)*size*.70
					var petal_normal := (normal-ray*.49).normalized()
					_point(center,normal,Color("#be894f"),FLOWER)
					_point(point+tangent,petal_normal,tint,FLOWER)
					_point(point-tangent,petal_normal,tint,FLOWER)
					_tri(point-tangent,point+ray*size*.32,point+tangent,normal,tint.lightened(.09),FLOWER)


func _rock() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring: Array[Vector3] = []
	for level in 4:
		var radius: float = [.81,.93,.75,.43][level]
		var height: float = [-1.0,.11,.43,.60][level]
		for i in 8:
			var p := _dir(i*TAU/8.+rng.randf_range(-.13,.12))*radius*rng.randf_range(.81,1.13)
			p.y = height+rng.randf_range(-.098,.08)
			p.z *= .8
			ring.append(p)
	for level in 4:
		for i in 8:
			var a := ring[level*8+i]
			var b := ring[level*8+(i+1)%8]
			var c := ring[level*8+(i+1)%8+8] if level<3 else Vector3(.09,.63,-.03)
			var d := ring[level*8+i+8] if level<3 else Vector3(.09,.63,-.03)
			var n := (c-a).cross(b-a).normalized()
			_tri(a,b,c,n,Color("#706858"),BOULDER)
			if level<3: _tri(a,c,d,(d-a).cross(c-a).normalized(),Color("#726c60"),BOULDER)


func _fern() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var angle := i*TURN
		var dir := _dir(angle)
		var width := dir.cross(Vector3.UP)*rng.randf_range(.04,.10)
		var start := dir*.043-Vector3.UP*.115
		var length := rng.randf_range(.36,.76)
		var ridge := start+dir*length*.51+Vector3.UP*rng.randf_range(.34,.65)
		var tip := start+dir*length+Vector3.UP*rng.randf_range(.26,.51)
		var col := Color("#384e30").lerp(Color("#647541"),rng.randf())
		for j: float in [-1.,1.]:
			var p := ridge+width*j-Vector3.UP*.057
			var normal := (dir*.44+Vector3.UP*.66+width*j*4.).normalized()
			_tri(start,p,ridge,normal,col.darkened(.24),FERN)
			_tri(p,ridge,tip,normal,col,FERN)
