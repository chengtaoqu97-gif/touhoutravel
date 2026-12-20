extends SceneTree
## Run with Godot Compatibility for the GPU buffer checks. Headless also
## exercises the pickup logic, material assignments and full lighting cycle.
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		printerr("FAIL ", label)

func run() -> void:
	var w = load("res://world.tscn").instantiate()
	w.audio_enabled = false
	root.add_child(w)
	if w._native_ui: await w.android_ready
	w.set_process(false)
	var gpu := DisplayServer.get_name() != "headless"
	var marks := preload("res://surface_marks.png")
	check(w.terrain_tiles._material.get_shader_parameter("surface_marks") == marks, "terrain detail map")
	if gpu:
		var img := marks.get_image()
		check(img.get_size() == Vector2i(512,512) and img.has_mipmaps(), "filtered detail channels")
	var batch: MultiMesh = w.nature._item_shadows
	check(batch.instance_count == w.items.size(), "only one batch for harvest shadows")
	var pick := -1
	for i in w.items.size():
		var d: Dictionary = w.items[i]
		if d.kind < 4: pick = i
		if gpu:
			var here := batch.get_instance_transform(i).origin
			if d.kind < 4:
				check(here.distance_to(d.node.position) < .04, "shadow at mushroom base")
			else:
				check(here.y < -4000., "no stamp below hanging fruit")
	check(pick >= 0, "mushrooms spawned")
	if pick >= 0:
		var target: Vector3 = w.items[pick].node.position
		w.pilot.position = target + Vector3.BACK
		w.pilot.aiming = Basis.looking_at(target-w.pilot.eye_anchor())
		w.paused = false
		w.suspended = false
		w.cinematic = 0.
		w._interact()
		await process_frame
		check(w.items[pick].node == null, "harvested target")
		if w.items[pick].node == null:
			if gpu: check(batch.get_instance_transform(pick).origin.y < -4000., "removed contact")
			w._grow(pick)
			var regrown: Dictionary = w.items[pick]
			if gpu:
				var p := batch.get_instance_transform(pick).origin
				check(p.distance_to(regrown.node.position)<.04 if regrown.kind<4 else p.y < -4000., "regrowth")
	for profile in ["low","high"]:
		w._configure_visuals(profile)
		if gpu: await RenderingServer.frame_post_draw
		for time in range(0,600,5):
			w.world_time = time
			w._lighting()
			var l = w.lighting
			check(not (l.sun.shadow_enabled and l.moon.shadow_enabled), "one shadow caster")
			var fill: float = l.atmosphere.ambient_light_energy
			check(fill >= .33 and fill < .59, "bounded ambient fill")
	w.queue_free()
	await process_frame
	await process_frame
	print("GPU=",gpu," TOTAL_ERRORS=",errors)
	quit(1 if errors else 0)
