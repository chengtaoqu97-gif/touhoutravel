extends RefCounted
## The residence, service court and gardens share the shrine's material batches.
## +Z faces the main entrance. Measurements are in metres.
const CEDAR := Color("#a17a59")
const WOOD := Color("#765947")
const CHARRED := Color("#493e39")
const DECK := Color("#9a7657")
const VERMILION := Color("#a5523e")
const PLASTER := Color("#eee3c8")
const PAPER := Color("#f2ddac")
const SLATE := Color("#43565e")
const SLATE_EDGE := Color("#344951")
const STONE := Color("#918f80")
const SAND := Color("#b7a68d")
const SURFACE_Y := -.085
const DECK_HEIGHT := .54
const RESIDENCE := Vector2(29.,-17.)
const RESIDENCE_DECK := Rect2(Vector2(17.25,-23.6),Vector2(23.5,13.2))
const FRONT_STEPS := Rect2(Vector2(25.2,-10.4),Vector2(6.35,1.67))
const CORRIDOR := Rect2(Vector2(5.8,-28.75),Vector2(22.4,2.62))
const REAR_LINK := Rect2(Vector2(25.2,-26.3),Vector2(3.03,4.85))
const TEA_DECK := Rect2(Vector2(-24.6,9.05),Vector2(7.2,5.8))

var model: Node3D
var roof := SurfaceTool.new()
var clay := RandomNumberGenerator.new()


func build(shrine:Node3D) -> void:
	model = shrine
	clay.seed = 78731
	roof.begin(Mesh.PRIMITIVE_TRIANGLES)
	_residence()
	_breezeway()
	_storehouse(Vector2(-18.4,-10.9),Vector2(6.2,5.1),3.58)
	_storehouse(Vector2(-26.3,-22.5),Vector2(5.25,4.25),3.07)
	_tea_shelter()
	_water_pavilion()
	_stone_routes()
	_boundaries()
	_garden()
	model._surface_finish(roof,3)


static func has_floor(p:Vector2) -> bool:
	return RESIDENCE_DECK.has_point(p) or FRONT_STEPS.has_point(p) or CORRIDOR.has_point(p) or REAR_LINK.has_point(p) or TEA_DECK.has_point(p)


static func floor_height(p:Vector2) -> float:
	if FRONT_STEPS.has_point(p):
		return .16+.126*minf(3.,floorf((FRONT_STEPS.end.y-p.y)/.34))
	return .30 if TEA_DECK.has_point(p) else DECK_HEIGHT


func _deck(area:Rect2, top:float, shade:Color=DECK) -> void:
	var span := area.size
	var mid := area.get_center()
	model._box(Vector3(mid.x,top-.18,mid.y),Vector3(span.x,.31,span.y),CHARRED)
	var count := ceili(span.x/.32)
	for i in count:
		var x := area.position.x+(i+.5)*span.x/count
		var tint := shade.lightened(clay.randf_range(-.15,.16))
		model._box(Vector3(x,top-.052,mid.y),Vector3(span.x/count-.018,.104,span.y),tint)
	# The beam ends and raised stone piers remain visible at the outer edges.
	for z in [area.position.y+.23,area.end.y-.23]:
		for i in range(0,ceili(span.x/2.26)+1):
			var x := lerpf(area.position.x+.25,area.end.x-.25,float(i)/ceili(span.x/2.26))
			model._box(Vector3(x,.024,z),Vector3(.51,.23,.51),STONE,2)
			model._box(Vector3(x,top-.30,z),Vector3(.28,.34,.28),WOOD)


func _screen(p:Vector3,span:float,tall:float, paper:bool=true) -> void:
	var colour := PAPER if paper else WOOD
	model._box(p,Vector3(span,tall,.093),CHARRED)
	model._box(p+Vector3(0,.016,.053),Vector3(span-.16,tall-.16,.026),colour,7 if paper else 0)
	model._box(p+Vector3(0,.016,-.053),Vector3(span-.16,tall-.16,.026),colour,7 if paper else 0)
	for side in [-1.,1.]:
		for i in range(1,6):
			var x:float = span*(float(i)/6.-.5)
			model._box(p+Vector3(x,0,side*.071),Vector3(.062,tall-.11,.025),CEDAR)
		for i in range(1,4):
			var y:float = tall*(float(i)/4.-.5)
			model._box(p+Vector3(0,y,side*.072),Vector3(span-.08,.069,.024),CEDAR)
		model._box(p+Vector3(span*.31,-.16,side*.081),Vector3(.14,.065,.055),CHARRED)


