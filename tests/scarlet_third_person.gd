extends SceneTree
## Run against the same Godot project as the game, including the local rider
## asset if available. Does not use a screenshot stub or write a save slot.
const World := preload("res://world.tscn")
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)
	else:
		print("PASS ", label)

func steps(n: int) -> void:
	for i in n:
		await physics_frame

func visible_in(room: Node, rider: Node3D, label: String) -> void:
	var camera: Camera3D = room.camera
	var pivot: Vector3 = room.walker.global_position + room.PIVOT
	var rel := camera.global_position - pivot
	check(room.rider == rider and rider.is_visible_in_tree() and rider.get_parent() == room.walker,
		label + ": original indoor instance follows the capsule")
	check(camera.is_current() and rel.length() > 1.0 and rel.normalized().dot(camera.global_basis.z) > 0.78,
		label + ": camera is outside the body and facing the player")
	var trace := PhysicsRayQueryParameters3D.create(pivot, camera.global_position)
	trace.exclude = [room.walker.get_rid()]
	check(camera.get_world_3d().direct_space_state.intersect_ray(trace).is_empty(),
		label + ": unobstructed boom in active room")

func _run() -> void:
	var world := World.instantiate()
	world.audio_enabled = false
	root.add_child(world)
	world.set_process(false)
	world.pack.mark_quest_flag("meiling_defeated")
	world.pack.mark_quest_flag("patchouli_comic")
	world.pilot.first_person = true
	var outside: Node3D = world.pilot.rider_visual
	var parked: Transform3D = outside.global_transform
	world._enter_mansion()
	var room: Node = world.mansion_visit
	var rider: Node3D = room.rider
	await steps(4)
	check(rider.scene_file_path == outside.scene_file_path and rider.get_script() == outside.get_script(),
		"same rider scene and controller as outside")
	check(rider.walk == outside.walk and rider.run_gait == outside.run_gait and not rider._mounted,
		"same authored ground gaits, starts dismounted indoors")
	if ResourceLoader.exists("res://rider/local_assets/marisa.glb"):
		check(rider._ready_to_pose and room.face._rig == rider._skeleton and
			rider._skeleton.get_bone_count() == outside._skeleton.get_bone_count(),
			"full skeleton and face, no preview marker")
		var original: MeshInstance3D = outside.find_children("*", "MeshInstance3D", true, false)[0]
		var copy := rider.get_node(outside.get_path_to(original)) as MeshInstance3D
		check(copy.mesh == original.mesh, "same imported mesh resource")
	visible_in(room, rider, "foyer")
	world._command(["touch", 0., 1., 0., 0., 0.])
	await steps(42)
	check(room.walker.position.z > 3.0 and room.walker.position.z < 4.5,
		"door relief stops backpedal cleanly")
	visible_in(room, rider, "pressed against door")
	world._command(["run", true])
	world._command(["touch", 0., -1., 0., 0., 0.])
	await steps(90)
	check(room._reach > 0.9 and room.walker.position.z < 1.5, "camera recovers in open space")
	if rider._ready_to_pose:
		check(rider._gait_weight > 0.9, "touch motion advances the real ground pose")
	var before: Vector3 = room.walker.position
	world._command(["touch", 0., -1., 0., PI / 2., 0.])
	await steps(36)
	check(room.walker.position.x > before.x + 1. and absf(angle_difference(room.look_yaw, rider.rotation.y)) < 0.1,
		"touch orbit steers movement and turns the rider")
	world._command(["run", false])
	world._command(["touch", 0., 0., 0., 0., 0.])
	# Indoor broom flight test: mount, ascend, cruise horizontally, dismount.
	var ground_y: float = room.walker.position.y
	world._command(["mount"])
	await steps(75)
	check(room.mounted and room.broom_visual != null and room.broom_visual.visible,
		"indoor broom mounts and shows broom model")
	var fly_start: Vector3 = room.walker.position
	world._command(["touch", 0., -1., 1., 0., 0.])
	await steps(26)
	check(room.walker.position.y > ground_y + 1.0 and room.walker.position.distance_to(fly_start) > 1.5,
		"indoor broom ascends and flies horizontally")
	world._command(["touch", 0., 0., 0., 0., 0.])
	world._command(["mount"])
	await steps(4)
	check(not room.mounted and not room.broom_visual.visible,
		"indoor broom dismounts cleanly")
	room.set_clock(510.)
	room.walker.position = Vector3(12.8, 4.55, -30.75)
	room.aim_at(Vector3(13.2, 5.64, -36.8))
	await steps(10)
	visible_in(room, rider, "night chamber")
	room.enter_annex("feast")
	await steps(5)
	visible_in(room, rider, "feast")
	room.leave_annex()
	await steps(5)
	visible_in(room, rider, "feast return")
	room.enter_annex("library")
	await steps(26)
	visible_in(room, rider, "library")
	var encounter: Node = room.encounter
	check(encounter.user == world.combat and encounter.pack == world.pack, "no second combat or inventory")
	world._command(["run", true])
	world._command(["touch", 0., -1., 0., 0., 0.])
	await steps(32)
	if rider._ready_to_pose:
		check(rider._run_weight > 0.9 and encounter.state == "reading", "library sprint and noise grace period")
	room.attack("press")
	await steps(2)
	check(encounter.state == "talk" and not rider.visible, "dialogue camera clear of hat")
	for i in 7: encounter._advance_line()
	await steps(5)
	visible_in(room, rider, "boss battle after close-up")
	var previous_yaw: float = room.look_yaw
	var side: float = room.camera.position.dot(room.camera.basis.x)
	await steps(58)
	check(encounter.state == "fight" and absf(angle_difference(previous_yaw, room.look_yaw)) > 0.02 and
		is_equal_approx(room.camera.position.dot(room.camera.basis.x), side),
		"soft lock moves the boom and rotates the camera together")
	check(not world.pilot.can_process() and parked.is_equal_approx(outside.global_transform),
		"outside pose and process mode remain parked")
	world._leave_mansion(false)
	await steps(3)
	check(not is_instance_valid(rider) and world.pilot.rider_visual == outside and world.pilot.first_person
		and world.cam.is_current() and world.pilot.can_process(), "exit restores previous outside view and frees indoor copy")
	# Resume an older indoor slot through the same path as the mobile/Web bridges.
	world.progress_loaded = false
	world._configure({"device":"mobile", "scene":"lake", "first_person":true, "audio":false,
		"flight_save":{"scarlet_interior":true, "scarlet_room":"library", "world_day":3,
			"items":[7,2,0,0], "quest_flags":{"meiling_defeated":true, "patchouli_comic":true}}})
	await steps(5)
	room = world.mansion_visit
	check(room.room_id == "library" and world.world_day == 3 and world.pack.amounts[0] == 7,
		"saved room, clock and inventory restored")
	visible_in(room, room.rider, "old library slot")
	room.leave_annex()
	await steps(4)
	visible_in(room, room.rider, "return from resumed library")
	world._leave_mansion(false)
	world.queue_free()
	await process_frame
	print("SCARLET THIRD PERSON ", checks - failures, "/", checks, " passed")
	quit(1 if failures else 0)
