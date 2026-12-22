extends RefCounted
## Each recipe makes one small, opaque, reusable group. Material id and
## flexibility travel in UV2, leaving UV for grain and radial end cuts.
const Upload = preload("res://scripts/mobile/mesh_upload.gd")
enum Kind { RUSH, IRIS, LILY, SHINGLE, DRIFT, FERN, BERRIES, LUPINE, STUMP, LOG, BOULDER, COUNT }
enum Finish { LEAF, SLATE, BARK, RINGS, BLOOM }
const UP := Vector3.UP
const O := Vector3.ZERO
var st: SurfaceTool
var rng := RandomNumberGenerator.new()
var finish := Finish.LEAF
var bend := 0.

func build(kind: int, paint: Material) -> ArrayMesh:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Upload.bind_material(st,paint)
	rng.seed = 73190+kind
	finish = Finish.LEAF
	bend = 0.
	match kind:
		Kind.RUSH, Kind.IRIS: _waterside(kind==Kind.IRIS)
		Kind.LILY: _lotus()
		Kind.FERN: _fern()
		Kind.BERRIES: _berry_bush()
		Kind.LUPINE: _wildflowers()
		Kind.STUMP: _stump()
		Kind.LOG, Kind.DRIFT: _timber(kind==Kind.DRIFT)
		Kind.BOULDER, Kind.SHINGLE: _rocks(kind==Kind.BOULDER)
	st.index()
	return Upload.commit(st)

func _dir(t: float) -> Vector3:
	return Vector3(cos(t),0.,sin(t))

func _v(p: Vector3, n: Vector3, col: Color, uv := Vector2.ZERO) -> void:
	st.set_normal(n)
	st.set_uv(uv)
	st.set_uv2(Vector2(finish,bend))
	st.set_color(col)
	st.add_vertex(p)

func _panel(a: Vector3,b: Vector3,c: Vector3,d: Vector3,base: Color,tip: Color, up := .0) -> void:
	var normal := (d-a).cross(b-a).normalized()
	if normal.length_squared()<.1: normal = (d-c).cross(b-c).normalized()
	if up>0.:
		if normal.y<0.: normal = -normal
		normal = (normal+UP*up).normalized()
	_v(a,normal,base,Vector2(0,0))
	_v(b,normal,base,Vector2(1,0))
	_v(c,normal,tip,Vector2(1,1))
	_v(a,normal,base,Vector2(0,0))
	_v(c,normal,tip,Vector2(1,1))
	_v(d,normal,tip,Vector2(0,1))

# Tapered bark, twigs, roots and grass stalks with a continuous cylindrical UV.
func _stem(a: Vector3,b: Vector3,r: float,end: float,col: Color,sides := 5, cut := false) -> void:
	var axis := (b-a).normalized()
	var x := axis.cross(Vector3.BACK if absf(axis.z)<.9 else UP).normalized()
	var z := axis.cross(x)
	var dirs := PackedVector3Array()
	for i in sides:
		var t := TAU*i/sides
		dirs.append((cos(t)*x+sin(t)*z)*rng.randf_range(.91,1.09))
	var old := finish
	for i in sides:
		var u := dirs[i]
		var v := dirs[(i+1)%sides]
		var low := col.darkened(.32)
		var high := col.lightened(.07 if i%3==1 else 0.)
		finish = old
		var n := (u+v).normalized()
		var s0 := 2.*i/sides
		var s1 := 2.*(i+1)/sides
		_v(a+u*r,n,low,Vector2(s0,0.))
		_v(b+u*end,n,high,Vector2(s0,1.))
		_v(b+v*end,n,high,Vector2(s1,1.))
		_v(a+u*r,n,low,Vector2(s0,0.))
		_v(b+v*end,n,high,Vector2(s1,1.))
		_v(a+v*r,n,low,Vector2(s1,0.))
		if cut:
			finish = Finish.RINGS
			var rim := Color("f5ca85")
			_v(b,axis,Color("995c36"))
			_v(b+v*end,axis,rim,Vector2(v.dot(x),v.dot(z)))
			_v(b+u*end,axis,rim,Vector2(u.dot(x),u.dot(z)))
	finish = old

