extends SceneTree
## Integration check: requires the separate encounter controller and actor.
var checks := 0
var failures := 0
func ok(condition: bool,message: String) -> void:
	checks += 1
	if not condition:
		push_error(message)
		failures += 1
func _initialize() -> void:
	call_deferred("_run")
func wait_steps(n: int) -> void:
	for i in n: await physics_frame
func next_page(room: CanvasLayer) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_E
	key.pressed = true
	room.handle(key)
func _run() -> void:
	if not ResourceLoader.exists("res://scripts/patchouli/encounter.gd"):
		print("Story not installed: use scarlet_annexes.gd for environment only.")
		quit()
		return
	var world := (load("res://world.tscn") as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	var front: Vector3 = world.scarlet_front_door()+Vector3.BACK*1.68
	world.pilot.set_mounted(false)
	world.pilot.snap(front,front+Vector3.FORWARD+Vector3.UP)
	world.pack.mark_quest_flag("meiling_defeated")
	world._interact()
	await wait_steps(3)
	var room: CanvasLayer = world.mansion_visit
	room.walker.position = Vector3(-13,-4.47,-32.38)
	world._command(["interact"])
	room._decide(true)
	await wait_steps(24)
	var boss: Node = room.encounter
	ok(is_instance_valid(boss) and boss.state=="comic","first visit enters ordered comic")
	ok(boss.available and boss.seated and boss.actor_base.global_position==Vector3.ZERO,"actor seated at origin in loaded room")
	var original: Vector3 = room.walker.position
	world._command(["touch",0.,-1.,0.,.1,.2])
	await wait_steps(3)
	ok(room.walker.position.is_equal_approx(original),"comic locks walk")
	for i in 4:
		ok(boss.panel==i,"one panel per press")
		next_page(room)
		await wait_steps(2)
	ok(boss.state=="reading" and world.pack.quest_flags.patchouli_comic,"reading after last panel")
	world._command(["touch",0.,-1.,0.,0.,0.])
	world._command(["run",true])
	await wait_steps(117)
	ok(boss.state=="reading" and room.walker.position.z<30.,"still safe under two seconds of continuous running")
	await wait_steps(8)
	ok(boss.state=="talk" and boss.trigger=="noise","running over 2s alerts")
	world._command(["touch",0.,0.,0.,0.,0.])
	var n := 0
	while boss.state=="talk" and n<12:
		next_page(room)
		await wait_steps(3)
		n+=1
	ok(boss.in_battle() and boss.state=="fight","dialogue moves to battle")
	ok(not boss.seated and room.walker.position.length()<14.,"upright actor and player in arena")
	room.leave_annex()
	ok(room.room_id=="library","fight disallows portal")
	var time: float = world.world_time
	world._command(["pause",true])
	await wait_steps(12)
	ok(is_equal_approx(world.world_time,time) and room.stopped,"overlay pause stops shared clock and encounter")
	world._command(["pause",false])
	await wait_steps(3)
	ok(not room.stopped and not is_equal_approx(world.world_time,time),"unpause resumes")
	world.music.stop()
	world.queue_free()
	await process_frame
	# --fixed-fps advances simulation faster than the Dummy Ogg mixer thread.
	# Drain its pending outdoor music stream before terminating the process.
	OS.delay_msec(180)
	await wait_steps(6)
	print("Scarlet first visit + battle start: %d/%d" % [checks-failures,checks])
	quit(1 if failures else 0)
