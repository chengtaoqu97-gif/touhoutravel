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

func _ready() -> void:
	material.shader = preload("res://shaders/passers.gdshader")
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

# Stacked elliptical rings with vertex weights for the gait shader.
func _shape(p: Vector3, radii: Vector3, color: Color, joint:=0., top:=.82, segments:=8, lean:=0.) -> void:
	var base := vertex_count
	vertex_count += 4*segments
	st.set_color(color)
	st.set_uv(Vector2(joint,0.))
	for j in 4:
		var y: float = [-1.,-.84,.84,1.][j]
		var r: float = [.01,1.,top,.01][j]
		for i in segments:
			var a := TAU*i/segments
			st.set_normal(Vector3(cos(a),y*(.22 if absf(y)<1 else 3.),sin(a)).normalized())
			st.add_vertex(p+Vector3(r*radii.x*cos(a)+lean*y,y*radii.y,r*radii.z*sin(a)))
			if j>0:
				var l := base+(j-1)*segments+i
				var h := base+(j-1)*segments+(i+1)%segments
				for ix: int in [l,h,h+segments,l,h+segments,l+segments]: st.add_index(ix)

func _person(kind: int) -> ArrayMesh:
	vertex_count = 0
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var coat := Color(CLOTH[kind])
	var trim := Color(TRIM[kind])
	var long_robe := kind in [0,3]
	var hair := HAIR.lightened(.14 if kind==2 else .0)
	for i: float in [-1.,1.]:
		var x := i*.098
		_shape(Vector3(x,.435,0),Vector3(.079,.435,.083),Color("393647"),i,1.15)
		_shape(Vector3(x,.068,-.044),Vector3(.082,.065,.148),Color("402e2c"),i,1.)
		_shape(Vector3(x,.126,-.035),Vector3(.074,.057,.105),Color("f4e4cc"),i)
		_shape(Vector3(i*.237,1.045,0),Vector3(.111,.283,.144),coat,i*2.,.71,8,-.041*i)
		_shape(Vector3(i*.27,.835,0),Vector3(.104,.032,.136),trim,i*2.,1.)
		_shape(Vector3(i*.276,.743,-.027),Vector3(.057,.095,.06),SKIN,i*2.)
	_shape(Vector3(0,1.076,0),Vector3(.193,.268,.141),coat,0.,1.04,12)
	_shape(Vector3(0,.932,0),Vector3(.186,.092,.144),trim,0.,1.,12)
	_shape(Vector3(0,.93,0),Vector3(.192,.023,.148),Color("743640"),0.,1.,12)
	_shape(Vector3(0,1.34,0),Vector3(.09,.119,.086),SKIN)
	for i: float in [-1.,1.]:
		_shape(Vector3(.045*i,1.208,-.136),Vector3(.038,.121,.016),trim,0.,1.,6,.072*i)
	_shape(Vector3(0,.62 if long_robe else .75,0),Vector3(.266,.305 if long_robe else .171,.217),coat.darkened(.12),4.,.68,12)
	_shape(Vector3(0,.39 if long_robe else .62,0),Vector3(.265,.032,.216),trim,4.,.98,12)
	_shape(Vector3(0,1.527,0),Vector3(.162,.185,.157),SKIN,3.,1.04,12)
	_shape(Vector3(0,1.655,.0),Vector3(.195,.117,.199),hair,3.,.67,12)
	_shape(Vector3(0,1.51,.091),Vector3(.18,.161,.131),hair,3.,1.,12)
	for j in 5:
		_shape(Vector3((j-2)*.055,1.593,-.164+abs(j-2)*.012),Vector3(.038,.049+.01*(j%3),.032),hair,3.,1.28,6,.018)
	_shape(Vector3(0,1.426,-.151),Vector3(.023,.006,.008),Color("924a42"),3.)
	for i: float in [-1.,1.]:
		_shape(Vector3(i*.065,1.493,-.147),Vector3(.019,.031,.016),HAIR,3.)
		_shape(Vector3(i*.149,1.51,-.055),Vector3(.038,.147 if long_robe else .079,.073),hair,3.,1.,7,.014*i)
	if long_robe:
		_shape(Vector3(0,1.762,.062),Vector3(.104,.093,.1),hair,3.)
		_shape(Vector3(.12,1.692,.051),Vector3(.105,.021,.025),trim,3.,1.,6,.04)
		_shape(Vector3(0,.974,.16),Vector3(.19,.093,.091),trim,0.,1.)
	if kind==1:
		_shape(Vector3(0,1.66,0),Vector3(.20,.044,.205),trim,3.,1.,12)
		_shape(Vector3(0,1.133,.225),Vector3(.223,.201,.135),Color("b08454"),0.,1.,4)
	if kind==2:
		_shape(Vector3(0,1.757,0),Vector3(.354,.104,.354),Color("d7af66"),3.,.17,16)
		_shape(Vector3(0,1.095,.247),Vector3(.208,.283,.138),Color("a97942"),0.,1.14,10)
		for y: float in [.93,1.1,1.274]:
			_shape(Vector3(0,y,.247),Vector3(.241,.021,.163),Color("603b2b"),0.,1.,10)
	return st.commit()
