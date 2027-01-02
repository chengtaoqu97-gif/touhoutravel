extends SceneTree
## Run after pack.gd. One draw per tile, including curved leaves and the cupped disc.
const ROOT := "res://architecture/sun/"
const FRONT := Vector3(0,.41,.912)
const TOP := Vector3(0,.912,-.41)
var st:SurfaceTool

func point(v:Vector3,n:Vector3,uv:Vector2,tag:float) -> void:
	st.set_color(Color(1,1,1,tag))
	st.set_normal(n.normalized())
	st.set_uv(uv)
	st.add_vertex(v)

func rim(c:Vector3,r:float,k:int) -> void:
	var d := Vector2.from_angle(k*PI/4.)
	d /= maxf(absf(d.x),absf(d.y))
	var off := Vector3.RIGHT*d.x+TOP*d.y
	point(c+off*r+FRONT*(.025+.012*sin(k*PI*.75)),FRONT-.23*off,Vector2(.5+d.x*.5,(1.-d.y)/3.),.5)

func stalk(tip:Vector3,angle:float) -> void:
	var v := Vector3.RIGHT.rotated(Vector3.UP,angle)*.021
	var n := v.cross(Vector3.UP).normalized()
	var base := Vector3.DOWN*.1
	for p in [base-v,base+v,tip+v,tip+v,tip-v,base-v]:
		point(p,n,Vector2.ZERO,.25)

func leaf(start:Vector3,angle:float,size:float,bent:bool) -> void:
	var along := Vector3.RIGHT.rotated(Vector3.UP,angle)*size
	var side := along.cross(Vector3.UP)*.47
	var steps := 3 if bent else 1
	for i in steps:
		for uv in [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(0,1),Vector2(1,0),Vector2(1,1)]:
			var t:float=(i+uv.y)/steps
			var width:float=2.*uv.x-1.
			var a := sin(t*PI)
			var v:Vector3=start+along*t+side*width+Vector3.UP*size*(.34*a+.16*t+.12*width*t)
			var normal := Vector3.UP+along.normalized()*(t*1.4-.81)+side.normalized()*width*.35
			point(v,normal,Vector2(uv.x,(2.+t)/3.),.75)

func build(name:String,detail:int) -> void:
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c:=Vector3(0,1.68,.18)
	var r:=.277 if detail>0 else .308
	stalk(c,0.)
	if detail>0:
		if detail>1:stalk(c,PI*.5)
		for i in (7 if detail>1 else 4):
			var t:=float(i)/(6. if detail>1 else 3.)
			leaf(Vector3(0,.43+t*1.03,.05+t*.11),i*2.4+.49,.52-.18*t,detail>1)
		for k in 8:
			point(c,FRONT,Vector2(.5,1./3.),.5)
			rim(c,r,k)
			rim(c,r,k+1)
	else:
		leaf(Vector3(0,1.06,.09),.25,.55,false)
		leaf(Vector3(0,1.28,.09),PI+.4,.45,false)
		for k in [1,3,5,5,7,1]:rim(c,r,k)
	st.index()
	var mesh:=st.commit()
	print(name," ",mesh.get_faces().size()/3," triangles")
	var status:=ResourceSaver.save(mesh,ROOT+name+".res",ResourceSaver.FLAG_COMPRESS)
	assert(status==OK)

func _initialize() -> void:
	build("corolla",2)
	build("bloom",1)
	build("distant",0)
	quit()
