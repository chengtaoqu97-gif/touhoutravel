extends SceneTree
## Use a scratch XDG_DATA_HOME and the real GLES renderer (not --headless).
## Resume a saved annex through the real Android startup overlay.
const Prologue = preload("res://scripts/mobile/prologue_manga.gd")
var fails := 0
var count := 0

func _initialize() -> void:
	run.call_deferred()

func check(p: bool, label: String) -> void:
	print("PASS " if p else "FAIL ",label)
	count += 1
	if not p: fails += 1

func run() -> void:
	var home := OS.get_environment("XDG_DATA_HOME")
	var voyage := root.get_node("Voyage")
	if home.is_empty() or FileAccess.file_exists(voyage.CONFIG) or FileAccess.file_exists(voyage._path(1)) or DisplayServer.get_name() == "headless":
		push_error("Requires a fresh XDG_DATA_HOME and a drawable GLES window")
		quit(2)
		return
	Prologue.mark_seen()
	voyage.launched = true
	voyage.select(1)
	var checkpoint := {
		"region":"lake", "location":[370.,0.,-1859.1], "mounted":false,
		"world_time":206., "world_day":3, "items":[7,2,0,0], "scarlet_interior":true, "scarlet_room":"library",
		"quest_flags":{"meiling_defeated":true,"patchouli_comic":true}
	}
	check(voyage.write_slot(1,JSON.stringify(checkpoint)),"seed independent old indoor slot")
	var boot := (load("res://android_boot.tscn") as PackedScene).instantiate()
	root.add_child(boot)
	current_scene = boot
	check(root.disable_3d,"boot hides exterior before first rendered frame")
	var world: Node
	for i in 480:
		await process_frame
		if is_instance_valid(current_scene) and current_scene.has_signal("android_ready"):
			world = current_scene
			break
	check(is_instance_valid(world),"real native loader creates World")
	if not is_instance_valid(world):
		quit(1)
		return
	# The async startup must clear its own pending flag, not the independent
	# library gate. Keep the overlay handle only for verifying its lifecycle.
	var saw_overlap := false
	for i in 480:
		await process_frame
		if world.boot_render_pending and is_instance_valid(world.mansion_visit) and root.disable_3d:
			saw_overlap = true
		if not is_instance_valid(boot): break
	check(saw_overlap,"boot and mansion both initially own exclusion")
	var visit: CanvasLayer = world.mansion_visit
	check(not is_instance_valid(boot) and not world.boot_render_pending,"boot overlay and lock released")
	check(is_instance_valid(visit) and visit.room_id=="library" and root.disable_3d,"saved library resumes without exterior render leak")
	if is_instance_valid(visit):
		check(not visit.viewport.disable_3d and visit.viewport.own_world_3d and visit.viewport.render_target_update_mode==SubViewport.UPDATE_ALWAYS,"annex still renders independently")
		check(world.world_day==3 and world.pack.amounts[0]==7,"clock and inventory restore")
		visit.leave_annex()
		check(visit.room_id=="mansion" and root.disable_3d,"return from library keeps exterior parked")
		world._leave_mansion()
		await process_frame
		check(world.mansion_visit==null and not root.disable_3d and world.land.can_process(),"outdoor becomes visible and active after exiting")
		check(world.cam.is_current(),"exterior camera remains current on return")
		var data: Dictionary = voyage.read_slot(1)
		check(data.get("scarlet_room","").is_empty() and data.items[0]==7,"exit preserves original slot and clears room flag")
	world.queue_free()
	await process_frame
	print("SCARLET ANDROID STARTUP ",count-fails,"/",count," passed")
	quit(fails)