func _wall(start:Vector3, end:Vector3, height:float, base:float) -> void:
	var mid:=(start+end)*.5+Vector3.UP*(base+height*.5)
	var distance:=start.distance_to(end)
	var yaw:=atan2(start.z-end.z,end.x-start.x)
	model._box(mid,Vector3(distance,height,.19),PLASTER,7,yaw)
	model._box(mid-Vector3.UP*(height*.5-.27),Vector3(distance,.49,.228),WOOD,0,yaw)
	for floor_y in [.08,.52,height-.08]:
		model._box(mid+Vector3.UP*(floor_y-height*.5),Vector3(distance+.01,.17,.24),CHARRED,0,yaw)
	for i in ceili(distance/2.65)+1:
		var p:=start.lerp(end,float(i)/ceili(distance/2.65))
		model._box(p+Vector3.UP*(base+height*.5),Vector3(.16,height,.24),WOOD)


func _residence() -> void:
	_deck(RESIDENCE_DECK,DECK_HEIGHT)
	var eaves_y:=3.58
	var front:=-12.36
	var back:=-21.45
	var a:=19.2
	var b:=39.35
	var sill:=DECK_HEIGHT+.022
	var wall_height:=2.76
	_wall(Vector3(a,0,front),Vector3(a,0,back),wall_height,sill)
	_wall(Vector3(b,0,front),Vector3(b,0,back),wall_height,sill)
	_wall(Vector3(a,0,back),Vector3(25.12,0,back),wall_height,sill)
	_wall(Vector3(28.25,0,back),Vector3(b,0,back),wall_height,sill)
	# The entrance bay and back door are open to the verandah and the covered passage.
	for x in [20.56,23.19,25.83,31.12,33.76,36.39,38.37]:
		var width:=1.64 if x>38 else 2.56
		_screen(Vector3(x,1.78,front),width,2.43)
	for x in [19.22,21.88,24.51,27.18,29.82,32.47,35.12,37.74,39.32]:
		model._box(Vector3(x,1.95,front+.017),Vector3(.143,2.83,.156),CHARRED)
	model._box(Vector3(29.25,3.15,front),Vector3(20.06,.42,.227),PLASTER,7)
	model._box(Vector3(29.25,3.42,-16.91),Vector3(20.68,.23,9.8),WOOD)
	for x in [18.04,22.81,25.48,31.40,36.16,40.05]:
		_post(Vector3(x,0,-10.70),3.16,false)
	for x in [18.08,40.05]:
		for z in [-23.21,-18.98,-14.7]:
			_post(Vector3(x,0,z),3.14,false)
	for side in [-1.,1.]:
		var x:float=RESIDENCE.x+side*11.18
		model._bar(Vector3(x,1.14,-23.33),Vector3(x,1.14,-11.3),.125,.136,WOOD)
		for i in 17:
			model._box(Vector3(x,.86,-23.21+i*.68),Vector3(.070,.51,.071),CEDAR)
	for i in 4:
		var top:=.16+float(i)*.126
		model._box(Vector3(28.38,top-.09,-8.90-float(i)*.35),Vector3(6.28,.18,.43),DECK)
	# Tatami bays, beams and a lacquered low table read through the open doorway.
	for i in 6:
		var x:=24.17+float(i)*1.24
		model._box(Vector3(x,.565,-16.55),Vector3(1.213,.055,5.2),Color("#c8ac72"),7)
		for z in [-19.11,-14.0]:
			model._box(Vector3(x,.60,z),Vector3(1.21,.025,.069),Color("#6c7961"),7)
	for x in [19.51,24.07,29.,34.08,38.98]:
		model._box(Vector3(x,3.36,-16.85),Vector3(.21,.23,8.92),CHARRED)
	var table := Vector3(28.23,.87,-17.86)
	model._box(table,Vector3(1.99,.11,1.09),CHARRED)
	for x in [-.73,.73]:
		for z in [-.33,.33]:
			model._box(table+Vector3(x,-.19,z),Vector3(.094,.30,.094),WOOD)
	model._column(table+Vector3(-.32,.10,.074),.32,.095,Color("#657f79"),3)
	model._column(table+Vector3(.22,.096,-.084),.19,.083,Color("#c49b72"),3)
	for z in [-.89,.88]:
		model._box(table+Vector3(.05,-.240,z),Vector3(.78,.074,.72),Color("#a96f65"),7)
	_hip(Vector3(29.,eaves_y,-17.08),13.21,7.68,9.04,2.59,SLATE)
	for x in [22.66,27.72,32.65,37.36]:
		_lamp(Vector3(x,2.55,-11.4))
	_bench(Vector3(34.58,.04,-9.13))


