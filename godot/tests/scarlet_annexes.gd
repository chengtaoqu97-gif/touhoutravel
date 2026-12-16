extends SceneTree
## Standalone smoke for the two new static rooms, before adding the optional
## encounter driver. No save slot or UI is written to the user's device.
const Motion := preload("res://scripts/env/scarlet_motion.gd")
var checks := 0
var errors := 0
class Capture:
	extends RefCounted
	var saved: Dictionary
	func progress(text: String) -> void:
		saved = JSON.parse_string(text)
func _initialize() -> void:
	call_deferred("_run")
func ok(value: bool, message: String) -> void:
	checks += 1
	if not value:
		errors += 1
		push_error("Annex: "+message)
func wait_steps(n: int) -> void:
	for i in n: await physics_frame
func tap(room: CanvasLayer, button: Button) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = button.get_global_rect().get_center()
	touch.pressed = true
	room.handle(touch)
func walk_at(room: CanvasLayer,world: Node, goal: Vector3) -> bool:
	var steps := 0
	while steps < 110:
		var xy := Vector2(goal.x-room.walker.position.x,goal.z-room.walker.position.z)
		if xy.length()<.15: break
		room.aim_at(Vector3(goal.x,room.camera.global_position.y,goal.z))
		world._command(["touch",0.0,-1.0,0.,0.,0.])
		await physics_frame
		steps+=1
	world._command(["touch",0.,0.,0.,0.,0.])
	await wait_steps(8)
	return steps<110

func climb(room: CanvasLayer,world: Node, a: float, b: float, r: float, name: String) -> bool:
	var entered: bool = true
	for i in range(1,13):
		var angle := lerpf(a,b+.033,float(i)/12.)
		var target := Vector3(cos(angle)*r,0.,sin(angle)*r)
		if not await walk_at(room,world,target):
			print("Stair ",name," blocked sample ",i," xyz ",room.walker.position," goal ",target)
			entered=false
			break
	return entered

