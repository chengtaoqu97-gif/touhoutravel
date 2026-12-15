extends SceneTree
const Site := preload("res://scripts/env/scarlet_site.gd")
const TEST_VOL := preload("res://scripts/env/tree_volumes.gd")
var failed := 0
var count := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	count+=1
	print("PASS " if ok else "FAIL ",title)
	if not ok: failed += 1

func at(w: Node, x: float, z: float, lift := 0.) -> Vector3:
	var p := Vector3(Site.ORIGIN.x+x,0.,Site.ORIGIN.y+z)
	p.y = w._camera_floor(p)+lift
	return p

func model_at(w: Node, x: float, z: float, lift := 0.) -> Vector3:
	return at(w,x*Site.SPAN,z*Site.SPAN,lift)

func walk(w: Node, xz: Vector2, seconds: float) -> float:
	w.pilot.yaw = atan2(-xz.x,-xz.y)
	w.touch_move = Vector2(0.,-1.)
	w.pilot.velocity = Vector3.ZERO
	var start: Vector3 = w.pilot.position
	for i in ceili(seconds*30.): w._move_player(1./30.)
	w.touch_move = Vector2.ZERO
	return start.distance_to(w.pilot.position)

func walk_full_trail(w: Node) -> bool:
	var endpoint: Vector2 = Site.PATH.back()
	var p := at(w,endpoint.x,endpoint.y)
	w.pilot.set_mounted(false)
	w.pilot.snap(p,p+Vector3(0.,1.15,-1.))
	w.pilot.grounded = true
	var points: Array = Site.PATH.duplicate()
	points.reverse()
	points.append(Vector2(0.,46.75*Site.SPAN))
	var count_steps := 0
	var stable := true
	for goal: Vector2 in points:
		var distance := Vector2(w.pilot.position.x,w.pilot.position.z).distance_to(Site.ORIGIN+goal)
		var reached := false
		for _step in ceili(distance*30./1.35)+24:
			var feet: Vector3 = w.pilot.position
			var v := Site.ORIGIN+goal-Vector2(feet.x,feet.z)
			if v.length()<.24:
				reached=true
				break
			w.pilot.yaw=atan2(-v.x,-v.y)
			w.touch_move=Vector2(0.,-1.)
			w._move_player(1./30.)
			count_steps+=1
			stable=stable and w.pilot.grounded and not w.pilot.mounted
		if not reached:
			print("Stopped approaching path point ",goal," feet ",w.pilot.position)
			w.touch_move=Vector2.ZERO
			return false
	w.touch_move=Vector2.ZERO
	print("CONTINUOUS WALK steps=",count_steps," final=",w.pilot.position)
	return stable and w.pilot.position.z<Site.ORIGIN.y+47.*Site.SPAN

