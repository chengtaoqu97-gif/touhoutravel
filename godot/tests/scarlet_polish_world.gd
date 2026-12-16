extends SceneTree
## Run without CSS, JavaScript or renderer hooks; uses the actual world scene and gate.
var failures := 0
var checks := 0
func require_ok(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)
func _initialize() -> void:
	call_deferred("_test")
func _test() -> void:
	var scene := load("res://world.tscn") as PackedScene
	var world := scene.instantiate()
	root.add_child(world)
	await process_frame
	var gate: Vector3 = world.scarlet_front_door()
	var exit_marker: Vector3 = gate + Vector3(0,0,1.7)
	world.pilot.set_mounted(false)
	world.pilot.snap(exit_marker, exit_marker + Vector3.FORWARD + Vector3.UP)
	world._interact()
	require_ok(world.mansion_visit == null, "unbeaten Meiling must keep the gate locked")
	world.pack.mark_quest_flag("meiling_defeated")
	world._interact()
	await physics_frame
	await process_frame
	var room: CanvasLayer = world.mansion_visit
	require_ok(is_instance_valid(room), "front door should open from an existing Meiling clear")
	if not is_instance_valid(room):
		quit(1)
		return
	require_ok(room.viewport.find_world_3d() != world.get_world_3d(), "interior has isolated rendered and physics space")
	require_ok(root.disable_3d and not room.viewport.disable_3d, "outdoor rendering paused, interior active")
	require_ok(world.pack.quest_flags.get("scarlet_interior_visited",false), "entry records campaign completion flag")
	var quests: Dictionary = world.quests.snapshot()
	require_ok(quests.main_total == 4, "only one chapter added")
	require_ok(quests.quests[3].status == "completed", "Meiling chapter completes upon real gate entry")
	require_ok(not world.shrines.get_circle("scarlet_gate").is_empty(), "actual gate magic circle exists")
	for id in ["PlayerSpawn","ExitPoint","LibraryPoint","RemiliaPoint","FlandrePoint","TeaPoint","KitchenPoint"]:
		require_ok(room.point(id) != null, "missing %s marker" % id)
	var saved_outside: Vector3 = world.pilot.position
	var from: Vector3 = room.walker.position
	world._command(["touch",0.0,-1.0,0.0,0.0,0.0])
	for i: int in range(34): await physics_frame
	world._command(["touch",0.0,0.0,0.0,0.0,0.0])
	require_ok(room.walker.position.z < from.z-1.0, "touch input drives real interior controller")
	require_ok(world.pilot.position.is_equal_approx(saved_outside), "outdoor player isn't teleported by inside movement")
	var shape := room.wall_lock.get_child(1) as CollisionShape3D if room.wall_lock.get_child_count() > 1 else null
	if shape == null: shape = room.wall_lock.find_children("*","CollisionShape3D",true,false)[0] as CollisionShape3D
	room.set_clock(150.0)
	await process_frame
	require_ok(not room.door_open and not shape.disabled, "real Remilia barrier closes in daylight")
	world.world_time = 505.0
	room.set_clock(505.0)
	await process_frame
	require_ok(room.door_open and shape.disabled, "real Remilia barrier is disabled after dark")
	room.walker.position = Vector3(12.8,4.5,-31.0)
	world.world_time = 58.0
	room.set_clock(58.0)
	require_ok(room.door_open, "dawn doesn't trap a visitor")
	room.walker.position = Vector3(0,0,4.15)
	world.world_time = 58.0
	room.set_clock(58.0)
	await process_frame
	require_ok(not room.door_open and not shape.disabled, "door relocks after leaving")
	room.interact()
	await process_frame
	require_ok(world.mansion_visit == null and not root.disable_3d, "same exit restores outdoor view and position")
	print("Scarlet polish world: %d/%d" % [checks - failures, checks])
	world.queue_free()
	await process_frame
	quit(1 if failures else 0)
