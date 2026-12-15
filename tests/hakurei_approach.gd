extends SceneTree
const Geography := preload("res://scripts/env/landscape.gd")
const Approach := Geography.Approach
const CENTER := Geography.SHRINE
var failures := 0
var total := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	total+=1
	print("PASS " if ok else "FAIL ",title)
	if not ok: failures+=1

func before(geo: Geography, p: Vector2) -> float:
	var y := geo.atlas_height(p)
	var strength := geo.shrine_weight(p)
	if strength<=0.: return Geography.Scarlet.height(p,y)+geo.hills.height(p)
	var q := p-CENTER
	var cut := (1.-smoothstep(4.,10.,absf(q.x)))*(1.-smoothstep(54.,81.,q.y))
	var ground := geo.temple_floor-clampf(q.y-30.,0.,24.)*.4*cut-.085
	ground-=(1.-smoothstep(.60,1.15,((q-Vector2(11.,-17.))/Vector2(5.3,3.8)).length()))*1.3
	return lerpf(y,ground,strength)+geo.hills.height(p)

func mask_sample(image: Image, p: Vector2) -> Color:
	var rect := Approach.TEXTURE_RECT
	if not rect.has_point(p-CENTER): return Color.BLACK
	var point := (p-CENTER-rect.position)/rect.size*Vector2(image.get_size())
	return image.get_pixelv(Vector2i(point).clamp(Vector2i.ZERO,image.get_size()-Vector2i.ONE))

func route_walk(w: Node, verts: Array[Vector2], name: String) -> bool:
	var first := verts[0]
	var at := Vector3(first.x,0.,first.y)
	at.y=w._camera_floor(at)
	w.pilot.set_mounted(false)
	w.pilot.snap(at,at+Vector3(0.,1.3,-6.))
	w.pilot.grounded=true
	w.pilot.velocity=Vector3.ZERO
	var changes := 0
	var grounded := true
	var biggest_delta := 0.
	for n in range(1,verts.size()):
		var target := verts[n]
		var reached := false
		for j in ceili(verts[n-1].distance_to(target)*30./1.4)+25:
			var feet: Vector3 = w.pilot.position
			var d := target-Vector2(feet.x,feet.z)
			if d.length()<.28:
				reached=true
				break
			w.pilot.yaw=atan2(-d.x,-d.y)
			w.touch_move=Vector2(0.,-1.)
			w._move_player(1./30.)
			changes+=1
			grounded=grounded and w.pilot.grounded and not w.pilot.mounted
			biggest_delta=maxf(biggest_delta,absf(w.pilot.position.y-feet.y))
		if not reached:
			print(name," obstructed before ",target," at ",w.pilot.position)
			w.touch_move=Vector2.ZERO
			return false
	w.touch_move=Vector2.ZERO
	print(name," simulation steps=",changes," max one-step height=",biggest_delta," end=",w.pilot.position)
	return grounded and biggest_delta<.34

func run() -> void:
	var w: Node = load("res://world.tscn").instantiate()
	root.add_child(w)
	w.set_process(false)
	await process_frame
	var geo: Geography = w.geo
	var trail: Curve2D = geo.trail
	var length := trail.get_baked_length()
	var density := 0
	var mask := Approach.MASK.get_image()
	for m in range(63,316):
		var p := trail.sample_baked(length-float(m))
		if p.y<CENTER.y+54.5: continue
		density+=int(mask_sample(mask,p).r>.70)
	print("PAINT solid centerline hits=",density," across the approach")
	check(density>=238,"nearly every meter of the original foot-to-woodland path has continuous material")
	check(mask_sample(mask,CENTER+Vector2(0.,54.6)).r>.96 and mask_sample(mask,CENTER+Vector2(0.,54.6)).b>.8,
		"gravel/stone begins flush at the old bottom step")
	check(mask_sample(mask,CENTER+Vector2(12.,75.)).r==0. and mask_sample(mask,CENTER+Vector2(0.,26.)).r==0.,
		"no paving across side terrain, feet of torii or old courtyard")
	var mat: ShaderMaterial = w.terrain_tiles._material
	check(mat.get_shader_parameter("hakurei_approach_mask")==Approach.MASK and
		mat.get_shader_parameter("hakurei_approach_region")==Vector4(-147.,50.,250.,239.),
		"actual atlas shader uses the verified paint and no extra floating road mesh")
	var max_delta := 0.
	var exact_outside := true
	for z in range(-42,236):
		for x in range(-111,111):
			var q := Vector2(float(x)*.75,float(z)*.75)
			var p := CENTER+q
			var y_before: float = before(geo,p)
			var y_after: float = geo.height(p)
			if Approach.affects(q): max_delta=maxf(max_delta,absf(y_after-y_before))
			else: exact_outside=exact_outside and absf(y_after-y_before)<.006
	print("Foot ramp max changed height=",max_delta)
	check(max_delta>.17 and max_delta<.72 and exact_outside,
		"terrain easing is sub-meter and confined solely to the first 17m at the stair toe")
	check(absf(w._camera_floor(Vector3(2040.,0.,684.12))-geo.temple_floor-Approach.stone_height(54.12))<.13,
		"real camera/walking floor follows the stone landing without a drop or float")
	check(w.shrine.contains_floor(0.,53.7) and absf(w.shrine.ground_height(0.,53.7)+9.386)<.01,
		"original staircase bottom tread and collision are unchanged")
	check(w.shrine.contains_floor(0.,24.8) and absf(w.shrine.ground_height(0.,24.8)-.09)<.01,
		"torii and original paved section remain unchanged")
	var original: Array[Vector2]=[]
	var distance := length-320.
	while distance<length-8.:
		original.append(trail.sample_baked(distance))
		distance+=2.
	original.append(CENTER+Vector2(0.,11.))
	check(route_walk(w,original,"FULL ORIGINAL SWITCHBACK"),"actual grounded rider follows original ~310m route through the new landing, original stair and torii")
	for wing: float in [-5.5,5.5]:
		var side: Array[Vector2] = []
		for z in range(74,33,-2):
			side.append(CENTER+Vector2(wing,z))
		check(route_walk(w,side,"SIDE WALK %+0.1f"%wing),"existing side access remains walkable, outside landing work")
	check(w._at_drum()==false and w.shrines.get_circle("shrine").has("pos"),"no new gameplay events; existing shrine circle still present")
	w.queue_free()
	await process_frame
	await process_frame
	print("APPROACH ",total-failures,"/",total)
	quit(failures)