func run() -> void:
	var w: Node = load("res://world.tscn").instantiate()
	root.add_child(w)
	w.set_process(false)
	await process_frame
	var house: Node3D = w.land.get_node_or_null("ScarletMansionExterior")
	if not house:
		check(false,"replacement exists in actual world")
		quit(1)
		return
	house.set_process(false)
	check(w.land.find_children("ScarletMansionExterior","Node3D",true,false).size()==1,
		"exactly one exterior replacing the old lake placeholder")
	check(is_equal_approx(house.position.x,370.) and is_equal_approx(house.position.z,-1880.) and w.geo.area(Site.ORIGIN)=="lake",
		"estate relocated to higher ground within Misty Lake region")
	check(absf(house.original_anchor.y-Site.DECK)<1.0 and is_equal_approx(house.position.y,Site.DECK),
		"deck matches existing dry hillside rather than water height")
	check(house.near_view!=null and house.far_view!=null and house.mesh_bounds.size.y>70. and house.mesh_bounds.size.x>82.,
		"palace-scale detail and distant meshes imported (over 82m wide, 70m tall)")
	check(house.near_grounds!=null and house.far_grounds!=null and house.near_grounds.scale==Site.GROUNDS_SCALE,
		"both garden LODs retain the wider layout and human-height walls")
	check(house.near_view.scale==Site.MANSION_SCALE and house.far_view.scale==Site.MANSION_SCALE,
		"both mansion LODs share a single author-space scale")
	check(is_instance_valid(house.motion) and house.motion.get_node("ClockTowerMotion").scale==Site.MANSION_SCALE and
		house.motion.get_node("CourtyardWaterMotion").scale==Site.GROUNDS_SCALE,
		"clock and fountain use the matching mansion and courtyard transforms")
	check(house._colliders.pieces.size()>120,"detailed walls, archways, roofs and turrets have local convex collision")

	check(house.get_node_or_null("WalledFoundation")==null and not house.has_node("LevelCourtyardDeck"),
		"no tall old cuboid; one chamfered deck on real terrain")
	check(not house.has_node("StoneTerraceEdging") and not house.has_node("LakeBankApproach"),
		"outer gray edge and separate approach overlay removed")
	check(house.near_view.find_children("*","MeshInstance3D",true,false).size()>0 and
		house.get_parent()==w.land,
		"mansion sits in actual exploration scene, not an interior or gallery")
	var shader_uniform: Variant = w.terrain_tiles._material.get_shader_parameter("scarlet_terrace")
	check(shader_uniform==Vector3(Site.ORIGIN.x,Site.ORIGIN.y,Site.DECK),
		"GPU grade receives same center and height as world")
	var far_change := false
	for z in range(-2100,1350,23):
		for x in range(-2250,1350,23):
			if not Site.GRADE_ENVELOPE.has_point(Vector2(x,z)-Site.ORIGIN):
				var uv := Vector2(x,z)
				far_change = far_change or absf(w.geo.height(uv)-w.geo.atlas_height(uv))>.00004
	check(not far_change,"23k+ sampled lake/river/forest plains elevations unchanged outside site")
	var forest_origin: Vector2 = w.geo.forest_entry
	var lake_spawn: Vector2 = w.geo.lake_spawn
	var rut: Vector2 = w.combat.rumia.Routine.shore_site(w.geo)
	var untouched := true
	for uv in [forest_origin,lake_spawn,rut,Vector2(-130.,400.),Vector2(83.,-1320.),Vector2(-2710.,960.)]:
		untouched = untouched and w.geo.height(uv)==w.geo.atlas_height(uv)
	check(untouched,"forest start, lake spawn, Rumia route and lake datum unchanged")
	var minimum_dry := INF
	var minimum_deck_raw := INF
	var maximum_deck_raw := -INF
	var edge_delta := 0.
	var unmodified_water := true
	var old_site_unchanged := true
	for z in range(-105,151):
		for x in range(-120,121):
			var q := Vector2(x,z)
			var location := Site.ORIGIN+q
			var actual_raw: float = w.geo.atlas_height(location)
			var actual: float = w.geo.height(location)
			if Site.GRADE_ENVELOPE.has_point(q):
				minimum_dry=minf(minimum_dry,actual_raw)
			if Site.on_deck(location):
				minimum_deck_raw=minf(minimum_deck_raw,actual_raw)
				maximum_deck_raw=maxf(maximum_deck_raw,actual_raw)
				edge_delta=maxf(edge_delta,absf(actual-Site.DECK))
			if actual_raw < 2.5: unmodified_water=unmodified_water and actual_raw==actual
			var previous := Site.PREVIOUS_ORIGIN+q
			if absf(q.x)<80 and q.y>=-35. and q.y<=90.:
				old_site_unchanged=old_site_unchanged and w.geo.atlas_height(previous)==w.geo.height(previous)
	print("MIN RAW DRY ",minimum_dry," FIELD MIN/MAX ",minimum_deck_raw,"/",maximum_deck_raw)
	check(minimum_dry>12.,"whole terrace grade apron remains on naturally high dry ground")
	check(unmodified_water,"lake-adjacent terrain at/below 2.5 m receives no local grading")
	check(old_site_unchanged,"no old terrace or sculpting left at prior lakeshore coordinates")
	check(maximum_deck_raw-minimum_deck_raw<8.3 and edge_delta<=Site.GRADE_DROP+.002,
		"the already gently sloped terrain meets the deck without a perimeter wall")
	check(w.geo.atlas_height(Site.ORIGIN+Vector2(4.,Site.FRONT))>18.0 and w.geo.area(Site.ORIGIN+Vector2(0.,Site.FRONT+5.))=="lake",
		"gate and new track start on high real land in the same region")
	var biggest_slope := 0.
	var min_bed := INF
	var continuous_paint := true
	var g_mat: ShaderMaterial = w.terrain_tiles._material
	var mask: Texture2D = g_mat.get_shader_parameter("scarlet_trail_mask")
	var mask_image := mask.get_image()
	var mask_size := Vector2(mask_image.get_size())
	var blend: Variant = g_mat.get_shader_parameter("scarlet_trail_region")
	check(blend==Vector4(Site.TRAIL_RECT.position.x,Site.TRAIL_RECT.position.y,Site.TRAIL_RECT.size.x,Site.TRAIL_RECT.size.y),
		"terrain shader reads the exact tested path footprint")
	check(w.land.has_node("ScarletShoreTrailhead"),"one unobtrusive marker identifies the lakeshore trailhead")
	for i in Site.PATH.size()-1:
		var a: Vector2 = Site.PATH[i]
		var b: Vector2 = Site.PATH[i+1]
		for j in 21:
			var p := a.lerp(b,float(j)/20.)
			var next := a.lerp(b,float(j+1)/20.) if j<20 else b
			var world := at(w,p.x,p.y)
			var uv := (p-Site.TRAIL_RECT.position)/Site.TRAIL_RECT.size
			var px := Vector2i((uv*mask_size).floor()).clamp(Vector2i.ZERO,Vector2i(mask_size)-Vector2i.ONE)
			if p.y > Site.FRONT+.90 and i<Site.PATH.size()-1:
				continuous_paint=continuous_paint and mask_image.get_pixelv(px).r>.37
			var across := a.direction_to(b).orthogonal()*2.65
			for y in [-1.,0.,1.]:
				var terrain: float = w.geo.atlas_height(Site.ORIGIN+p+across*y)
				min_bed=minf(min_bed,terrain)
			var world_next := at(w,next.x,next.y)
			if j<20: biggest_slope=maxf(biggest_slope,absf(world_next.y-world.y)/p.distance_to(next))
			if w._walk_blocked(world) or world.y<.05: biggest_slope=INF
	print("GRADE ",biggest_slope," minimum undisturbed beach trail height ",min_bed)
	check(continuous_paint,"one continuous soft-edged gravel stamp from lake bank to gate")
	check(min_bed>1.72,"whole paved width lies on existing dry terrain, no water grading")
	check(biggest_slope < .18,"walkable ascending path stays below 18% sampled grade")
	var unclipped := true
	var side_trees := 0
	var tall_near := 0
	var high_near := 0.
	var grove_near := 0
	var grove_far := 0
	var gate_interior_clear := true
	for lod in [false,true]:
		var spacing: float = w.regional.far_step if lod else w.regional.CLOSE_STEP
		var grid := Vector2i(((Site.ORIGIN - w.regional.WORLD_MIN)/spacing).floor())
		for z in range(-8,9):
			for x in range(-8,9):
				var tree: RefCounted = w.regional._tree(grid.x+x,grid.y+z,lod)
				if not tree: continue
				side_trees+=1
				var crown := Vector2(tree.origin.x,tree.origin.z)
				var q := crown-Site.ORIGIN
				gate_interior_clear=gate_interior_clear and not (absf(q.x)<10.*Site.SPAN and q.y>Site.FRONT-7.*Site.SPAN and q.y<Site.FRONT+44.)
				if Site.grove(crown)>.25:
					if lod:
						grove_far+=1
					else:
						grove_near+=1
						var h: float = tree.scale3.y
						high_near=maxf(high_near,h)
						tall_near+=int(h>=19.)
				unclipped = unclipped and not Site.excludes_tree(crown,tree.scale3.x*(.52 if lod else .53))
	check(unclipped and side_trees>10,"no regional trees inside garden or gate corridor; nearby forest still present")
	print("GROVE near=",grove_near," high=",high_near," tall=",tall_near," far=",grove_far)
	check(grove_near>=20 and tall_near>=10 and high_near>23. and grove_far>=2,
		"the added mature forest is visible around the exterior in both LODs")
	check(gate_interior_clear and Site.grove(Site.ORIGIN+Vector2(14.,49.)*Site.SPAN)==0.,
		"new trees do not enter the gate approach or occupy the front sightline")
	check(not Site.excludes_tree(Site.ORIGIN+Vector2(-78.,-25.),17.5),
		"obstruction mask does not erase nearby unrelated growth")
	check(w._solid_scenery(model_at(w,15.,49.1)) and not w._solid_scenery(model_at(w,0.,49.1)),
		"front wall solid, human-scale central gate remains open")
	check(w._solid_scenery(model_at(w,1.82,48.1,.8)) and
		not w._solid_scenery(model_at(w,1.25,48.1,.8)),
		"open iron leaves have a collision strip without blocking the central aisle")
	check(w._solid_scenery(model_at(w,0.,32.6)) and not w._solid_scenery(model_at(w,5.0,32.6)),
		"fountain has a solid center and room to circle")
	check(w._solid_scenery(model_at(w,0.,11.2)) and not w._solid_scenery(model_at(w,0.,13.)),
		"closed façade prevents interior walk-through")
	check(absf((model_at(w,0.,14.).y-model_at(w,0.,19.).y)-1.08*Site.SPAN)<.01,
		"stair floor matches visible enlarged entrance treads")
	for x in [13.,30.,-30.]:
		check(house.contact(model_at(w,x,54.,.62),model_at(w,x,43.,.62),.33).w<1.,
			"low flight swept front obstruction at author x=%.2f"%x)
	check(house.contact(model_at(w,0.,54.,.62),model_at(w,0.,43.,.62),.33)==TEST_VOL.MISS,
		"low flight can cross the open gate and hedge arch")
	check(house.contact(model_at(w,15.,56.,7.),model_at(w,15.,42.,7.),.33)==TEST_VOL.MISS,
		"broom clears the wall while remaining well above it")
	check(house.contact(model_at(w,0.,32.6,5.),model_at(w,0.,32.6,.1),.33).y>.99,
		"descending broom cannot sink into fountain water or stone")
	check(house.contact(model_at(w,36.,49.,1.),model_at(w,36.,46.,1.),.33).w<1.,
		"broom cannot slip through diagonal chamfered fence junctions")
	var crown_y := 37.0*Site.SPAN
	check(house.contact(model_at(w,0.,16.,crown_y),model_at(w,0.,0.,crown_y),.33).w<1.,
		"high flight clips against the clock-tower roof where solid")
	check(house.contact(model_at(w,17.,16.,crown_y),model_at(w,17.,-6.,crown_y),.33)==TEST_VOL.MISS,
		"no invisible AABB barrier beside the clock roof")
	check(house.contact(model_at(w,24.,5.12,40.),model_at(w,24.,5.12,26.),.33).w<1.,
		"descending broom hits the outer pitched roof")
	check(house.contact(model_at(w,0.,17.,5.),model_at(w,0.,12.2,5.),.33)==TEST_VOL.MISS,
		"center arch clearance is preserved beneath the front portico")
	check(walk_full_trail(w),"actual grounded rider can walk from lakeshore to inside enlarged front gate")
	var rider_start := model_at(w,0.,53.)
	w.pilot.set_mounted(false)
	w.pilot.snap(rider_start,rider_start+Vector3(0.,1.15,-12.))
	w.pilot.grounded=true
	var into := walk(w,Vector2(0.,-1.),5.0)
	print("WALK Gate ",into," ",w.pilot.position)
	check(into>4. and w.pilot.position.z<Site.ORIGIN.y+48.4*Site.SPAN,
		"actual rider motion walks from shore through gate")
	rider_start=model_at(w,12.,52.)
	w.pilot.snap(rider_start,rider_start+Vector3(0.,1.15,-12.))
	w.pilot.grounded=true
	walk(w,Vector2(0.,-1.),4.0)
	check(w.pilot.position.z >= Site.ORIGIN.y+49.46*Site.SPAN,
		"actual rider motion cannot pass through the brick wall")
	rider_start=model_at(w,0.,20.)
	w.pilot.snap(rider_start,rider_start+Vector3(0.,1.15,-12.))
	w.pilot.grounded=true
	walk(w,Vector2(0.,-1.),10.0)
	print("WALK Stair ",w.pilot.position)
	check(w.pilot.position.y>Site.DECK+1.07*Site.SPAN and w.pilot.position.z>Site.ORIGIN.y+11.4*Site.SPAN and w.pilot.position.z<Site.ORIGIN.y+12.1*Site.SPAN,
		"actual walking climbs entry stair but cannot enter")
	w.cam.global_position = house.global_position+Vector3(0.,18.,65.)*Site.SPAN
	house._update_lod()
	check(house.near_view.visible and not house.far_view.visible and house.near_grounds.visible and not house.far_grounds.visible and house.motion.fountain.visible,
		"near façades, grounds and moving water render together at walking range")
	w.cam.global_position = house.global_position+Vector3(0.,80.,240.)*Site.SPAN
	house._update_lod()
	check(house.far_view.visible and not house.near_view.visible and house.far_grounds.visible and not house.near_grounds.visible and not house.motion.fountain.visible,
		"only lightweight meshes and clock render across lake")
	w.cam.global_position = house.global_position+Vector3(0.,18.,175.)*Site.SPAN
	house._update_lod()
	check(house.far_view.visible,"shared LOD hysteresis keeps silhouettes stable")
	w._build("lake")
	check(w.land.find_children("ScarletMansionExterior","Node3D",true,false).size()==1,"no duplicate after lake re-entry")
	w.queue_free()
	await process_frame
	await process_frame
	print("SCARLET ",count-failed,"/",count)
	quit(failed)