func _post(p:Vector3,height:float,red:bool) -> void:
	model._box(p+Vector3.UP*.044,Vector3(.43,.25,.44),STONE,2)
	model._box(p+Vector3.UP*(height*.5),Vector3(.215,height,.215),VERMILION if red else WOOD,1 if red else 0)
	model._box(p+Vector3.UP*(height-.17),Vector3(.38,.193,.39),CHARRED)
	model._box(p+Vector3.UP*(height-.035),Vector3(.50,.113,.50),CEDAR)


func _lamp(p:Vector3) -> void:
	model._bar(p+Vector3.UP*.205,p+Vector3.UP*.65,.034,.035,CHARRED)
	model._box(p,Vector3(.29,.407,.31),PAPER,8)
	for y in [-.22,.22]:
		model._box(p+Vector3.UP*y,Vector3(.34,.066,.35),CHARRED)
	for x in [-.148,.148]:
		for z in [-.158,.158]:
			model._box(p+Vector3(x,0,z),Vector3(.028,.43,.028),WOOD)


func _breezeway() -> void:
	_deck(CORRIDOR,DECK_HEIGHT)
	_deck(REAR_LINK,DECK_HEIGHT)
	for i in 7:
		var x:=6.02+i*3.62
		_post(Vector3(x,0,-28.55),3.14,false)
		_post(Vector3(x,0,-26.38),3.14,false)
		if i%2==1:
			_lamp(Vector3(x,2.46,-27.47))
	for z in [-25.94,-22.4]:
		_post(Vector3(25.30,0,z),3.14,false)
		_post(Vector3(28.13,0,z),3.14,false)
	model._bar(Vector3(6.0,1.08,-28.57),Vector3(28.0,1.08,-28.57),.12,.125,WOOD)
	_hip(Vector3(16.92,3.16,-27.58),11.75,1.97,10.18,.94,SLATE.darkened(.05))
	_hip(Vector3(26.73,3.11,-24.32),1.81,2.37,.08,.88,SLATE)


func _storehouse(c:Vector2,size:Vector2, eave:float) -> void:
	var hw:=size.x*.5
	var hz:=size.y*.5
	var p:=Vector3(c.x,0,c.y)
	model._box(p+Vector3.UP*.18,Vector3(size.x+.48,.52,size.y+.52),STONE,2)
	model._box(p+Vector3.UP*(eave*.50),Vector3(size.x,eave-.38,size.y),PLASTER,7)
	for x in [-hw+.064,hw-.064]:
		for z in [-hz+.061,hz-.061]:
			model._box(p+Vector3(x,eave*.5,z),Vector3(.161,eave-.44,.164),WOOD)
	for j in ceili(size.x/.258):
		var x:float = -hw+.14+j*.257
		for z in [-hz-.01,hz+.01]:
			model._box(p+Vector3(x,.79,z),Vector3(.22,.78,.057),CHARRED.lightened(clay.randf_range(.01,.16)))
	for y in [.396,1.22,eave-.18]:
		model._box(p+Vector3.UP*y,Vector3(size.x+.15,.131,size.y+.15),WOOD)
	_screen(p+Vector3(0,1.72,hz+.08),1.76,2.20,false)
	for z in [-hz-.16,hz+.57]:
		model._box(p+Vector3(0,.105,z),Vector3(2.18,.245,.74),STONE,2)
	_hip(p+Vector3.UP*eave,hw+.69,hz+.76,hw*.67,1.53,SLATE.darkened(.09))