# A folded midrib runs from the shaft to the tip. Petals have a turned lip.
func _leaf(root: Vector3,reach: Vector3,side: Vector3,rise: float,tint: Color) -> void:
	var tip := root+reach
	var middle := root+reach*.54+UP*rise
	var ridge := middle+UP*side.length()*.30
	var n := (reach.cross(side)).normalized()
	if n.y<0.: n = -n
	n = (n+UP*.55).normalized()
	for sign_x: float in [-1.,1.]:
		var edge := middle+side*sign_x
		var shade := tint.darkened(.15 if sign_x<0. else 0.)
		_v(root,n,tint.darkened(.42))
		_v(edge,n,shade)
		_v(ridge,n,tint.lightened(.14))
		_v(ridge,n,tint.lightened(.14))
		_v(edge,n,shade)
		_v(tip,n,tint.lightened(.19))

func _rosette(p: Vector3,r: float,count: int,colour: Color,up: float) -> void:
	for j in count:
		var d := _dir(j*2.4)
		var height := r*rng.randf_range(.45,.94)
		_leaf(p,d*r*rng.randf_range(.59,1.)+UP*height*up,d.cross(UP)*r*.103,r*.29,colour)

# Narrow arched blades, dry tips and a darker core where leaves overlap.
func _rush_fan(p: Vector3,height: float) -> void:
	for j in 10:
		var d := _dir(j*2.4)
		var width := d.cross(UP)*rng.randf_range(.017,.041)
		var lean := rng.randf_range(.11,.81)
		var h := height*rng.randf_range(.69,1.34)*(1.-.39*lean)
		var root := p+d*.13
		var elbow := root+UP*h*.53+d*lean*.09
		var arch := root+UP*h*.88+d*lean*.46
		var end := root+UP*h*(1.02-lean*lean*.39)+d*lean
		var tone := Color("427541").lerp(Color("a5aa4e"),rng.randf())
		_panel(root-width,root+width,elbow+width,elbow-width,tone.darkened(.48),tone,.22)
		_panel(elbow-width,elbow+width,arch+width*.63,arch-width*.63,tone,tone.lightened(.09),.32)
		var n := (UP-d*.73).normalized()
		_v(arch-width*.63,n,tone)
		_v(arch+width*.63,n,tone)
		_v(end,n,Color("d4b868") if j%4==1 else tone.lightened(.23))

func _waterside(iris: bool) -> void:
	bend = .86
	for i in 3:
		var d := _dir(i*2.4)
		var foot := d*rng.randf_range(.12,.36)-UP*.16
		_rush_fan(foot,.81 if iris else 1.08)
		var tip := foot + d*.22 + UP*rng.randf_range(1.04,1.34)
		_stem(foot,tip,.019,.012,Color("819333"),4)
		if not iris:
			_stem(tip,tip+UP*.18+d*.033,.037,.029,Color("904622"),7)
			_stem(tip+UP*.18+d*.033,tip+UP*.30+d*.055,.009,.005,Color("f4d18d"),4)
			continue
		finish = Finish.BLOOM
		for j in 3:
			var out := _dir(TAU*j/3.+i)
			var side := out.cross(UP)
			_leaf(tip,out*.141-UP*.061,side*.066,.087,Color("8972ef"))
			_leaf(tip,out*.095+UP*.045,side*.024,.028,Color("ffe978"))
			_leaf(tip,-out*.059+UP*.138,side*.053,.014,Color("b9a4ff"))
		finish = Finish.LEAF

