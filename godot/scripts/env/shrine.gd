extends Node3D

const MeshUpload = preload("res://scripts/mobile/mesh_upload.gd")
## Hakurei Shrine, procedural summer model. All dimensions are in metres.
## +Z faces down the approach. The worship hall entrance is at the origin.

# Between the two stone lanterns on the east side of the approach.
const DRUM := Vector3(3.1, 1.15, 16.2)
var bell_point := Vector3(0, 1.63, 1.9)
var offer_point := Vector3(0, 0.94, 2.93)
var bell_pivot := Node3D.new()
var coin := Node3D.new()
var bell_tween: Tween
var coin_tween: Tween
var parts: Dictionary = {}
var shapes: Dictionary = {}
var materials: Dictionary = {}
var rng := RandomNumberGenerator.new()

const Grounds := preload("res://scripts/env/shrine_grounds.gd")
const Approach := preload("res://scripts/env/shrine_approach.gd")

const PAINT := Color("#903b2d")
const RED := Color("#aa4631")
const LACQUER := Color("#542f29")
const WOOD := Color("#815c46")
const CEDAR := Color("#a27652")
const DARKWOOD := Color("#55423b")
const BARK := Color("#5a453a")
const PLASTER := Color("#dbd3b9")
const WHITE := Color("#f3ebcf")
const ROOF := Color("#3d4c50")
const SLATE := Color("#4a5a5e")
const INK := Color("#303a3e")
const MOSS := Color("#737f67")
const GRANITE := Color("#95988c")
const STONE := Color("#7e847b")
const GOLD := Color("#b09358")
const STRAW := Color("#bba273")

func _ready() -> void:
	rng.seed = 121512
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	shapes["box"] = cube
	var column := CylinderMesh.new()
	column.top_radius = 0.5
	column.bottom_radius = 0.5
	column.height = 1
	column.radial_segments = 10
	column.rings = 0
	shapes["rod"] = column
	var orb := SphereMesh.new()
	orb.radius = 0.5
	orb.height = 1.0
	orb.radial_segments = 12
	orb.rings = 6
	shapes["orb"] = orb
	_stone_shapes()
	_garden_shapes()
	_prepare_materials()
	add_child(bell_pivot)
	bell_pivot.position = Vector3(0,3.59,1.9)
	add_child(coin)
	_hall()
	_roof()
	_portico()
	_bell_and_box()
	_path()
	_lower_landing()
	_torii()
	_lanterns()
	_kagura_drum()
	_fence()
	_courtyard_garden()
	Grounds.new().build(self)
	preload("res://scripts/env/shrine_grove.gd").new().build(self)
	_flush()
	_contact_shadows()
	coin.hide()

func _prepare_materials() -> void:
	var grain := preload("res://shrine_timber.webp")
	var granite := preload("res://shrine_granite.webp")
	var ceramic := preload("res://shrine_clay.webp")
	for i in [0,1,2,3,4,5,6,7,8]:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/shrine_surfaces.gdshader")
		mat.set_shader_parameter("surface",i)
		mat.set_shader_parameter("patina",granite if i==2 else ceramic if i==3 else grain)
		materials[i] = mat
	set_notify_transform(true)
	_sync_material_frame()

func _sync_material_frame() -> void:
	var frame := global_transform.affine_inverse()
	for mat in materials.values():
		mat.set_shader_parameter("world_to_shrine",frame)

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and is_inside_tree() and not materials.is_empty():
		_sync_material_frame()

func _put(shape: String, xform: Transform3D, tint: Color, surface: int = 0, parent: Node3D = null) -> void:
	var target := self if parent == null else parent
	if surface == 4 and tint == GOLD:
		surface = 6
	var key := str(target.get_instance_id()) + shape + str(surface)
	if not parts.has(key):
		parts[key] = {"node":target, "mesh":shapes[shape], "surface":surface, "t":[], "c":[]}
	parts[key].t.append(xform)
	parts[key].c.append(tint)

func _box(p: Vector3, size: Vector3, col: Color, surf: int=0, spin: float=0.0, target: Node3D=null) -> void:
	_put("stone_block" if surf==2 else "box", Transform3D(Basis(Vector3.UP,spin).scaled_local(size),p),col,7 if col==PLASTER else surf,target)

func _orb(p: Vector3, size: Vector3, col: Color, surf: int=0, target: Node3D=null) -> void:
	_put("orb",Transform3D(Basis.from_scale(size),p),col,surf,target)

func _column(p: Vector3, diam: float, height: float, col: Color, surf: int=0, target: Node3D=null) -> void:
	_put("rod",Transform3D(Basis.from_scale(Vector3(diam,height,diam)),p),col,surf,target)

func _bar(a: Vector3, b: Vector3, width: float, depth: float, col: Color, surf: int=0, round_bar: bool=false, target: Node3D=null) -> void:
	var direction := (b-a).normalized()
	var side := Vector3.RIGHT
	if absf(side.dot(direction)) > .94:
		side = Vector3.FORWARD
	side = (side-direction*side.dot(direction)).normalized()
	var frame := Basis(side,direction,side.cross(direction))
	frame = frame.scaled_local(Vector3(width,a.distance_to(b),depth))
	_put("rod" if round_bar else "box", Transform3D(frame,(a+b)*.5),col,surf,target)

