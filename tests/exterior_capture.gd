extends SceneTree
## For A/B comparison across revisions, set TEST_OUT (a fresh directory),
## XDG_DATA_HOME, READS=5 and PICK=approach,moon,chase,lanepath,west,stairnight.
## Use --fixed-fps 60 --resolution 1920x1080 -- --native-ui in both runs.
## Frame timings include GPU readback; these are not native gameplay FPS.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var out := OS.get_environment("TEST_OUT")
	if out == "" or OS.get_environment("XDG_DATA_HOME") == "" or not "--native-ui" in OS.get_cmdline_user_args():
		quit(2)
		return
	seed(4201925)
	var voyage: Node = root.get_node("Voyage")
	if FileAccess.file_exists(voyage.CONFIG):
		push_error("Use a fresh empty XDG_DATA_HOME for comparison.")
		quit(2)
		return
	preload("res://scripts/mobile/prologue_manga.gd").mark_seen()
	var w: Node = load("res://world.tscn").instantiate()
	root.add_child(w)
	await w.android_ready
	w.set_process(false)
	w.api.hide()
	var viewport := w.get_viewport()
	print("CAPTURE screen=",w.get_window().size," render=",Vector2i(Vector2(w.get_window().size)*viewport.scaling_3d_scale)," profile=",w.visual_budget.profile," tier=",w._perf_tier)
	var points := [
		["approach",w.shrine,Vector3(.3,1.81,15.5),Vector3(0.,2.77,1.32),153.,41.5],
		["moon",w.shrine,Vector3(.3,1.81,15.5),Vector3(0.,2.77,1.32),502.,41.5],
		["chase",w.shrine,Vector3(.0,.0,35.70),Vector3(0.,2.29,19.9),143.,58.],
		["path",w.shrine,Vector3(.0,.0,9.8),Vector3(0.,2.49,.14),145.,57.],
		["east",w.shrine,Vector3(24.,23.,44.),Vector3(-3.,1.75,11.5),138.,55.],
		["west",w.shrine,Vector3(-28.,25.5,40.),Vector3(3.4,1.4,11.5),153.,54.],
		["upper",w.shrine,Vector3(1.25,1.35,33.1),Vector3(-.8,2.48,19.1),135.,54.],
		["lanepath",w.shrine,Vector3(1.82,1.16,35.6),Vector3(-3.,3.15,12.),160.,46.],
		["front",w.shrine,Vector3(.21,1.65,11.4),Vector3(0.,2.67,.1),153.,44.],
		["night",w.shrine,Vector3(.21,1.65,11.4),Vector3(0.,2.67,.1),507.,44.],
		["hill",w.shrine,Vector3(1.0,-7.85,54.7),Vector3(-.15,2.38,22.8),139.,37.],
		["step",w.shrine,Vector3(.45,-2.28,40.1),Vector3(.17,2.85,22.8),153.,45.],
		["stairnight",w.shrine,Vector3(.45,-2.28,40.1),Vector3(.17,2.85,22.8),512.,45.],
		["torii",w.shrine,Vector3(-1.22,.92,32.65),Vector3(.62,2.08,19.1),136.,59.],
		["bird",w.shrine,Vector3(-24.2,21.6,45.5),Vector3(2.,1.5,11.),140.,52.],
		["lantern",w.shrine,Vector3(1.7,1.48,7.94),Vector3(2.6,1.75,4.35),136.,64.],
		["walk",w.shrine,Vector3(.6,1.76,18.92),Vector3(.42,2.5,.1),117.,43.],
		["gate",w.scarlet,Vector3(-6.,2.1,87.),Vector3(1.,5.2,70.),156.,56.],
		["court",w.scarlet,Vector3(-18.,3.2,49.),Vector3(1.7,6.2,30.),147.,57.],
		["nave",w.scarlet,Vector3(-11.,3.1,29.),Vector3(-6.,5.8,16.),155.,60.],
		["route",w.scarlet,Vector3(-4.,1.7,89.5),Vector3(0.,2.3,76.),143.,55.],
		["stone",w.shrine,Vector3(-2.6,1.6,20.),Vector3(-.7,1.45,8.),135.,51.],
		["roof",w.shrine,Vector3(-8.6,7.7,10.7),Vector3(-1.,3.5,1.),135.,47.],
		["pond",w.scarlet,Vector3(-136.,-20.,191.),Vector3(-199.,-23.,244.),146.,48.],
		["estate",w.scarlet,Vector3(19.,13.,78.),Vector3(0.,18.,8.),156.,57.],
		["shrine",w.shrine,Vector3(4.9,2.15,11.2),Vector3(.1,2.7,1.),135.,49.],
		["pier",w.scarlet,Vector3(-6.98,2.54,25.65),Vector3(-5.07,1.70,22.6),122.,49.],
		["grass",w.scarlet,Vector3(-10.7,1.,25.9),Vector3(-14.2,.46,18.5),125.,49.],
		["player",w.scarlet,Vector3(0.,0.,81.),Vector3(0.,1.55,73.),118.,49.],
		["foot",w.scarlet,Vector3(5.52,.77,82.),Vector3(3.2,.87,77.8),123.,48.],
		["vault",w.scarlet,Vector3(-14.,5.,40.),Vector3(0.,8.,7.),384.,52.],
	]
	for shot in points:
		var pick := OS.get_environment("PICK")
		if not pick.is_empty() and not shot[0] in pick.split(","): continue
		var camera: Camera3D = w.cam
		w.world_time=shot[4]
		# The real cloud roll is independent of the global seed. Hold both tests on clear days.
		w.clouds.last_time = w.world_time
		w.clouds.roll(0.)
		w.clouds.density = 0.
		w.clouds.advance(w.world_time,0.)
		var focal: Vector3 = shot[1].position + shot[3]
		camera.position=shot[1].position + shot[2]
		camera.fov=shot[5]
		camera.look_at(focal)
		w.pilot.visible=false
		if shot[0] in ["chase","path","player"]:
			var foot: Vector3 = camera.position
			foot.y = w._camera_floor(foot)
			w.pilot.visible=true
			w.pilot.set_mounted(false)
			w.pilot.snap(foot,focal)
			w._set_perspective(false)
		w.scarlet.set_world_time(w.world_time)
		w.scarlet._update_lod()
		for j in 240: w.regional._process(.016)
		w.terrain_tiles._update_tiles()
		w.meadow.prime(camera.position)
		w._lighting()
		for i in 2: await RenderingServer.frame_post_draw
		var timings: Array[float]=[]
		var count := maxi(1,int(OS.get_environment("READS")))
		for i in count:
			var t0:=Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			var img: Image=viewport.get_texture().get_image()
			timings.append((Time.get_ticks_usec()-t0)/1000.)
			if i==count-1:
				img.save_png(out+"/"+shot[0]+".png")
		timings.sort()
		print("SHOT ",shot[0]," ms incl readback=",timings," draws=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," triangles=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	w.queue_free()
	await process_frame
	quit()