func _lotus() -> void:
	for i in 8:
		var c := _dir(i*2.4)*sqrt(float(i))*.35
		var r := rng.randf_range(.17,.33)
		var tint := Color("1b634e").lerp(Color("7faa47"),rng.randf())
		for j in 13:
			var a := _dir(i+5.94*j/13.)
			var b := _dir(i+5.94*(j+1)/13.)
			var rim := tint.lightened(.12 if j%2==0 else .04)
			_v(c,UP,tint.darkened(.32))
			_v(c+a*r+UP*.019,UP,rim)
			_v(c+b*r+UP*.019,UP,rim)
		if i!=0 and i!=4: continue
		finish = Finish.BLOOM
		for j in 19:
			var d := _dir(2.4*j)
			var t := j/18.
			var petal := Color("eb86a9").lerp(Color("ffefe8"),t)
			_leaf(c+UP*.027,d*(.211-.14*t)+UP*(.055+.14*t),d.cross(UP)*.062,-.019,petal)
		_stem(c+UP*.042,c+UP*.176,.043,.028,Color("ffe172"),7,true)
		finish = Finish.LEAF

func _fern() -> void:
	bend = .73
	for i in 7:
		var d := _dir(i*2.4)
		var side := d.cross(UP)
		var h := rng.randf_range(.29,.72)
		var span := rng.randf_range(.51,.88)
		var prev := -UP*.10
		var base := Color("237655").lerp(Color("9fb947"),rng.randf())
		for j in range(1,8):
			var t := j/7.
			var at := d*span*t + UP*(sin(2.56*t)*h-.035)
			var col := base.lerp(Color("cbda64"),.48*t)
			_panel(prev-side*.009,prev+side*.009,at+side*.006,at-side*.006,col,col,.7)
			var wing := .16*pow(sin(PI*t*.94),.68)
			for sign_x: float in [-1.,1.]:
				var dir := (d*.66+side*sign_x)*wing
				_leaf(at,dir+UP*(.052-.07*t),dir.cross(UP)*.223,.013,col)
			prev = at

func _berry_bush() -> void:
	var red := Color("ef4935")
	for i in 7:
		var d := _dir(i*2.4)
		var side := d.cross(UP)
		var tip := d*rng.randf_range(.26,.66)+UP*rng.randf_range(.63,1.24)
		bend = .55
		finish = Finish.BARK
		_stem(-UP*.18,tip,.04,.012,Color("966241"),4)
		finish = Finish.LEAF
		for j in 10:
			var t := .22+.078*j
			var spread := _dir(j*2.4+i)
			var col := Color("225e49").lerp(Color("94b340"),t*rng.randf_range(.38,1.))
			_leaf(tip*t,spread*.42+UP*rng.randf_range(-.14,.15),spread.cross(UP)*.152,.085,col)
		if i%2==0: continue
		finish = Finish.BLOOM
		for j in 6:
			var berry := tip + side*(j%3-1)*.063 + d*(.12+(j%2)*.04) - UP*(.083+.06*floorf(j/3.))
			_stem(tip,berry,.009,.006,Color("66883b"),3)
			_round(berry,Vector3(.036,.045,.036),red,5)
		finish = Finish.LEAF

func _wildflowers() -> void:
	bend = 1.
	for i in 4:
		var d := _dir(i*2.4)
		var p := d*.26 - UP*.08
		_rosette(p,.33,7,Color("83a343"),1.)
		var tip := p+UP*rng.randf_range(.6,.98)+d*.16
		_stem(p,tip,.014,.006,Color("81a25d"),4)
		finish = Finish.BLOOM
		for j in 13:
			var f := j/13.
			var spread := _dir(j*2.4)
			var col := Color("5156bf").lerp(Color("e9ceff"),f)
			var at := p.lerp(tip,.57+.43*f)
			_leaf(at,spread*(.12-.06*f)+UP*.092,spread.cross(UP)*.056,.008,col)
		finish = Finish.LEAF

