extends SceneTree
# Setting this explicitly prevents ordinary gameplay from opening this test.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var out := OS.get_environment("TEST_OUT")
	if out == "" or OS.get_environment("XDG_DATA_HOME") == "" or not "--native-ui" in OS.get_cmdline_user_args():
		quit(2)
		return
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
	for group in [w.scarlet.near_view,w.scarlet.near_grounds]:
		for n in group.find_children("*","MeshInstance3D",true,false):
			for i in n.mesh.get_surface_count(): print("MAT ",n.mesh.surface_get_material(i).resource_name," -> ",n.get_active_material(i).get_class())
	var viewport := w.get_viewport()
	print("CAPTURE screen=",w.get_window().size," render=",Vector2i(Vector2(w.get_window().size)*viewport.scaling_3d_scale)," profile=",w.visual_budget.profile," tier=",w._perf_tier)
	var points := [
		["estate",w.scarlet,Vector3(19.,13.,78.),Vector3(0.,18.,8.),156.,57.],
		["shrine",w.shrine,Vector3(4.9,2.15,11.2),Vector3(.1,2.7,1.),135.,49.],
		["vault",w.scarlet,Vector3(-14.,5.,40.),Vector3(0.,8.,7.),384.,52.],
	]
	for shot in points:
		var camera: Camera3D = w.cam
		w.world_time=shot[4]
		var focal: Vector3 = shot[1].position + shot[3]
		camera.position=shot[1].position + shot[2]
		camera.fov=shot[5]
		camera.look_at(focal)
		w.scarlet.set_world_time(w.world_time)
		w.scarlet._update_lod()
		for j in 240: w.regional._process(.016)
		w._lighting()
		for i in 4: await RenderingServer.frame_post_draw
		var timings: Array[float]=[]
		for i in 6:
			var t0:=Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			var img: Image=viewport.get_texture().get_image()
			timings.append((Time.get_ticks_usec()-t0)/1000.)
			if i==5:
				img.save_png(out+"/"+shot[0]+".png")
		timings.sort()
		print("SHOT ",shot[0]," ms incl readback=",timings," draws=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," triangles=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	w.queue_free()
	await process_frame
	quit()
