extends SceneTree
## Run once with -- --native-ui as well to exercise both touch orders.
var w
var p
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		printerr("FAIL ",label)
	else:
		print("PASS ",label)

func move(count: int, dir := Vector2.ZERO, lift := 0.) -> void:
	w.touch_move = dir
	w.touch_rise = lift
	for i in count:
		w.elapsed += .04
		w._move_player(.04)
		w._water_view()

func finger(index: int, point: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = point
	e.pressed = pressed
	root.push_input(e, true)

func drag(index: int, start: Vector2, distance: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = start + distance
	e.relative = distance
	root.push_input(e, true)

func controls() -> void:
	var ui = w.api
	ui.root.show()
	var size: Vector2 = ui.root.size
	var left := size*Vector2(.24,.69)
	var right := size*Vector2(.64,.46)
	var span := float(p.chase_distance)
	for first in [0,1]:
		ui._reset_input()
		w.touch_turn = Vector2.ZERO
		finger(first,left if first==0 else right,true)
		finger(1-first,right if first==0 else left,true)
		drag(1,right,Vector2(58.,-17.))
		drag(0,left,Vector2(47.,-71.))
		check(ui.move_finger == 0 and ui.look_finger == 1 and ui.pinch_finger == -1, "independent thumbs order %d" % first)
		check(w.touch_turn.x>0. and w.touch_turn.y<0. and is_equal_approx(p.chase_distance,span), "orbit without zoom")
		check(w.touch_move.is_equal_approx(Vector2(47.,-71.).normalized()), "stick angle preserved")
		finger(1,right,false)
		check(w.touch_move.length()>.99, "releasing look does not stop movement")
		finger(0,left,false)
		check(w.touch_move==Vector2.ZERO, "stick returns home")
	finger(1,right,true)
	finger(2,right+Vector2(60.,0.),true)
	drag(2,right+Vector2(60.,0.),Vector2(30.,0.))
	check(p.chase_distance<span, "two deliberate right-side touches still zoom")
	finger(1,right,false)
	finger(2,right,false)

func scenery() -> void:
	var hab = w.habitat
	var types = hab.K
	var shore := Vector3(250.,3.,-1643.)
	var wood: Vector3 = w.geo.point(w.geo.trail.sample_baked(19.))
	check(not w.land.find_child("LakeRockShelves",true,false),"no continuous rock shelf")
	for at in [shore,wood,shore]:
		hab.stream(at,2,0.,1.)
		var is_lake: bool = at==shore
		var choices := [types.LILY,types.RUSH,types.IRIS,types.SHINGLE,types.DRIFT] if is_lake else [types.FERN,types.LUPINE,types.BERRIES,types.LOG,types.STUMP,types.BOULDER]
		var valid := true
		var triangles := 0
		for k in choices:
			var batch: MultiMesh = hab.batches[k]
			valid = valid and batch.visible_instance_count>0 and batch.visible_instance_count<=batch.instance_count
			triangles += batch.visible_instance_count*batch.mesh.surface_get_array_index_len(0)/3
			for i in batch.visible_instance_count:
				var at3 := batch.get_instance_transform(i).origin
				var at2 := Vector2(at3.x,at3.z)
				valid = valid and w.geo.road_clearance(at2)>=3.15 and hab._clear(at2,hab._cell(at2))
				if k==types.LILY: valid = valid and w.geo.height(at2)<-.26
		print("Near detail triangles in selected groups ",triangles)
		check(valid,"habitat placement at "+str(at))
	hab.stream(Vector3(250.,124.,-1643.),2,0.,1.)
	check(not hab.visible,"high flight culls local detail")

func run() -> void:
	root.size = Vector2i(1500,720)
	preload("res://scripts/mobile/prologue_manga.gd").mark_seen()
	w = load("res://world.tscn").instantiate()
	w.audio_enabled = false
	root.add_child(w)
	if w._native_ui: await w.android_ready
	w.set_process(false)
	await process_frame
	await process_frame
	w.paused = false
	w.overview = false
	w.cinematic = 0.
	w.mobile = true
	p = w.pilot
	scenery()
	if w._native_ui: controls()
	w.speed_mode = 0
	w._set_mount(true)
	p.snap(Vector3(-108.,.56,715.),Vector3(-108.,1.31,675.))
	move(30,Vector2.UP)
	var air: float = p.velocity.length()
	p.look(Vector2(.62,0.))
	move(15,Vector2(1.,-1.))
	var wanted := (Basis(Vector3.UP,p.yaw)*Vector3(1.,0.,-1.)).normalized()
	check(wanted.dot(p.velocity.normalized())>.996,"camera-relative diagonal movement after a turn")
	p.snap(Vector3(-108.,.56,715.),Vector3(-108.,1.31,675.))
	check(not p.swim.active and p.position.y>=.55, "hands-off skimming")
	move(24,Vector2.UP,-1.)
	check(p.mounted and p.broom_visual.visible and p.swim.submerged and not p.grounded, "dive without dismounting")
	check(w.cam.position.y<0. and w.lighting.submersion>0. and w.breath_meter.visible and p.swim.oxygen<30., "underwater camera, oxygen and HUD")
	if w._native_ui: check(w.api.run_button.visible and w.api.down_button.visible and w.api.seat_button.visible,"still using flight controls")
	move(42,Vector2.UP)
	var ratio: float = p.velocity.length()/air
	print("air ",air," water ",p.velocity.length())
	check(ratio>.64 and ratio<.72,"water resistance")
	w._set_perspective(true)
	move(2)
	check(w.cam.position.y<0. and w.lighting.submersion>0., "submerged first person")
	w._set_perspective(false)
	move(118,Vector2.ZERO,-1.)
	check(is_equal_approx(p.position.y,w._land_floor(p.position)+w.MODEL_CLEARANCE),"lakebed clearance")
	p.swim.oxygen = .01
	move(5,Vector2.ZERO,-1.)
	check(p.swim.recovering and p.velocity.y>0.,"forces ascent even with down held")
	move(125)
	check(p.mounted and not p.swim.submerged and p.position.y>.3 and w.lighting.submersion==0.,"resurface mounted")
	move(210)
	check(not p.swim.active and p.swim.oxygen==30. and not w.breath_meter.visible,"refill in air")
	w.speed_mode = 2
	move(14,Vector2.ZERO,-1.)
	move(10)
	var breath: float = p.swim.oxygen
	var eyes: float = p.eye_anchor().y
	w._toggle_mount()
	check(not p.mounted and p.swim.submerged and absf(eyes-p.eye_anchor().y)<.06 and is_equal_approx(breath,p.swim.oxygen),"dismount keeps breath and depth")
	w._toggle_mount()
	check(not p.mounted, "no instant air from re-summoning")
	check(w.sfx.GAINS.spark<.5 and not w.has_node("/root/Voyage/AudioStreamPlayer"),"softer spark and no button player")
	w.queue_free()
	await create_timer(.55).timeout
	print("TOTAL_ERRORS=",errors)
	quit(1 if errors else 0)
