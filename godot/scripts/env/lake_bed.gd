extends MultiMeshInstance3D
## Recycle a small world-anchored square of pebbles and pondweed around a
## submerged camera. No per-plant nodes, physics bodies or moving lights.
const RADIUS := 7
const STEP := 3.6
var cell := Vector2i(99999,99999)

func _ready() -> void:
	name = "Pondweed"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = 2
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _cluster()
	multimesh.instance_count = (RADIUS*2+1)*(RADIUS*2+1)
	hide()

func place(eye: Vector3, geo: RefCounted, below: bool) -> void:
	visible = below
	if not below: return
	var key := Vector2i((Vector2(eye.x,eye.z)/STEP).floor())
	if cell == key: return
	cell = key
	var count := 0
	var rng := RandomNumberGenerator.new()
	for z in range(cell.y-RADIUS,cell.y+RADIUS+1):
		for x in range(cell.x-RADIUS,cell.x+RADIUS+1):
			rng.seed = hash(Vector2i(x,z))
			if rng.randf()<.23: continue
			var p := (Vector2(x,z)+Vector2(rng.randf(),rng.randf()))*STEP
			var y: float = geo.height(p)
			if y>-.84: continue
			var size := rng.randf_range(.35,1.38)
			var lift := minf(-y*.80,rng.randf_range(.48,1.45)*size)
			var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled_local(Vector3(size,lift,size))
			var origin := Vector3(p.x,y-.08,p.y)
			multimesh.set_instance_transform(count,Transform3D(basis,origin))
			count += 1
	multimesh.visible_instance_count = count

func _cluster() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/pondweed.gdshader")
	st.set_material(paint)
	var rng := RandomNumberGenerator.new()
	rng.seed = 37
	for i in 11:
		var dir := Vector3.FORWARD.rotated(Vector3.UP,2.39996*i)
		var right := dir.cross(Vector3.UP)
		var stem := dir*rng.randf_range(.05,.29)
		var h := rng.randf_range(.4,1.09)
		var start := i*10
		for j in 5:
			var t := j*.25
			var at := stem+Vector3.UP*lerpf(-.32,h,t)+dir*t*t*.29
			for side in [-1.,1.]:
				st.set_color(Color(.18+.28*t,.48+.36*t,.38+.18*t,t))
				st.add_vertex(at+right*side*(.008+.055*sin(PI*pow(t,1.35))))
			if j<4:
				for k in [0,1,2,2,1,3]: st.add_index(start+j*2+k)
	var pebble_index := 11*10
	for i in 4:
		var centre := Vector3(rng.randf_range(-.77,.77),0.,rng.randf_range(-.76,.76))
		var r := rng.randf_range(.23,.59)
		for j in 7:
			var a := Vector3.RIGHT.rotated(Vector3.UP,j*TAU/7.)
			var b := Vector3.RIGHT.rotated(Vector3.UP,(j+1)*TAU/7.)
			var low := centre-Vector3.UP*.27
			var high := centre+Vector3.UP*r*.48
			for v in [low+a*r,low+b*r,high+a*r*.62,high+a*r*.62,low+b*r,high+b*r*.62,
					high+a*r*.62,high+b*r*.62,centre+Vector3.UP*r*.61]:
				var value := .18+maxf(0.,v.y)*.71+.06*a.z
				st.set_color(Color(value*.80,value,value*.97,0.))
				st.add_vertex(v)
				st.add_index(pebble_index)
				pebble_index += 1
	st.generate_normals()
	return st.commit()
