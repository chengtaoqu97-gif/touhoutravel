extends SceneTree
const Geography := preload("res://scripts/env/landscape.gd")
const Houses := preload("res://scripts/env/shrine.gd")
const G := Geography.ShrineHills
var failures := 0
var total := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	total+=1
	print("PASS " if ok else "FAIL ", title)
	if not ok: failures+=1

func original(geo: Geography, p: Vector2) -> float:
	var base:=geo.atlas_height(p)
	var t:=geo.shrine_weight(p)
	if t<=0.: return Geography.Scarlet.height(p,base)
	var v:=p-Geography.SHRINE
	var stair:=(1.-smoothstep(4.,10.,absf(v.x)))*(1.-smoothstep(54.,81.,v.y))
	var y:=geo.temple_floor-clampf(v.y-30.,0.,24.)*.4*stair-.085
	y-=(1.-smoothstep(.60,1.15,((v-Vector2(11.,-17.))/Vector2(5.3,3.8)).length()))*1.3
	return lerpf(base,y,t)

func step_all_the_way(w: Node) -> bool:
	var p:Vector3=w.geo.point(G.CENTER+Vector2(0.,78.))
	p.y=w._camera_floor(p)
	w.pilot.set_mounted(false)
	w.pilot.snap(p,p+Vector3(0.,1.4,-14.))
	w.pilot.grounded=true
	w.pilot.yaw=0.
	w.pilot.velocity=Vector3.ZERO
	w.touch_move=Vector2(0.,-1.)
	var grounded := true
	for n in 1500:
		w._move_player(1./30.)
		grounded=grounded and w.pilot.grounded and not w.pilot.mounted
		if w.pilot.position.z<G.CENTER.y+8.:
			w.touch_move=Vector2.ZERO
			print("WALK shrine route steps=",n," ended ",w.pilot.position)
			return grounded and w.pilot.position.y>w.geo.temple_floor
	w.touch_move=Vector2.ZERO
	print("Walk obstructed ",w.pilot.position)
	return false