func _tea_shelter() -> void:
	_deck(TEA_DECK,.30,DECK.darkened(.07))
	var mid:=TEA_DECK.get_center()
	for x in [-3.35,3.35]:
		for z in [-2.54,2.54]:
			_post(Vector3(mid.x+x,0,mid.y+z),2.64,false)
	for x in [-3.35,3.35]:
		model._bar(Vector3(mid.x+x,.89,mid.y-2.54),Vector3(mid.x+x,.89,mid.y+2.54),.124,.12,WOOD)
		for i in 7:
			model._box(Vector3(mid.x+x,.58,mid.y-2.27+i*.70),Vector3(.076,.51,.094),CEDAR)
	_hip(Vector3(mid.x,2.65,mid.y),4.2,3.35,2.2,1.37,SLATE.lerp(Color("#5e625e"),.17))
	_lamp(Vector3(mid.x,2.17,mid.y+1.8))
	_bench(Vector3(mid.x,.28,mid.y-1.88))
	model._box(Vector3(mid.x,.009,TEA_DECK.end.y+.30),Vector3(4.22,.187,.65),STONE,2)
	model._box(Vector3(mid.x,.136,TEA_DECK.end.y+.130),Vector3(4.20,.231,.47),DECK)
	var t:=Vector3(mid.x,.61,mid.y)
	model._box(t,Vector3(2.1,.11,.78),WOOD)
	for x in [-.87,.87]:
		model._box(t+Vector3(x,-.14,0),Vector3(.17,.24,.59),CHARRED)


func _water_pavilion() -> void:
	var p:=Vector3(11.3,0,7.7)
	for x in [-1.81,1.81]:
		for z in [-1.04,1.04]:
			_post(p+Vector3(x,0,z),2.65,true)
	_hip(p+Vector3.UP*2.66,2.51,1.94,1.66,.88,SLATE)
	model._box(p+Vector3.UP*.04,Vector3(4.64,.19,3.27),STONE,2)
	model._box(p+Vector3.UP*.43,Vector3(2.08,.67,1.28),STONE,2)
	model._box(p+Vector3.UP*.77,Vector3(2.14,.089,1.32),Color("#506f68"),2)
	for x in [-1.03,1.03]:
		model._box(p+Vector3(x,.79,0),Vector3(.15,.16,1.39),STONE,2)
	for z in [-.63,.63]:
		model._box(p+Vector3(0,.80,z),Vector3(2.10,.166,.146),STONE,2)
	for x in [-.68,.49]:
		model._bar(p+Vector3(x,.88,-.55),p+Vector3(x,.92,.54),.091,.079,CEDAR,0,true)
		model._column(p+Vector3(x,.98,-.44),.127,.12,CEDAR)
	_lamp(p+Vector3(.10,2.16,0.0))


func _bench(p:Vector3) -> void:
	for x in [-.78,.78]:
		model._box(p+Vector3(x,.212,0),Vector3(.12,.45,.43),WOOD)
	for z in [-.145,0.,.145]:
		model._box(p+Vector3(0,.46,z),Vector3(2.16,.102,.129),CEDAR)


func _roof_point(a:Vector3,b:Vector3,c:Vector3,d:Vector3,u:float,v:float, rise:float, course:float) -> Vector3:
	var pos:=a.lerp(b,u).lerp(c.lerp(d,u),v)
	# Slightly sagging eave and increasing slope towards the spine.
	pos.y += rise*(.76*v+.24*v*v) + .19*pow(absf(u-.5)*2.,5.)*pow(1.-v,3.) + course
	return pos


