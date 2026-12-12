extends SceneTree
const Flow = preload("res://scripts/env/flight_atmosphere.gd")
const Nature = preload("res://scripts/env/nature.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func _initialize() -> void:
	Flow.clear()
	var p := Vector3.ZERO
	for i in 60:
		p+=Vector3.RIGHT*.5
		Flow._wake(1./60.,p,Vector3.RIGHT*30.,true)
	check(Flow.tail.x<Flow.elbow.x and Flow.elbow.x<p.x and Flow.strength>.95,"wake trails the broom")
	for i in 8:
		p+=Vector3.BACK*.5
		Flow._wake(1./60.,p,Vector3.BACK*30.,true)
	check((p-Flow.elbow).cross(Flow.elbow-Flow.tail).length()>1.,"wake follows a turn")
	Flow._wake(.05,p,Vector3.ZERO,true)
	check(Flow.strength>.4 and Flow.strength<.95,"braking leaves a fading wake")
	Flow._wake(.02,p+Vector3.UP*100.,Vector3.UP*50.,true)
	check(Flow.strength==0. and Flow.tail==Flow.elbow,"warp does not sweep a phantom gust across the map")
	Flow.clear()
	var grove:=Nature.new()
	for low in [true,false]:
		grove.compact=low
		for kind in 7:
			var tree:=grove._tree_mesh(kind,0)
			var a:=tree.surface_get_arrays(1)
			var uv: PackedVector2Array=a[Mesh.ARRAY_TEX_UV2]
			var tips:=0
			var valid:=not uv.is_empty()
			for v in uv:
				valid=valid and v.x==1.
				tips+=int(v.y==1.)
			check(valid and tips>0 and tips<uv.size(),"open sprays and separate tip weights for kind %d, compact %s"%[kind,str(low)])
	grove.free()
	quit(1 if failures else 0)
