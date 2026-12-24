extends SceneTree
## Run with -- --native-ui in an empty XDG_DATA_HOME.
var failures := 0
func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures += 1

func run() -> void:
	var voyage := root.get_node("Voyage")
	if FileAccess.file_exists(voyage.CONFIG) or not OS.get_cmdline_user_args().has("--native-ui"):
		push_error("Requires -- --native-ui and a fresh user directory")
		quit(2)
		return
	root.size = Vector2i(960,540)
	preload("res://scripts/mobile/prologue_manga.gd").mark_seen()
	var w = load("res://world.tscn").instantiate()
	w.audio_enabled = false
	root.disable_3d = true
	root.add_child(w)
	current_scene = w
	await w.android_ready
	w.set_process(false)
	await process_frame
	w.paused = false
	w.overview = false
	w.cinematic = 0.
	var cam: Camera3D = w.cam
	cam.global_transform = Transform3D(Basis.IDENTITY,Vector3(30,1100,0))
	var combat = w.combat
	for i in 3:
		combat.targets[i].global_position = cam.global_position + Vector3(i*3,0,-18)
	combat._update_lock_target()
	check(combat._lock_ids.size()==3 and combat.locked_target==combat.targets[0],"nearest the reticle")
	w._command(["combat","switch_lock"])
	combat._update_lock_target()
	check(combat.locked_target==combat.targets[1] and w.api.next_lock_button.visible,"sticky switch and HUD")
	w._command(["combat","switch_lock"])
	check(combat.locked_target==combat.targets[2],"same-name targets cycle by id")
	combat.targets[2].hp = 0
	combat._update_lock_target()
	check(combat.locked_target==combat.targets[0] and combat._pinned_id==0,"dead pin cleared")
	w._command(["combat","autolock"])
	combat._update_lock_target()
	w._command(["combat","switch_lock"])
	check(not combat.auto_lock and combat.auto_fire and combat._fire_nearby and combat.locked_target==null and not w.api.next_lock_button.visible,"no tracking while auto fire stays on")
	check(not voyage.enabled("auto_lock") and combat._aim_point().is_equal_approx(cam.global_position-Vector3.BACK*combat.RANGE),"saved manual aim along reticle")
	# Place a live enemy off axis. Auto firing should emit a real volley without steering.
	combat.targets[0].hp = 0
	combat.targets[1].setup(Vector3(34,1100,-18),1)
	var before: int = combat.pool.shots_fired
	var original: Vector3 = w.pilot.global_position
	w.pilot.global_position = cam.global_position
	combat.shot_wait = 0.
	combat.advance(.02)
	check(combat.pool.shots_fired>before and combat.locked_target==null and combat.direction.dot(Vector3.FORWARD)>.98,"auto volley follows manual aim")
	w.pilot.global_position = original
	combat.targets[0].hp = 100
	combat.targets[0].global_position = cam.global_position + Vector3(0,0,-18)
	w._command(["combat","autofire"])
	combat._update_lock_target()
	check(not combat._fire_nearby and combat._lock_ids.is_empty(),"fully manual")
	w._command(["combat","autolock"])
	combat._update_lock_target()
	check(not combat.auto_fire and combat.locked_target!=null,"lock without shooting")
	check(not quit_on_go_back and not auto_accept_quit,"OS auto quit disabled")
	voyage.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(paused and is_instance_valid(voyage._exit_layer),"back opens modal and pauses")
	voyage._cancel_exit()
	check(not paused and not voyage._exit_layer,"cancel resumes session")
	w.notification(Node.NOTIFICATION_OS_MEMORY_WARNING)
	await process_frame
	check(w.android_recovery and w.visual_budget.locked and w._perf_tier==2,"memory warning lowers render tier")
	print("TOTAL_ERRORS=",failures)
	quit(1 if failures else 0)