func _roof_face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,rise:float,tint:Color) -> void:
	var along:=a.distance_to(b)
	var rows:=maxi(4,ceili(a.distance_to(c.lerp(d,.5))/1.30))
	var columns:=maxi(6,ceili(along/.66))
	for j in rows:
		var v0:=float(j)/rows
		var v1:=float(j+1)/rows
		for i in columns:
			var u0:=float(i)/columns
			var u1:=float(i+1)/columns
			var center:=(u0+u1)*.5
			var tone:=tint.lightened(clay.randf_range(-.13,.085))
			var e:=_roof_point(a,b,c,d,u0,v0,rise,0.)
			var f:=_roof_point(a,b,c,d,center,v0,rise,.052)
			var g:=_roof_point(a,b,c,d,u1,v0,rise,0.)
			var h:=_roof_point(a,b,c,d,u0,v1,rise,0.)
			var k:=_roof_point(a,b,c,d,center,v1,rise,.042)
			var n:=_roof_point(a,b,c,d,u1,v1,rise,0.)
			model._face(roof,e,f,k,h,tone)
			model._face(roof,f,g,n,k,tone.darkened(.125))
		var early:=_roof_point(a,b,c,d,0.,v0,rise,.018)
		var late:=_roof_point(a,b,c,d,1.,v0,rise,.018)
		if j==0:
			for i in 12:
				var u0:=float(i)/12
				var u1:=float(i+1)/12
				var l:=_roof_point(a,b,c,d,u0,0.,rise,-.032)
				var m:=_roof_point(a,b,c,d,u1,0.,rise,-.032)
				model._bar(l,m,.188,.145,SLATE_EDGE,3)
				model._bar(l-Vector3.UP*.137,m-Vector3.UP*.137,.116,.092,CEDAR)
			for i in ceili(along/.56):
				var shade:=_roof_point(a,b,c,d,(i+.5)/ceili(along/.56),0.,rise,-.167)
				model._box(shade,Vector3(.102,.13,.13),CEDAR)
		elif j<rows-1:
			model._bar(early,late,.052,.071,tint.darkened(.08),3)
	for u in [0.,1.]:
		for j in 5:
			var pt0:=_roof_point(a,b,c,d,u,float(j)/5,rise,.019)
			var pt1:=_roof_point(a,b,c,d,u,float(j+1)/5,rise,.019)
			model._bar(pt0,pt1,.127,.109,SLATE_EDGE,3)


func _hip(p:Vector3,w:float,d:float,spine:float,rise:float,tint:Color) -> void:
	var aa:=p+Vector3(-w,0,-d)
	var bb:=p+Vector3(w,0,-d)
	var cc:=p+Vector3(w,0,d)
	var dd:=p+Vector3(-w,0,d)
	var left:=p+Vector3(-spine,0,0)
	var right:=p+Vector3(spine,0,0)
	_roof_face(aa,bb,left,right,rise,tint)
	_roof_face(bb,cc,right,right,rise,tint.darkened(.04))
	_roof_face(cc,dd,right,left,rise,tint)
	_roof_face(dd,aa,left,left,rise,tint.darkened(.04))
	model._box(p+Vector3.UP*(rise+.086),Vector3(spine*2.+.39,.205,.28),SLATE_EDGE,3)
	model._box(p+Vector3.UP*(rise+.20),Vector3(spine*2.+.35,.085,.246),tint.lightened(.09),3)
	if spine>.4:
		for x in [-spine,spine]:
			model._orb(p+Vector3(x,rise+.178,0),Vector3(.23,.247,.257),SLATE_EDGE,3)


func _stone_route(a:Vector2,b:Vector2,width:float) -> void:
	var dist:=a.distance_to(b)
	var count:=maxi(1,ceili(dist/1.16))
	var along:=(b-a).normalized()
	var across:=Vector2(-along.y,along.x)
	var angle:=atan2(along.x,along.y)
	var across_count:=maxi(1,ceili(width/1.32))
	for i in count:
		var p:=a.lerp(b,(i+.5)/count)
		for k in across_count:
			var shift:=((k+.5)/across_count-.5)*width+clay.randf_range(-.09,.09)
			var pt:=p+across*shift
			var stone:=Vector3(width/across_count-.055,.123,dist/count-.087)
			var xf:=Transform3D(Basis(Vector3.UP,angle+clay.randf_range(-.04,.04)).scaled_local(stone),Vector3(pt.x,-.027,pt.y))
			model._put("paver"+str(clay.randi_range(0,5)),xf,STONE.lightened(clay.randf_range(-.16,.19)),2)


func _stone_routes() -> void:
	_stone_route(Vector2(2.13,11.8),Vector2(26.85,11.8),2.95)
	_stone_route(Vector2(27.96,10.42),Vector2(28.38,-8.75),3.12)
	_stone_route(Vector2(-17.35,12.0),Vector2(-2.14,12.0),2.91)
	_stone_route(Vector2(-19.1,8.9),Vector2(-18.47,-8.35),2.08)
	_stone_route(Vector2(-21.02,-9.55),Vector2(-26.3,-19.92),1.68)
	_stone_route(Vector2(14.32,9.57),Vector2(15.63,-10.13),1.62)
	_stone_route(Vector2(10.18,-21.16),Vector2(7.58,-25.95),1.27)
	# Small stones catch light where the pavers meet the raked court.
	for i in 280:
		var p:=Vector3(clay.randf_range(7.64,43.2),-.061,clay.randf_range(-9.04,19.81))
		var radius:=clay.randf_range(.042,.168)
		if p.x>26.8 and p.x<29.9:continue
		model._orb(p,Vector3(radius,.034,radius*.83),SAND.lightened(clay.randf_range(-.18,.16)),2)