func _flush() -> void:
	for layer in parts.values():
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = layer.mesh
		batch.instance_count = layer.t.size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,layer.t[i])
			batch.set_instance_color(i,layer.c[i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		node.material_override = materials[layer.surface]
		layer.node.add_child(node)
	parts.clear()

func _hall() -> void:
	# Granite foundation, raised timber veranda, planked gallery and doors.
	_box(Vector3(0,.09,-3.54), Vector3(10.7,.18,9.1), STONE,2)
	for x in [-4.65,-2.34,0,2.34,4.65]:
		for z in [-7.2,-3.55,.74]:
			_column(Vector3(x,.21,z),.43,.35,GRANITE,2)
			_box(Vector3(x,.43,z),Vector3(.25,.43,.25),DARKWOOD)
	_box(Vector3(0,.59,-3.25),Vector3(10.65,.28,9.05),DARKWOOD)
	for i in 35:
		var z := 1.18-i*.258
		_box(Vector3(0,.76,z),Vector3(10.7,.12,.246),CEDAR.darkened(rng.randf_range(.035,.14)))
	_box(Vector3(0,2.10,-3.73),Vector3(8.72,2.56,7.45),PLASTER,4)
	for x in [-4.4,4.4]:
		for z in [-7.41,-4.95,-2.48,-.03]:
			_box(Vector3(x,2.21,z),Vector3(.24,2.8,.25),PAINT,1)
		for y in [1.02,1.65,3.09,3.42]:
			_box(Vector3(x,y,-3.73),Vector3(.19,.14,7.64),WOOD)
		for z in [-6.15,-3.68,-1.25]:
			for i in 10:
				_box(Vector3(x,2.35,z-.89+i*.195),Vector3(.11,1.29,.065),WOOD)
	for x in [-4.39,-2.92,-1.46,0,1.46,2.92,4.39]:
		_box(Vector3(x,2.24,.075),Vector3(.17,2.82,.21),DARKWOOD)
	for x in [-3.65,-2.18,-.73,.73,2.18,3.65]:
		_box(Vector3(x,1.39,.115),Vector3(1.24,1.04,.13),WOOD)
		for j in 6:
			_box(Vector3(x-.52+j*.207,2.50,.16),Vector3(.049,1.07,.075),DARKWOOD)
		for y in [1.91,2.18,2.50,2.80,3.055]:
			_box(Vector3(x,y,.16),Vector3(1.29,.059,.085),WOOD)
	for y in [.89,1.88,3.17,3.48]:
		_box(Vector3(0,y,.16),Vector3(9.02,.14,.2),DARKWOOD)
	# Individual lower door leaves and aged brass boss plates catch the side light.
	for bay in [-3.65,-2.18,-.73,.73,2.18,3.65]:
		for j in 5:
			_box(Vector3(bay-.505+j*.252,1.384,.190),Vector3(.241,.845,.024),WOOD.darkened(.03*(j%3)))
		for y in [1.014,1.79]:
			_box(Vector3(bay,y,.219),Vector3(1.17,.052,.032),DARKWOOD)
		_orb(Vector3(bay+.45,1.58,.227),Vector3(.066,.066,.030),GOLD,4)
	# Side balustrades, painted rails, bracket complexes below the eaves.
	for x in [-5.21,5.21]:
		for z in [-7.28,-4.52,-1.76,.99]:
			_box(Vector3(x,1.16,z),Vector3(.15,.84,.15),RED,1)
			_box(Vector3(x,1.63,z),Vector3(.21,.09,.21),DARKWOOD)
		for y in [1.04,1.31,1.47]:
			_box(Vector3(x,y,-3.15),Vector3(.1,.085,8.41),RED,1)
	for sd in [-1,1]:
		var x1: float = sd*3.84
		for y in [1.04,1.31,1.47]:
			_box(Vector3(x1,y,1.0),Vector3(2.73,.085,.10),RED,1)
		_box(Vector3(sd*2.48,1.16,1.0),Vector3(.15,.84,.15),RED,1)
	for n in 4:
		var h := .192*(4-n)
		_box(Vector3(0,h*.5,1.4+n*.34),Vector3(4.38,h,.36),CEDAR)
	for sx in [-4.52,-2.36,0,2.36,4.52]:
		for sz in [.43,-7.55]:
			_box(Vector3(sx,3.50,sz),Vector3(.31,1.04,.35),PAINT,1)
			for j in 3:
				_box(Vector3(sx,3.54+j*.145,sz),Vector3(.48+j*.22,.13,.44+j*.29),RED if j%2==0 else DARKWOOD,1)
	_box(Vector3(0,3.8,-3.61),Vector3(10.08,.25,8.72),LACQUER,1)
	for i in 26:
		_box(Vector3(-5.31+i*.425,3.98,-3.52),Vector3(.105,.15,9.81),CEDAR)

func _roof_pos(s: float, t: float, back: int) -> Vector3:
	var width := lerpf(6.18,4.63,minf(t*2.3,1.))
	var rise := t*1.58+t*t*1.12
	var upsweep := pow(absf(s),5.0)*.42*pow(1.-t,1.3)
	return Vector3(s*width,4.09+rise+upsweep,-3.6+back*(1.-t)*5.27)

func _face(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,col: Color) -> void:
	if (b-a).cross(c-a).y > 0.:
		var temp := b
		b = d
		d = temp
	for p in [a,b,c,a,c,d]:
		st.set_color(col)
		st.add_vertex(p)

func _surface_finish(st: SurfaceTool, kind: int) -> void:
	st.generate_normals()
	st.index()
	var node := MeshInstance3D.new()
	node.mesh = MeshUpload.commit(st)
	node.material_override = materials[kind]
	add_child(node)

func _roof() -> void:
	# Kiln-fired pan and cover tiles share one baked mesh with two geometric LODs.
	var tiles := MeshInstance3D.new()
	tiles.mesh = preload("res://shrine_tiles.res")
	tiles.material_override = materials[3]
	tiles.visibility_range_end = 250.0
	add_child(tiles)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1,1]:
		for i in 28:
			var s0 := (i-14)/14.
			var s1 := (i-13)/14.
			for j in 8:
				var t0 := j/8.
				var t1 := (j+1)/8.
				var a := _roof_pos(s0,t0,side)
				var b := _roof_pos(s1,t0,side)
				var c := _roof_pos(s1,t1,side)
				var d := _roof_pos(s0,t1,side)
				_face(st,a,b,c,d,ROOF.lightened(rng.randf_range(0.,.048)))

			var e := _roof_pos(s0,0,side)
			var end := _roof_pos(s1,0,side)
			_bar(e,end,.16,.16,INK,3)
			_bar(e-Vector3.UP*.14,end-Vector3.UP*.14,.105,.105,CEDAR)
	# Hip roofs wrap the ends and meet the walls of the upper gable.
	for side in [-1,1]:
		for j in 4:
			var t0 := j/8.
			var t1 := (j+1)/8.
			for k in 16:
				var f0 := k/16.
				var f1 := (k+1)/16.
				var a := _roof_pos(side,t0,-1).lerp(_roof_pos(side,t0,1),f0)
				var b := _roof_pos(side,t0,-1).lerp(_roof_pos(side,t0,1),f1)
				var c := _roof_pos(side,t1,-1).lerp(_roof_pos(side,t1,1),f1)
				var d := _roof_pos(side,t1,-1).lerp(_roof_pos(side,t1,1),f0)
				_face(st,a,b,c,d,ROOF)
			if j == 0:
				_bar(_roof_pos(side,0,-1),_roof_pos(side,0,1),.16,.16,INK,3)
		for slope in [-1,1]:
			for j in 8:
				_bar(_roof_pos(side,j/8.,slope),_roof_pos(side,(j+1)/8.,slope),.13,.13,SLATE,3,true)
		# Keep the gable joinery below the barge tiles and behind their verge.
		var rebate := Vector3(-side*.23,-.07,0)
		var low1 := _roof_pos(side,.5,-1)+rebate
		var low2 := _roof_pos(side,.5,1)+rebate
		var peak := _roof_pos(side,1,1)+rebate
		_face(st,low1,low2,peak,low1+Vector3.UP*.002,PLASTER)
		_bar(low1,low2,.14,.14,LACQUER)
		_bar(peak,low1,.14,.14,CEDAR)
		_bar(peak,low2,.14,.14,CEDAR)
		_bar(peak,low1.lerp(low2,.5),.11,.11,CEDAR)
	_surface_finish(st,3)
	_box(Vector3(0,6.8,-3.60),Vector3(9.8,.26,.32),INK,3)
	_box(Vector3(0,6.99,-3.60),Vector3(9.94,.125,.31),SLATE,3)
	for side in [-1,1]:
		_orb(Vector3(side*4.96,6.89,-3.6),Vector3(.19,.40,.42),INK,3)
		_bar(Vector3(side*4.73,6.8,-3.6),Vector3(side*5.15,7.08,-3.6),.16,.19,SLATE,3)

func _portico() -> void:
	# Front-facing gable over the worshippers' bell.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sd in [-1,1]:
		for j in 7:
			var t0 := j/7.
			var t1 := (j+1)/7.
			var a := Vector3(sd*2.63*(1.-t0),3.88+t0*.57+t0*t0*.72,2.76)
			var b := Vector3(sd*2.63*(1.-t1),3.88+t1*.57+t1*t1*.72,2.76)
			var c := b-Vector3(0,0,3.49)
			var d := a-Vector3(0,0,3.49)
			_face(st,a,b,c,d,ROOF)
			_bar(a-.08*Vector3.UP,b-.08*Vector3.UP,.14,.14,CEDAR)
			_bar(a-.21*Vector3.UP,b-.21*Vector3.UP,.11,.11,LACQUER)
		_bar(Vector3(sd*2.22,3.69,2.57),Vector3(0,4.96,2.57),.13,.14,LACQUER)
	_surface_finish(st,3)
	_box(Vector3(0,3.74,2.55),Vector3(4.59,.22,.25),LACQUER)
	_box(Vector3(0,3.91,2.55),Vector3(4.43,.11,.24),CEDAR)
	# Overlapping half-round ridge caps finish in a stamped round eave tile.
	_box(Vector3(0,5.145,1.015),Vector3(.205,.10,3.56),INK,3)
	for k in 12:
		var z0 := -.79+k*.304
		_bar(Vector3(0,5.205,z0),Vector3(0,5.205,z0+.319),.182,.182,SLATE.darkened((k%3)*.027),3,true)
	_bar(Vector3(0,5.205,2.793),Vector3(0,5.205,2.872),.217,.217,ROOF,3,true)
	_bar(Vector3(0,5.205,2.870),Vector3(0,5.205,2.881),.163,.163,SLATE,3,true)
	for i in 5:
		var angle := TAU*i/5.
		_orb(Vector3(cos(angle)*.038,5.205+sin(angle)*.038,2.887),Vector3(.044,.044,.018),ROOF,3)
	_box(Vector3(0,4.38,2.55),Vector3(.15,1.03,.17),DARKWOOD)
	for x in [-2.13,2.13]:
		_column(Vector3(x,.17,2.24),.39,.33,GRANITE,2)
		_column(Vector3(x,2.04,2.24),.247,3.44,PAINT,1)
		for j in 3:
			_box(Vector3(x,3.41+j*.13,2.24),Vector3(.35+j*.17,.12,.35+j*.14),CEDAR if j==1 else PAINT,1)
	_portico_carving()
	# Woven shimenawa and four folded paper streamers.
	for j in 24:
		var a := -2.05+j*(4.1/24.)
		var b := -2.05+(j+1)*(4.1/24.)
		_bar(Vector3(a,3.56-.28*(1.-pow(a/2.05,2)),2.32),Vector3(b,3.56-.28*(1.-pow(b/2.05,2)),2.32),.11,.11,STRAW.darkened(.09*(j%2)),0,true)
	for x in [-1.46,-.72,.72,1.46]:
		var y := 3.56-.28*(1.-pow(x/2.05,2))
		_shide(Vector3(x,y,2.32),.85)

# Coordinates are local to the front elevation. Carved shoulders and the hanging
# pendant have a solid edge, so they read in silhouette from either side.
func _carve(st: SurfaceTool, outline: PackedVector2Array, offset: Vector3, tone: Color, depth: float) -> void:
	var triangles := Geometry2D.triangulate_polygon(outline)
	if triangles.is_empty():
		return
	for i in range(0,triangles.size(),3):
		var a := offset+Vector3(outline[triangles[i]].x,outline[triangles[i]].y,0)
		var b := offset+Vector3(outline[triangles[i+1]].x,outline[triangles[i+1]].y,0)
		var c := offset+Vector3(outline[triangles[i+2]].x,outline[triangles[i+2]].y,0)
		_surface_triangle(st,a,b,c,Vector3.BACK,tone)
		_surface_triangle(st,a+Vector3.FORWARD*depth,b+Vector3.FORWARD*depth,c+Vector3.FORWARD*depth,Vector3.FORWARD,tone)
	var clockwise := Geometry2D.is_polygon_clockwise(outline)
	for i in outline.size():
		var p := outline[i]
		var q := outline[(i+1)%outline.size()]
		var a := offset+Vector3(p.x,p.y,0)
		var b := offset+Vector3(q.x,q.y,0)
		var dir := (q-p).normalized()
		var outward := Vector3(dir.y,-dir.x,0)*(-1. if clockwise else 1.)
		var edge := tone.darkened(.14)
		_surface_triangle(st,a,b,a+Vector3.FORWARD*depth,outward,edge)
		_surface_triangle(st,b,b+Vector3.FORWARD*depth,a+Vector3.FORWARD*depth,outward,edge)

func _portico_carving() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	# The kaerumata has pierced spaces between its supporting scrolls. Two
	# Bezier channels follow the fibres from the beam to the crown.
	var curves := [
		[Vector2(.0,.015),Vector2(.09,.075),Vector2(.17,.07),Vector2(.25,.15)],
		[Vector2(.25,.15),Vector2(.56,.50),Vector2(.78,.36),Vector2(1.06,.23)],
		[Vector2(1.06,.23),Vector2(1.24,.15),Vector2(1.46,.13),Vector2(1.57,.16)],
		[Vector2(1.57,.16),Vector2(1.44,.034),Vector2(1.27,.022),Vector2(1.12,.051)],
		[Vector2(1.12,.051),Vector2(1.14,.09),Vector2(1.22,.135),Vector2(1.13,.143)],
		[Vector2(1.13,.143),Vector2(.91,.142),Vector2(.87,.32),Vector2(.61,.275)],
		[Vector2(.61,.275),Vector2(.43,.23),Vector2(.34,.08),Vector2(.41,.075)],
		[Vector2(.41,.075),Vector2(.49,.065),Vector2(.51,.15),Vector2(.475,.17)],
		[Vector2(.475,.17),Vector2(.63,.19),Vector2(.62,-.005),Vector2(.45,0.)],
		[Vector2(.45,0.),Vector2(.24,-.006),Vector2(.08,.0),Vector2(.0,.015)]]
	for side in [-1,1]:
		var outline := PackedVector2Array()
		for curve in curves:
			var p0:Vector2 = curve[0]
			for k in 6:
				var point := p0.bezier_interpolate(curve[1],curve[2],curve[3],k/6.)
				outline.append(Vector2(side*point.x,point.y))
		_carve(st,outline,Vector3(0,3.971,2.684),CEDAR.lightened(.07),.102)
	var pendant := PackedVector2Array([
		Vector2(-.21,0),Vector2(.21,0),Vector2(.19,-.07),Vector2(.095,-.12),
		Vector2(.13,-.16),Vector2(.086,-.212),Vector2(.035,-.226),Vector2(0,-.286),
		Vector2(-.035,-.226),Vector2(-.086,-.212),Vector2(-.13,-.16),Vector2(-.095,-.12),Vector2(-.19,-.07)])
	_carve(st,pendant,Vector3(0,5.125,2.859),CEDAR,.085)
	_surface_finish(st,0)
	_orb(Vector3(0,5.027,2.865),Vector3(.093,.093,.025),GOLD,4)

func _shide(p: Vector3, size: float) -> void:
	for i in 4:
		var a := p+Vector3((i%2)*.105,-i*.115,0)*size
		var b := p+Vector3(((i+1)%2)*.105,-(i+1)*.115,.02)*size
		_bar(a,b,.10*size,.018*size,WHITE,4)

func _bell_and_box() -> void:
	# Bell, braided suzuo and tassel share one pivot for physical swing.
	_orb(Vector3(0,-.14,0),Vector3(.38,.34,.38),GOLD,4,bell_pivot)
	_column(Vector3(0,-.26,0),.35,.059,DARKWOOD,4,bell_pivot)
	for strand in 3:
		for j in 34:
			var a := j*.49+strand*TAU/3.
			var b := (j+1)*.49+strand*TAU/3.
			var start := Vector3(cos(a)*.037,-.27-j*.059,sin(a)*.037)
			var end := Vector3(cos(b)*.037,-.27-(j+1)*.059,sin(b)*.037)
			_bar(start,end,.065,.065,WHITE if strand>0 else RED,0,true,bell_pivot)
	_column(Vector3(0,-2.33,0),.13,.14,GOLD,4,bell_pivot)
	for i in 11:
		var theta := i*TAU/11.
		_bar(Vector3(cos(theta)*.036,-2.39,sin(theta)*.036),Vector3(cos(theta)*.079,-2.61,sin(theta)*.079),.041,.041,STRAW,0,true,bell_pivot)
	# Open slatted offertory chest stands independently from the veranda.
	var z := 2.58
	for x in [-.78,.78]:
		for f in [-.30,.30]:
			_box(Vector3(x,.29,z+f),Vector3(.15,.58,.15),DARKWOOD)
	_box(Vector3(0,.46,z),Vector3(1.9,.17,.88),DARKWOOD)
	_box(Vector3(0,.65,z),Vector3(1.81,.45,.78),WOOD)
	_box(Vector3(0,.898,z),Vector3(1.85,.04,.80),LACQUER)
	for x in [-.93,.93]:
		_box(Vector3(x,.93,z),Vector3(.10,.13,.91),CEDAR)
	for s in [-1,1]:
		_box(Vector3(0,.92,z+s*.422),Vector3(1.94,.15,.105),CEDAR)
	for i in 15:
		_box(Vector3(-.82+i*.116,.953,z),Vector3(.044,.094,.77),CEDAR)
	for face_side in [-1,1]:
		for j in 8:
			_box(Vector3(-.767+j*.219,.668,z+face_side*.400),Vector3(.208,.375,.030),WOOD.darkened(.025*(j%3)))
		for y in [.51,.805]:
			_box(Vector3(0,y,z+face_side*.419),Vector3(1.83,.053,.031),DARKWOOD)
	# Stylised gilded front crest, fine cedar runners and metal trim.
	for i in [-1,1]:
		_box(Vector3(i*.77,.65,z+.411),Vector3(.062,.43,.033),GOLD,4)
	_orb(Vector3(0,.67,z+.41),Vector3(.19,.19,.043),GOLD,4)
	_box(Vector3(0,.67,z+.434),Vector3(.085,.085,.014),WOOD)
	_coin_mesh()

func _coin_mesh() -> void:
	_column(Vector3.ZERO,.095,.017,GOLD,4,coin)
	_column(Vector3(0,.009,0),.071,.004,STRAW,4,coin)
	_box(Vector3(0,.012,0),Vector3(.023,.003,.023),DARKWOOD,4,0,coin)

func _path() -> void:
	# Alternating hand-hewn stones in a cool, recessed mortar bed.
	_box(Vector3(0,.010,16.28),Vector3(3.89,.070,27.31),Color("#51594d"),2)
	for row in 44:
		var z := 3.06+row*.615
		var widths := [1.10,1.55,1.16] if row%2==0 else [1.57,1.06,1.18]
		var x := -1.91
		for w in widths:
			var val := rng.randf_range(.04,.205)
			var transform := Transform3D(Basis(Vector3.UP,rng.randf_range(-.008,.008)).scaled_local(Vector3(w-.021,.102,.603)),Vector3(x+w*.5,.044,z))
			var stone := GRANITE.lerp(Color("#738578"),rng.randf_range(.04,.32)).darkened(val*.55)
			_put("paver"+str(rng.randi_range(0,5)),transform,stone,2)
			x += w
		for side in [-1,1]:
			_box(Vector3(side*2.006,.071,z),Vector3(.153,.14,.595),STONE.darkened(rng.randf_range(.02,.10)),2)
	for row in 60:
		var z := 30.+row*.4
		var y := -.16*row
		for k in 3:
			var transform := Transform3D(Basis.from_scale(Vector3(1.614,.275,.408)),Vector3(-1.61+k*1.61,y-.078,z))
			_put("paver"+str(rng.randi_range(0,5)),transform,GRANITE.darkened(rng.randf_range(.045,.16)),2)
		for sd in [-1,1]:
			_box(Vector3(sd*2.52,y+.018,z),Vector3(.255,.415,.41),STONE.darkened(rng.randf_range(.035,.18)),2)
	for sd in [-1,1]:
		for j in 12:
			var z := 30.+j*2.
			var y := -(z-30.)*.4
			_box(Vector3(sd*2.65,y+.28,z),Vector3(.30,.9,.32),GRANITE,2)
			_box(Vector3(sd*2.65,y+.77,z),Vector3(.37,.12,.39),STONE,2)
			_bar(Vector3(sd*2.65,y+.54,z),Vector3(sd*2.65,y-.26,z+2.),.13,.13,GRANITE,2)
	# Gravel field bordering the approach. Grouped high-contrast individual pebbles.
	for j in 280:
		var x := rng.randf_range(2.11,6.14)*(-1 if j%2==1 else 1)
		var z := rng.randf_range(3.3,29.5)
		var sz := rng.randf_range(.035,.095)
		_orb(Vector3(x,.016,z),Vector3(sz,.047,sz*.77),MOSS.lerp(GRANITE,rng.randf()),2)

func _lower_landing() -> void:
	# Low hand-set stones that meet the original bottom step, narrow toward
	# the existing dirt route, and dissolve into its fine-gravel shoulder.
	# No change to the sixty existing stair rows or the path above them.
	for row in 6:
		var z := 54.075+float(row)*.58
		var width := lerpf(4.62,2.66,float(row)/5.)
		var start := -width*.5
		var y := Approach.stone_height(z)-.044
		var sizes := [width*.35,width*.30,width*.35] if row%2==0 else [width*.26,width*.44,width*.30]
		for col in 3:
			var w: float = sizes[col]
			var dither := sin(float(5*row+19*col)*2.19)*.025
			var at := Vector3(start+w*.5,y+dither*.45,z+dither)
			var mat := GRANITE.lerp(MOSS,.22+float((row+col)%4)*.11)
			if row<4 or col!=(row%2)*2:
				var frame := Basis(Vector3.UP,dither*.9).scaled_local(Vector3(w-.044,.122,.565-dither))
				_put("paver"+str((2*row+col)%5),Transform3D(frame,at),mat,2)
			start+=w

func _torii() -> void:
	var z := 25.
	for sd in [-1,1]:
		var x: float = sd*2.61
		_column(Vector3(x,.103,z),.85,.205,STONE,2)
		_column(Vector3(x,.29,z),.625,.25,INK,3)
		_bar(Vector3(x,.36,z),Vector3(sd*2.42,5.67,z),.395,.395,RED,1,true)
		_column(Vector3(x,.47,z),.49,.21,LACQUER,1)
		_box(Vector3(sd*2.43,5.4,z),Vector3(.58,.20,.57),LACQUER,1)
		_bar(Vector3(sd*2.28,4.48,z),Vector3(sd*2.66,4.57,z),.10,.10,DARKWOOD)
	_box(Vector3(0,4.48,z),Vector3(6.87,.26,.30),RED,1)
	_box(Vector3(0,4.98,z),Vector3(.36,.83,.25),RED,1)
	_box(Vector3(0,4.98,z+.18),Vector3(.49,.72,.13),DARKWOOD)
	_box(Vector3(0,4.98,z+.252),Vector3(.407,.63,.024),GOLD,4)
	_box(Vector3(0,4.98,z+.272),Vector3(.334,.55,.024),LACQUER,1)
	var plaque := MeshInstance3D.new()
	var panel := QuadMesh.new()
	panel.size = Vector2(.132,.506)
	var lettering := StandardMaterial3D.new()
	lettering.albedo_texture = preload("res://shrine_plaque.png")
	lettering.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	lettering.alpha_scissor_threshold = .34
	lettering.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	lettering.cull_mode = BaseMaterial3D.CULL_DISABLED
	plaque.mesh = panel
	plaque.material_override = lettering
	plaque.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plaque.position = Vector3(0,4.98,z+.286)
	add_child(plaque)
	for j in 26:
		var x0 := -4.01+j*(8.02/26.)
		var x1 := -4.01+(j+1)*(8.02/26.)
		var y0 := 5.59+.33*pow(absf(x0)/4.01,3.7)
		var y1 := 5.59+.33*pow(absf(x1)/4.01,3.7)
		# Section faces preserve the kasagi's distinctive curved profile.
		_bar(Vector3(x0,y0,z),Vector3(x1,y1,z),.45,.23,RED,1)
		_bar(Vector3(x0,y0+.20,z),Vector3(x1,y1+.20,z),.60,.19,INK,3)
	for j in 26:
		var x0 := -2.39+j*4.78/26.
		var x1 := -2.39+(j+1)*4.78/26.
		var y0 := 4.30-.47*(1.-pow(x0/2.39,2))
		var y1 := 4.30-.47*(1.-pow(x1/2.39,2))
		_bar(Vector3(x0,y0,z+.08),Vector3(x1,y1,z+.08),.075,.075,STRAW.darkened((j%2)*.08),0,true)
	for x in [-1.68,-.55,.55,1.68]:
		_shide(Vector3(x,4.30-.47*(1.-pow(x/2.39,2)),z+.08),.82)

func _kagura_drum() -> void:
	# Lacquer drum, hide rims and studs use the existing shrine material batches.
	var p := DRUM
	for side in [-1., 1.]:
		var foot := p + Vector3(side * .47,-1.09,0)
		_box(foot, Vector3(.19,.18,1.14), DARKWOOD)
		for z in [-.38,.38]:
			_bar(foot+Vector3(0,0,z),foot+Vector3(0,1.13,-z*.53),.095,.10,RED)
	_box(p+Vector3(0,-.86,0),Vector3(1.08,.12,.15),GOLD)
	_orb(p,Vector3(1.42,1.42,1.04),LACQUER)
	_bar(p-Vector3.BACK*.39,p+Vector3.BACK*.39,1.24,1.24,RED,0,true)
	for side in [-1.,1.]:
		var axis: Vector3 = Vector3.BACK * side
		var face := p + axis * .48
		_bar(p+axis*.36,face,1.36,1.36,DARKWOOD,0,true)
		_bar(face,face+axis*.048,1.21,1.21,STRAW,7,true)
		_bar(face+axis*.049,face+axis*.058,.29,.29,RED,0,true)
		for i in 18:
			var a := i*TAU/18.
			_orb(face+Vector3(cos(a),sin(a),0)*.64+axis*.016,Vector3.ONE*.052,GOLD)
	for side in [-1.,1.]:
		_bar(p+Vector3(.46*side,-.89,.48),p+Vector3(-.26*side,-.56,.61),.05,.05,CEDAR,0,true)
	var sign := Label3D.new()
	sign.name = "KaguraTitle"
	sign.text = "神乐之夜"
	sign.font = preload("res://scripts/rhythm/Kagura.otf")
	sign.font_size = 56
	sign.outline_size = 12
	sign.pixel_size = .008
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.modulate = Color("#ffe5aa")
	sign.outline_modulate = Color("#39202a")
	sign.position = p + Vector3.UP * 1.32
	sign.visibility_range_end = 56.
	add_child(sign)

func _lanterns() -> void:
	for sd in [-1,1]:
		for z in [5.6,12.4,19.9,29.0]:
			var x: float = sd*2.97
			_box(Vector3(x,.07,z),Vector3(.84,.14,.84),STONE,2)
			_box(Vector3(x,.19,z),Vector3(.65,.12,.65),GRANITE,2)
			_column(Vector3(x,.31,z),.56,.16,STONE,2)
			_column(Vector3(x,.72,z),.30,.74,GRANITE,2)
			_column(Vector3(x,.77,z),.37,.09,STONE,2)
			_column(Vector3(x,1.07,z),.46,.12,STONE,2)
			_box(Vector3(x,1.18,z),Vector3(.61,.14,.61),GRANITE,2)
			for dx in [-.207,.207]:
				for dz in [-.207,.207]:
					_box(Vector3(x+dx,1.42,z+dz),Vector3(.080,.39,.08),STONE,2)
			# The small oil chamber has an aged lattice grille and a flared stone canopy.
			_column(Vector3(x,1.31,z),.19,.071,INK,3)
			_orb(Vector3(x,1.39,z),Vector3(.084,.165,.084),GOLD,4)
			for j in 3:
				_box(Vector3(x-.119+j*.119,1.43,z+.213),Vector3(.019,.295,.031),DARKWOOD,0)
			_box(Vector3(x,1.46,z+.214),Vector3(.385,.024,.032),DARKWOOD,0)
			_put("canopy_stone",Transform3D(Basis.from_scale(Vector3(.89,.31,.89)),Vector3(x,1.78,z)),MOSS.lerp(STONE,.65),2)
			_column(Vector3(x,1.95,z),.199,.075,STONE,2)
			_put("lotus_finial",Transform3D(Basis.from_scale(Vector3(.252,.31,.252)),Vector3(x,2.095,z)),GRANITE,2)

func _fence() -> void:
	for sd in [-1,1]:
		var x: float = sd*8.9
		for j in 13:
			var z := -10.+j*2.42
			_box(Vector3(x,.55,z),Vector3(.15,1.1,.16),CEDAR)
			_box(Vector3(x,1.14,z),Vector3(.20,.09,.21),DARKWOOD)
			if j<12 and j not in [8,9]:
				for y in [.40,.78]:
					_box(Vector3(x,y,z+1.21),Vector3(.105,.11,2.42),WOOD)
				for k in 5:
					_box(Vector3(x,.535,z+.32+k*.43),Vector3(.095,.68,.074),WOOD)
	# A small rack for visitors' wooden ema beside the courtyard.
	var p := Vector3(-6.0,0,6.2)
	for dx in [-1.05,1.05]:
		_box(p+Vector3(dx,.98,0),Vector3(.13,1.96,.16),WOOD)
	_box(p+Vector3(0,2.00,0),Vector3(2.64,.16,.76),DARKWOOD)
	_box(p+Vector3(0,2.10,0),Vector3(2.71,.10,.80),SLATE,3)
	for row in 2:
		_bar(p+Vector3(-1.0,1.65-row*.43,.02),p+Vector3(1.,1.65-row*.43,.02),.027,.027,STRAW,0,true)
		for j in 7:
			var dx := -.82+j*.273
			var dy := 1.64-row*.43
			_bar(p+Vector3(dx,dy,.02),p+Vector3(dx+.017,dy-.095,.039),.015,.015,RED,1,true)
			_box(p+Vector3(dx+.02,dy-.183,.043),Vector3(.208,.148,.036),CEDAR.lightened(rng.randf_range(.03,.21)),0,rng.randf_range(-.09,.09))

func ring() -> void:
	if bell_tween and bell_tween.is_valid():
		bell_tween.kill()
	bell_tween = create_tween()
	for angle in [17.,-12.5,9.,-6.,3.8,-1.9,0.]:
		bell_tween.tween_property(bell_pivot,"rotation:z",deg_to_rad(angle),.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _coin_arc(t: float) -> void:
	coin.position = Vector3(.20*(1.-t),lerpf(1.43,.86,t)+sin(t*PI)*.73,lerpf(3.91,2.60,t))
	coin.rotation = Vector3(t*TAU*1.7,t*1.23,t*TAU*.6)

func offer() -> void:
	if coin_tween and coin_tween.is_valid():
		coin_tween.kill()
	_coin_arc(0.)
	coin.show()
	coin_tween = create_tween()
	coin_tween.tween_method(_coin_arc,0.,1.,.8)
	coin_tween.tween_callback(coin.hide)

func contains_floor(x: float, z: float) -> bool:
	return (absf(x)<7.0 and z>-9.0 and z<55.0) or Grounds.has_floor(Vector2(x,z))

func ground_height(x: float, z: float) -> float:
	if Grounds.has_floor(Vector2(x,z)):
		return Grounds.floor_height(Vector2(x,z))
	if z >= 29.8:
		if absf(x)<2.44 and z<53.8:
			return -.16*floor((z-29.8)/.4)+.054
		return -minf(maxf(z-30.,0.)*.4,9.6)
	if absf(x)<2.2 and z>=1.23 and z<=2.59:
		return .192*(4.-floor((z-1.23)/.34))
	if absf(x)<5.32 and z>=-7.73 and z<1.24:
		return .82
	if absf(x)<2.08 and z>=2.75:
		return .09
	return 0.

func _surface_triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, outward: Vector3, col: Color) -> void:
	if (b-a).cross(c-a).dot(outward)>0.:
		var temp := b
		b = c
		c = temp
	for v in [a,b,c]:
		st.set_color(col)
		st.add_vertex(v)

func _ring_mesh(outline: PackedVector2Array, profile: Array, crown: bool=false) -> ArrayMesh:
	# Profiled rims catch the sun on real geometry. The bevel stays visible in silhouette.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var n := outline.size()
	for j in profile.size()-1:
		for i in n:
			var a2 := outline[i]
			var b2 := outline[(i+1)%n]
			var a := Vector3(a2.x*profile[j].x,profile[j].y,a2.y*profile[j].x)
			var b := Vector3(b2.x*profile[j].x,profile[j].y,b2.y*profile[j].x)
			var c := Vector3(b2.x*profile[j+1].x,profile[j+1].y,b2.y*profile[j+1].x)
			var d := Vector3(a2.x*profile[j+1].x,profile[j+1].y,a2.y*profile[j+1].x)
			var outward := Vector3(a.x+b.x,0,a.z+b.z).normalized()
			var tone := Color.WHITE.darkened(.032 if j==0 else 0.)
			_surface_triangle(st,a,b,c,outward,tone)
			_surface_triangle(st,a,c,d,outward,tone)
	var last: Vector2 = profile.back()
	for i in n:
		var a2 := outline[i]*last.x
		var b2 := outline[(i+1)%n]*last.x
		var center_top := Vector3(0,last.y+(.017 if crown else 0.),0)
		_surface_triangle(st,center_top,Vector3(a2.x,last.y,a2.y),Vector3(b2.x,last.y,b2.y),Vector3.UP,Color.WHITE)
		var ba := outline[i]*float(profile[0].x)
		var bb := outline[(i+1)%n]*float(profile[0].x)
		_surface_triangle(st,Vector3(0,profile[0].y,0),Vector3(ba.x,profile[0].y,ba.y),Vector3(bb.x,profile[0].y,bb.y),Vector3.DOWN,Color.WHITE)
	st.generate_normals()
	st.index()
	return MeshUpload.commit(st)

func _chipped_outline(chip: float) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for corner in [Vector2(-.5,-.5),Vector2(.5,-.5),Vector2(.5,.5),Vector2(-.5,.5)]:
		var chx := chip*rng.randf_range(.34,1.55)
		var chz := chip*rng.randf_range(.45,1.34)
		var a: Vector2 = Vector2(corner.x*(1.-chx*2.),corner.y)
		var b: Vector2 = Vector2(corner.x,corner.y*(1.-chz*2.))
		if corner.x*corner.y>0:
			outline.append(b)
			outline.append(a)
		else:
			outline.append(a)
			outline.append(b)
	return outline

func _stone_shapes() -> void:
	shapes["stone_block"] = _ring_mesh(_chipped_outline(.051),[
		Vector2(.935,-.5),Vector2(1.,-.43),Vector2(.992,.387),Vector2(.924,.5)])
	for i in 6:
		shapes["paver"+str(i)] = _ring_mesh(_chipped_outline(.055+rng.randf()*.088),[
			Vector2(.94,-.5),Vector2(1.,-.38),Vector2(.984,.28),Vector2(.928,.47)],true)
	shapes["canopy_stone"] = _ring_mesh(_chipped_outline(.078),[
		Vector2(.73,-.5),Vector2(1.,-.30),Vector2(1.,-.20),Vector2(.80,-.10),
		Vector2(.56,.14),Vector2(.34,.43),Vector2(.29,.50)])
	var balanced := PackedVector2Array()
	for i in 12:
		var angle := i*TAU/12.
		balanced.append(Vector2(cos(angle),sin(angle))*.5)
	shapes["lotus_finial"] = _ring_mesh(balanced,[
		Vector2(.59,-.5),Vector2(.94,-.39),Vector2(1.,-.18),
		Vector2(.85,.04),Vector2(.53,.25),Vector2(.18,.40),Vector2(.045,.50)])

func _garden_shapes() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in 18:
		var phi := i*2.39996+rng.randf_range(-.18,.18)
		var out := Vector3(cos(phi),0,sin(phi))
		var side := Vector3(-out.z,0,out.x)
		var start := out*rng.randf_range(.01,.15)
		var length := rng.randf_range(.33,.77)
		var mid := start+out*length*.53+Vector3.UP*rng.randf_range(.27,.58)
		var tip := start+out*length+Vector3.UP*rng.randf_range(.24,.61)
		var midrib := mid+Vector3.UP*.033
		var width := rng.randf_range(.045,.085)
		var left := mid-side*width
		var right := mid+side*width
		var leaf := Color.WHITE.darkened(rng.randf_range(.04,.19))
		_surface_triangle(st,start,left,midrib,Vector3.UP,leaf.darkened(.09))
		_surface_triangle(st,start,midrib,right,Vector3.UP,leaf)
		_surface_triangle(st,left,tip,midrib,Vector3.UP,leaf.darkened(.08))
		_surface_triangle(st,midrib,tip,right,Vector3.UP,leaf.lightened(.04))
	st.generate_normals()
	st.index()
	shapes["hosta"] = MeshUpload.commit(st)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in 38:
		var phi := i*2.39996
		var ny := lerpf(-.30,.975,float(i)/38.)
		var nxz := sqrt(1.-ny*ny)
		var normal := Vector3(cos(phi)*nxz,ny,sin(phi)*nxz)
		var point := normal*.31
		var side := normal.cross(Vector3(0.01,1.,.03)).normalized()
		var up := normal.cross(side)
		for j in 4:
			var a := j*PI*.5+phi
			var petal := side*cos(a)+up*sin(a)
			var tangent := normal.cross(petal)
			var tip := point+petal*.09+normal*.041
			var L := point+petal*.046+tangent*.043+normal*.028
			var R := point+petal*.046-tangent*.043+normal*.017
			_surface_triangle(st,point,L,tip,normal,Color.WHITE.darkened(.08))
			_surface_triangle(st,point,tip,R,normal,Color.WHITE)
	st.generate_normals()
	st.index()
	shapes["hydrangea"] = MeshUpload.commit(st)

func _courtyard_garden() -> void:
	# Small summer planting at the shaded edge of the clearing, away from the ceremonial axis.
	for side in [-1,1]:
		for bed in [Vector2(5.15,28.60),Vector2(6.46,17.70),Vector2(6.51,1.96)]:
			for j in 7:
				var p := Vector3(side*(bed.x+rng.randf_range(-.9,1.3)),-.062,bed.y+rng.randf_range(-1.15,1.08))
				var height := rng.randf_range(.74,1.25)
				var frame := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3.ONE*height)
				_put("hosta",Transform3D(frame,p),Color("#4d6b49").lerp(Color("#73894a"),rng.randf()*.73),5)
				if j%2==0:
					for flower in 3:
						var theta := flower*TAU/3.+rng.randf_range(-.3,.3)
						var bloom := p+Vector3(cos(theta)*.26,.41+rng.randf_range(.03,.24),sin(theta)*.26)*height
						var scale := rng.randf_range(.30,.46)*height
						var colour := Color("#8594bd").lerp(Color("#adc1d2"),rng.randf()*.93) if j!=6 else Color("#c6cba7")
						_put("hydrangea",Transform3D(Basis(Vector3.UP,theta).scaled_local(Vector3.ONE*scale),bloom),colour,4)
			for j in 14:
				var px: float = side*(bed.x+rng.randf_range(-1.4,1.4))
				var pz:float = bed.y+rng.randf_range(-1.68,1.68)
				var radius := rng.randf_range(.10,.33)
				_put("paver"+str(j%6),Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3(radius*1.5,radius*.54,radius)),Vector3(px,-.045,pz)),MOSS.lerp(STONE,rng.randf()*.6),2)
		for j in 21:
			var z := rng.randf_range(2.6,29.2)
			var p := Vector3(side*rng.randf_range(2.18,2.59),-.054,z)
			var scale := rng.randf_range(.13,.31)
			_put("hosta",Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3.ONE*scale),p),MOSS,5)