func run() -> void:
	var w: Node = load("res://world.tscn").instantiate()
	root.add_child(w)
	w.set_process(false)
	await process_frame
	var geo: Geography = w.geo
	check(G.CENTER==Geography.SHRINE and w.shrine.position==Vector3(2040.,geo.temple_floor,630.)
		and absf(geo.temple_floor-109.19013977)<.03,"existing shrine, elevated eastern coordinate and height preserved")
	check(w.shrine.get_script()==Houses and geo.area(G.CENTER)=="shrine","actual Hakurei Shrine scene still owns landmark")
	var region := G.ENVELOPE
	var expected := Vector4(region.position.x,region.position.y,region.size.x,region.size.y)
	var mat: ShaderMaterial = w.terrain_tiles._material
	check(mat.get_shader_parameter("hakurei_region")==expected and mat.get_shader_parameter("hakurei_hills")==G.ATLAS
		and is_equal_approx(float(mat.get_shader_parameter("hakurei_max_delta")),G.MAX_DELTA),
		"CPU movement and atlas renderer use the same exact local relief bytes")
	var ground_unchanged := true
	for x in range(-55,58):
		for z in range(-65,76):
			var p := G.CENTER+Vector2(x,z)
			if not Geography.Approach.affects(p-G.CENTER):
				ground_unchanged=ground_unchanged and absf(geo.height(p)-original(geo,p))<.006
	check(ground_unchanged,"13k+ plateau, all old stair treads, side wings and pond samples outside the new foot landing preserved")
	var trace_delta := 0.
	for xy in geo.data.line:
		var p := Vector2(xy[0],xy[1])
		for offset in [Vector2.ZERO,Vector2(2.,2.),Vector2(-2.,-2.)]:
			if not Geography.Approach.affects(p+offset-G.CENTER):
				trace_delta=maxf(trace_delta,absf(geo.height(p+offset)-original(geo,p+offset)))
	check(trace_delta<.006,"all authored travel routes retain masked grade outside the toe landing")
	var references := [geo.lake_spawn,geo.forest_entry,Geography.Scarlet.ORIGIN,Vector2(-5370.,-4960.),Vector2(-30.,-800.)]
	var untouched := true
	for p in references:
		for dx in range(-70,71,5):
			for dz in range(-70,71,5):
				var xy: Vector2 = p+Vector2(dx,dz)
				untouched=untouched and absf(geo.height(xy)-original(geo,xy))<.006
	check(untouched,"forest, lakes, Scarlet grounds and Youkai Mountain heights remain untouched")
	var open_view := true
	for row in range(20,201,8):
		for x in range(-650,-75,8):
			var p:=G.CENTER+Vector2(x,row)
			open_view=open_view and geo.hills.height(p)<.006
	check(open_view and geo.height(G.CENTER+Vector2(-650.,88.))<geo.temple_floor-45.,
		"southwestern lookout retains its open down-valley drop, not a 360° wall")
	var peak := -INF
	var max_normal_grad := 0.
	var north_count := 0
	for z in range(-860,-94,4):
		for x in range(-650,536,4):
			var p := G.CENTER+Vector2(x,z)
			var y: float = geo.height(p)
			peak=maxf(peak,y)
			north_count+=int(geo.hills.height(p)>85.)
			var h: float = geo.hills.height(p)
			max_normal_grad=maxf(max_normal_grad,maxf(absf(geo.hills.height(p+Vector2(1.,0.))-h),absf(geo.hills.height(p+Vector2(0.,1.))-h)))
	print("PEAK absolute ",peak," broad north steepness ",max_normal_grad," samples rising >85m ",north_count)
	check(north_count>3000 and peak>280. and peak<630.,"broad asymmetric ridge rises behind the shrine and merges with existing east relief")
	check(max_normal_grad<2.1,"raised hillside blends continuously without abrupt walls or trenches")
	check(geo.hills.height(G.CENTER+Vector2(2.,-360.))>140. and geo.hills.height(G.CENTER+Vector2(-228.,-229.))>35.,
		"north and northwest layered shoulders frame the shrine")
	var rear_wood := 0
	var conifers := 0
	var tallest := 0.
	var tree_well_clear := true
	for far in [false,true]:
		var step:float=w.regional.far_step if far else w.regional.CLOSE_STEP
		var grid := Vector2i(((G.CENTER - w.regional.WORLD_MIN)/step).floor())
		for z in range(-ceili(630./step),ceili(150./step)):
			for x in range(-ceili(490./step),ceili(490./step)):
				var tree: RefCounted=w.regional._tree(grid.x+x,grid.y+z,far)
				if not tree:continue
				var p := Vector2(tree.origin.x,tree.origin.z)
				var q := p-G.CENTER
				if q.y>15. and q.y<82. and absf(q.x)<5.:
					tree_well_clear=false
				if not far and geo.hills.woodland(p)>.22:
					rear_wood+=1
					tallest=maxf(tallest,tree.scale3.y)
					conifers+=int(tree.species==1)
	print("WOODLAND rear trees ",rear_wood," evergreen ",conifers," tallest ",tallest)
	check(rear_wood>=350 and conifers>=95 and tallest>20.,"volumetric cedar and broadleaf forest surrounds the north/east slopes")
	check(tree_well_clear,"no trunk blocks the shrine entry or stairs")
	var sacred_open := true
	var close_woods: PackedVector3Array = w.hakurei_woodland
	for p: Vector3 in close_woods:
		var q := Vector2(p.x,p.z)-G.CENTER
		sacred_open=sacred_open and (q.y < -76. or q.x>100.)
		sacred_open=sacred_open and geo.path_distance(Vector2(p.x,p.z))>=7.5
	print("IMMEDIATE TREES ",close_woods.size()," all outside protected zone ",sacred_open)
	check(close_woods.size()>=75 and sacred_open,"3D grove is present immediately without waiting for forest streaming")
	var dressing: Node3D = w.shrine.get_node("HakureiGrove")
	var batch_count := 0
	var open_axis := true
	var triangles := 0
	for node: MultiMeshInstance3D in dressing.get_children():
		var batch := node.multimesh
		batch_count += 1
		triangles += int(batch.mesh.surface_get_array_index_len(0)/3.) * batch.instance_count
	var generator := preload("res://scripts/env/shrine_grove.gd").new()
	var layout := generator.placements()
	for group: String in layout:
		for transform: Transform3D in layout[group]:
			var p := transform.origin
			var tree := group=="cedars" or group=="camellias"
			var margin := 4.2 if tree else (2.2 if p.z<29. else 3.5)
			open_axis = open_axis and (p.z<0. or absf(p.x)>margin)
	check(batch_count==4 and triangles<80000, "garden fits four batches under 80k source triangles")
	check(open_axis and dressing.find_children("*","Light3D",true,false).is_empty()
		and dressing.find_children("*","CollisionObject3D",true,false).is_empty(),
		"new plantings clear the walk axis and add no lights or physics bodies")
	check(w.shrines.get_circle("shrine").pos.distance_to(geo.point(G.CENTER+Vector2(0.,48.))+Vector3.UP*.12)<.02,
		"shrine's existing magic circle remains anchored at its original coordinates")
	var actions: Array[String] = []
	for spot in w.places:
		actions.append(str(spot.action))
	check("bell" in actions and "offer" in actions and "visit" in actions,"bell, offering and residence-event entrance preserved")
	check(step_all_the_way(w),"actual grounded movement reaches the courtyard through the original stairs and torii")
	check(w._at_drum()==false,"entry path does not trigger the drum activity unexpectedly")
	var d: Vector3 = w.shrine.to_global(Houses.DRUM)
	w.pilot.position=d
	check(w._at_drum(),"existing shrine drum interaction remains reachable")
	w._build("shrine")
	var required := ["forest","lake","shrine","scarlet_gate","mountain"]
	var linked: bool = w.shrines.circles.size()==required.size()
	for id: String in required:
		linked=linked and not w.shrines.get_circle(id).is_empty()
	check(w.geo.area(Vector2(w.pilot.position.x,w.pilot.position.z))=="shrine" and linked,
		"shrine route re-entry and linked circles remain available")
	w.queue_free()
	await process_frame
	await process_frame
	print("HAKUREI ",total-failures,"/",total)
	quit(failures)