# A tapered stack of offset rings makes a broken weathered silhouette.
func _round(c: Vector3,size: Vector3,col: Color,n: int) -> void:
	var profile := PackedVector3Array()
	for i in n:
		profile.append(_dir(i*TAU/n)*rng.randf_range(.81,1.15))
	for i in n:
		var a := profile[i]*size
		var b := profile[(i+1)%n]*size
		var top := c+size*Vector3(.13,1.,-.09)
		var ledge := c+size*Vector3(-.05,.71,.06)
		var tint := col.lightened(.11*rng.randf())
		if finish==Finish.SLATE and i%4<2: tint = tint.lerp(Color("89944b"),.54)
		_panel(c+a-UP*size.y*.86,c+b-UP*size.y*.86,ledge+b*.76,ledge+a*.76,col.darkened(.46),tint,.045)
		var normal := (UP+profile[i]*.31).normalized()
		_v(ledge+a*.76,normal,tint)
		_v(ledge+b*.76,normal,tint)
		_v(top,normal,tint.lightened(.12))

func _rocks(big: bool) -> void:
	finish = Finish.SLATE
	for i in (6 if big else 14):
		var size := 1.02 if big else .39
		var p := _dir(i*2.4)*sqrt(float(i))*size*.59
		var r := size*rng.randf_range(.77,1.15)/(1.+i*.51)
		var tint := Color("4b535e").lerp(Color("939180"),rng.randf())
		_round(p,Vector3(r,.63*r,.81*r),tint,10 if i<3 else 6)
	if big:
		finish = Finish.LEAF
		bend = .41
		for i in 4: _rosette(_dir(i*2.4)*.91-UP*.09,.5,6,Color("86a147"),.94)

func _stump() -> void:
	finish = Finish.BARK
	var col := Color("86634b")
	for i in 8:
		var d := _dir(i*2.4)
		_stem(UP*.4+d*.233,d*rng.randf_range(.65,1.04)-UP*.11,.19,.039,col)
	_stem(-UP*.18,UP*.67+Vector3(.03,0.,.046),.48,.346,col,16,true)
	for i in 6:
		var d := _dir(i*2.4)
		_stem(d*.31+UP*.29,d*.335+UP*rng.randf_range(.65,.82),.062,.021,col,4)
		_shelf(d*.392+UP*(.22+i*.047),.178-.013*i)
	finish = Finish.LEAF
	_rosette(Vector3(.21,.51,.12),.22,7,Color("b8bb4d"),1.)

func _shelf(p: Vector3,r: float) -> void:
	var old := finish
	finish = Finish.BLOOM
	for j in 9:
		var a := _dir(TAU*j/9.)
		var b := _dir(TAU*(j+1)/9.)
		var rim := Color("ffda87")
		_panel(p+a*r,p+b*r,p+b*r*.73+UP*.028,p+a*r*.73+UP*.028,rim,Color("e07932"),.55)
		_v(p+a*r*.73+UP*.028,UP,Color("e38441"))
		_v(p+b*r*.73+UP*.028,UP,Color("e38441"))
		_v(p+UP*.06,UP,Color("9a4324"))
	finish = old

func _timber(drift: bool) -> void:
	finish = Finish.BARK
	var col := Color("cab799") if drift else Color("79543a")
	var radius := .127 if drift else .261
	var center := UP*radius*.59
	for sign_x: float in [-1.,1.]:
		var end := Vector3(sign_x*1.14,radius*.35,.12)
		_stem(center,end,radius,radius*.86,col,12,true)
		var root := center.lerp(end,.42)
		var branch := root + Vector3(sign_x*.42,radius*1.23,sign_x*.45)
		_stem(root,branch,radius*.59,.052,col,7,true)
		_stem(branch,branch+Vector3(sign_x*.32,-.12,sign_x*.22),.056,.022,col,5,true)
		if not drift:
			for j in 3:
				_shelf(root+Vector3(sign_x*j*.13,radius*.88-j*.043,.108+j*.068),.14-j*.019)
			finish = Finish.LEAF
			_rosette(root+UP*.17,.27,6,Color("a7b936"),.84)
			finish = Finish.BARK