func _contact_shadows() -> void:
	# Ground-contact darkening survives the short shadow range on touch devices.
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
varying float amount;
void vertex(){amount=COLOR.r;}
void fragment(){
	vec2 d=(UV-.5)*2.;
	float a=1.-smoothstep(.06,1.,dot(d,d));
	ALBEDO=vec3(.095,.111,.104);
	ALPHA=a*a*amount;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var mesh := PlaneMesh.new()
	mesh.size = Vector2.ONE
	var contacts: Array[Vector4] = []
	for side in [-1,1]:
		contacts.append(Vector4(side*2.61,25.,1.41,1.12))
		for z in [5.6,12.4,19.9,29.]:
			contacts.append(Vector4(side*2.97,z,1.50,1.45))
		for j in 13:
			contacts.append(Vector4(side*8.9,-10.+j*2.42,.61,.72))
		for bed in [Vector2(5.15,28.6),Vector2(6.46,17.7),Vector2(6.51,1.96)]:
			contacts.append(Vector4(side*bed.x,bed.y,3.9,3.8))
	contacts.append(Vector4(0,-3.56,13.2,11.9))
	contacts.append(Vector4(-18.4,-10.9,8.0,6.5))
	contacts.append(Vector4(-26.3,-22.5,7.0,6.0))
	contacts.append(Vector4(29.,-17.,25.,15.5))
	contacts.append(Vector4(-21.,12.,10.,8.8))
	contacts.append(Vector4(11.3,7.7,6.,5.3))
	contacts.append(Vector4(0,2.58,2.94,1.61))
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.mesh = mesh
	batch.instance_count = contacts.size()
	for i in contacts.size():
		var c := contacts[i]
		var y := -.066+float(i%7)*.00035
		batch.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(c.z,1,c.w)),Vector3(c.x,y,c.y)))
		batch.set_instance_color(i,Color(.41,.41,.41,1))
	var decals := MultiMeshInstance3D.new()
	decals.multimesh=batch
	decals.material_override=mat
	decals.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(decals)