func _reed_fence(a:Vector2,b:Vector2) -> void:
	var segments:=maxi(1,ceili(a.distance_to(b)/2.45))
	var along:=(b-a).normalized()
	var angle:=atan2(along.x,along.y)
	for i in segments+1:
		var p:=a.lerp(b,float(i)/segments)
		var origin:=Vector3(p.x,0,p.y)
		model._box(origin+Vector3.UP*.415,Vector3(.129,.99,.129),WOOD)
		model._box(origin+Vector3.UP*.946,Vector3(.17,.115,.17),CHARRED)
	for i in segments:
		var p:=a.lerp(b,float(i)/segments)
		var q:=a.lerp(b,float(i+1)/segments)
		var stride:=(p.distance_to(q)-.12)/6
		for j in 6:
			var xy:=p+along*(.093+stride*(j+.42))
			model._box(Vector3(xy.x,.432,xy.y),Vector3(.063,.77,.26),CEDAR.lightened(clay.randf_range(-.14,.15)),0,angle)
		for y in [.19,.64]:
			model._bar(Vector3(p.x,y,p.y),Vector3(q.x,y,q.y),.075,.081,WOOD)


func _boundaries() -> void:
	# Openings align with the transverse paths and the pond's stepping stones.
	_reed_fence(Vector2(-32.4,21.2),Vector2(-18.5,21.2))
	_reed_fence(Vector2(-32.4,21.2),Vector2(-32.4,-30.85))
	_reed_fence(Vector2(-32.4,-30.85),Vector2(-9.1,-30.85))
	_reed_fence(Vector2(12.5,21.2),Vector2(42.85,21.2))
	_reed_fence(Vector2(42.85,21.2),Vector2(42.85,-31.55))
	_reed_fence(Vector2(42.85,-31.55),Vector2(10.75,-31.55))
	_bench(Vector3(18.87,0,17.76))
	_bench(Vector3(-11.1,0,18.33))


func _garden() -> void:
	var buds:=[Color("#a7aad7"),Color("#adc5df"),Color("#d6b0c2"),Color("#f4dbc7"),Color("#bda7d8")]
	var edges:=[Vector2(-24.7,16.8),Vector2(-16.6,17.6),Vector2(-28.4,-6.1),Vector2(-12.7,-12.4),Vector2(15.2,16.4),Vector2(20.4,15.4),Vector2(24.3,18.1),Vector2(35.2,20.2),Vector2(38.2,15.2),Vector2(40.9,3.1),Vector2(40.6,-7.92),Vector2(9.7,-13.6),Vector2(5.99,-20.76),Vector2(4.04,-16.7),Vector2(16.61,-14.25)]
	for k in edges.size():
		var bed:Vector2=edges[k]
		for j in 13:
			var offset:=Vector2(clay.randf_range(-1.88,1.86),clay.randf_range(-1.21,1.25))
			var point:=bed+offset
			if point.distance_to(Vector2(11,-17))<4.0:continue
			var y:=SURFACE_Y+.017
			var origin:=Vector3(point.x,y,point.y)
			var scale:=clay.randf_range(.72,1.47)
			var orient:=Basis(Vector3.UP,clay.randf()*TAU)
			var leaf:=Color("#4d6859").lerp(Color("#869367"),clay.randf()*.71)
			model._put("hosta",Transform3D(orient.scaled_local(Vector3.ONE*scale),origin),leaf,5)
			for i in 2:
				var a:=float(i)*PI+j*1.79
				var bloom:=origin+Vector3(cos(a)*.23,.49+clay.randf_range(0,.27),sin(a)*.23)*scale
				var size:=clay.randf_range(.26,.46)*scale
				var tint:Color=buds[(k+j/4+i/2)%buds.size()]
				model._put("hydrangea",Transform3D(orient.scaled_local(Vector3.ONE*size),bloom),tint,4)
		for i in 9:
			var p:=Vector3(bed.x+clay.randf_range(-2.15,2.24),-.069,bed.y+clay.randf_range(-1.52,1.59))
			var size:=clay.randf_range(.19,.53)
			model._orb(p,Vector3(size,.152,size*.71),STONE.lerp(Color("#728469"),clay.randf()),2)