func _run() -> void:
	var scene := load("res://world.tscn") as PackedScene
	var world := scene.instantiate()
	root.add_child(world)
	await process_frame
	var front: Vector3 = world.scarlet_front_door()+Vector3(0,0,1.7)
	world.pilot.set_mounted(false)
	world.pilot.snap(front,front+Vector3.FORWARD+Vector3.UP)
	world.pack.mark_quest_flag("meiling_defeated")
	# A peaceful save tests traversal independently of the optional story.
	world.pack.mark_quest_flag("patchouli_comic")
	world.pack.mark_quest_flag("patchouli_defeated")
	world.pack.rest_seconds["cirno"]=457.0
	world._interact()
	await wait_steps(3)
	var room: CanvasLayer = world.mansion_visit
	ok(is_instance_valid(room),"successful Meiling clear")
	if not is_instance_valid(room):
		quit(1)
		return
	ok(room.room_id=="mansion" and room.room_root==room.villa,"foyer default")
	ok(not world.land.can_process() and not world.scarlet.can_process() and not world.combat.can_process(),"outdoor simulation suspended")
	ok(room.can_process() and room.viewport.own_world_3d and root.disable_3d,"only separate room viewport active")
	ok(room.viewport.size==Vector2i(root.get_texture().get_size()).max(Vector2i(2,2)),"physical pixels synchronized")
	var parked_lighting_tier: int = world.lighting._perf_tier
	world._apply_tier(2,true)
	ok(is_equal_approx(root.scaling_3d_scale,room.viewport.scaling_3d_scale),"low tier scale")
	ok(world.lighting._perf_tier==parked_lighting_tier,"thermal shift leaves exterior lighting parked")
	world._apply_tier(0,true)
	ok(is_equal_approx(root.scaling_3d_scale,room.viewport.scaling_3d_scale),"high tier scale")
	var stopped_at: float = world.elapsed
	var rest: float = world.pack.rest_seconds.cirno
	world.world_time = 599.97
	world.world_day = 7
	await wait_steps(7)
	ok(world.world_day==8 and world.world_time<1.,"world day counts across indoor midnight")
	ok(is_equal_approx(world.elapsed,stopped_at) and is_equal_approx(world.pack.rest_seconds.cirno,rest),"no outdoor revival or simulation")
	room.walker.position = Vector3(-13,-4.45,-30.95)
	room.aim_at(Vector3(-13,-3.,-34))
	world._command(["touch",0.,-1.,0.,0.,0.])
	await wait_steps(59)
	ok(room.walker.position.z > -33.75 and room.walker.position.z < -33.33,"solid threshold cannot be crossed")
	var before: Vector3 = room.walker.position
	world._command(["interact"])
	await process_frame
	await process_frame
	ok(is_instance_valid(room.threshold),"mist opens enter/decline")
	var yaw: float = room.look_yaw
	world._command(["touch",.8,-.6,0.,.7,.6])
	await wait_steps(4)
	ok(room.walker.position.is_equal_approx(before) and is_equal_approx(room.look_yaw,yaw),"movement locked behind fog question")
	tap(room,room.threshold.decline_button)
	await process_frame
	ok(not is_instance_valid(room.threshold) and room.room_id=="mansion","decline leaves visitor in foyer")
	world._command(["interact"])
	await process_frame
	await process_frame
	tap(room,room.threshold.enter_button)
	await wait_steps(27)
	ok(room.room_id=="library" and not room.villa.is_inside_tree(),"only library attached")
	if room.room_id!="library":
		quit(1)
		return
	ok(room.point("ReaderSeat").global_position.is_equal_approx(Vector3.ZERO),"central encounter anchor")
	var arrival: Vector3 = room.point("PlayerSpawn").global_position
	ok(room.walker.position.distance_to(arrival)<.1,"walk-in side of library")
	ok(is_equal_approx(float(room.room_root.get_meta("library_radius")),34.7) and float(room.room_root.get_meta("library_floor_area"))>3750.,"round footprint is roughly five times old main floor")
	ok(room.room_root.get_node("StacksBatch").multimesh.instance_count==210,"three ring levels and two-sided reading banks")
	ok(not world.music._enabled,"outdoor BGM muted")
	var recorder := Capture.new()
	world.api = recorder
	world._sync_journal()
	world.api = null
	ok(recorder.saved.scarlet_interior and recorder.saved.scarlet_room=="library" and recorder.saved.world_day==8,"room + day in slot")
	ok(is_equal_approx(recorder.saved.location[0],front.x) and is_equal_approx(recorder.saved.location[2],front.z),"slot preserves outdoor position")
	var parked: WeakRef = weakref(room.room_root)
	room.travel_locked = true
	room.interact()
	ok(room.room_id=="library","return locked in battle")
	room.travel_locked = false
	room.dialogue_locked = true
	world._command(["touch",1.,0.,0.,.82,.0])
	await wait_steps(3)
	ok(absf(room.walker.position.x)<.01 and absf(room.look_yaw)<.01,"external dialogue lock")
	room.dialogue_locked = false
	world._command(["touch",0.,-1.,0.,0.,0.])
	await wait_steps(35)
	var walked: float = arrival.z-room.walker.position.z
	var from: float = room.walker.position.z
	world._command(["run",true])
	await wait_steps(35)
	ok(walked>1.8 and from-room.walker.position.z>walked*1.5,"touch sprint changes walking pace")
	world._command(["run",false])
	world._command(["touch",0.,0.,0.,0.,0.])
	var stairs: PackedFloat32Array = room.room_root.get_meta("stair_layout")
	room.walker.position = room.point("StairAStart").global_position
	room.walker.velocity = Vector3.ZERO
	await wait_steps(4)
	var first := await climb(room,world,stairs[0],stairs[1],stairs[4],"A")
	ok(first and absf(room.walker.position.y-5.40)<.2,"walk up the first curved staircase")
	# Connect both ramps across the circular gallery while maintaining ground contact.
	var pos: Vector3 = room.walker.position
	var angle := atan2(pos.z,pos.x)
	for j in range(1,9):
		var r := lerpf(26.48,30.04,float(j)/8.)
		first = await walk_at(room,world,Vector3(r*cos(angle),0.,r*sin(angle))) and first
	for j in range(1,9):
		var t := lerpf(angle,stairs[2]-.047,float(j)/8.)
		first = await walk_at(room,world,Vector3(30.04*cos(t),0.,30.04*sin(t))) and first
	first = await walk_at(room,world,room.point("StairBStart").global_position) and first
	ok(first and absf(room.walker.position.y-5.4)<.2,"continuous first gallery connects both staircases")
	var second := await climb(room,world,stairs[2],stairs[3],stairs[4],"B")
	print("Gallery III ",room.walker.position)
	ok(second and absf(room.walker.position.y-10.8)<.2,"walk up the second curved staircase")
	room.walker.position = room.point("ExitPoint").global_position+Vector3(0,.048,-1.1)
	room.walker.velocity = Vector3.ZERO
	room.interact()
	await wait_steps(25)
	ok(room.room_id=="mansion" and room.villa.is_inside_tree(),"return to original foyer world")
	ok(parked.get_ref()==null,"departed scene freed")
	ok(room.walker.position.distance_to(Vector3(-13,-4.5,-32.14))<.2,"reappear at threshold")
	room.walker.position = Vector3(0,.02,-23.37)
	room.interact()
	await wait_steps(24)
	ok(room.room_id=="feast" and not room.villa.is_inside_tree(),"banquet separate scene")
	if room.room_id!="feast":
		quit(1)
		return
	ok(room.room_root.get_node("PlaceSettingBatch").multimesh.instance_count==72,"72 double-sided dining sections")
	ok(room.point("Portrait").position.x>22.,"right wall painting slot")
	var hour: Node3D = room.point("Clock").get_node("HourHand")
	var minute: Node3D = room.point("Clock").get_node("MinuteHand")
	room.set_clock(179.)
	var t := Motion.time_on_dial(179.)
	ok(is_equal_approx(sin(hour.rotation.z),sin(-t*TAU/12.)) and is_equal_approx(sin(minute.rotation.z),sin(-fposmod(t,1.)*TAU)),"same sunrise calibration as facade")
	var last: float = minute.rotation.z
	room.set_clock(181.)
	ok(not is_equal_approx(last,minute.rotation.z),"live clock hand")
	world._command(["interact"])
	await wait_steps(26)
	ok(room.room_id=="mansion" and room.walker.position.distance_to(Vector3(0,0,-22.89))<.2,"return near banquet door with no stale bodies")
	room.walker.position = Vector3(0,0,4.15)
	room.interact()
	await process_frame
	ok(not is_instance_valid(world.mansion_visit) and not root.disable_3d and world.land.can_process(),"outdoors awake")
	ok(world.music._enabled,"sound restored")
	world._command(["load",JSON.stringify({"scene":"forest","flight_save":recorder.saved})])
	await wait_steps(24)
	ok(is_instance_valid(world.mansion_visit) and world.mansion_visit.room_id=="library","real slot restart goes to library entry")
	ok(world.world_day==8 and world.pack.quest_flags.get("meiling_defeated",false),"day and Meiling flags retained")
	var old: Dictionary = recorder.saved.duplicate(true)
	old.erase("scarlet_room")
	old.erase("world_day")
	world._command(["load",JSON.stringify({"scene":"forest","flight_save":old})])
	await wait_steps(3)
	ok(world.mansion_visit.room_id=="mansion" and world.world_day==0,"legacy indoor slot opens foyer")
	old.erase("scarlet_interior")
	world._command(["load",JSON.stringify({"scene":"forest","flight_save":old})])
	await wait_steps(3)
	ok(not is_instance_valid(world.mansion_visit) and not root.disable_3d,"legacy v027 slot starts outdoors")
	world.music.stop()
	world.queue_free()
	await process_frame
	# --fixed-fps advances simulation faster than the Dummy Ogg mixer thread.
	# Drain its pending outdoor music stream before terminating the process.
	OS.delay_msec(180)
	await wait_steps(6)
	print("Scarlet annexes: %d/%d" % [checks-errors,checks])
	quit(1 if errors else 0)
