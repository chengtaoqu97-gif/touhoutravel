extends SceneTree
## Run with an empty XDG_DATA_HOME; will never touch an existing player save.
## XDG_DATA_HOME=$(mktemp -d) godot --headless --path godot --script ../tests/journey_023.gd -- --native-ui
const Inventory = preload("res://scripts/player/flight_inventory.gd")
const Prologue = preload("res://scripts/mobile/prologue_manga.gd")
var failures := 0

func check(result: bool, label: String) -> void:
	if not result: failures+=1
	print("PASS " if result else "FAIL ",label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var v: Node = root.get_node("Voyage")
	if not "--native-ui" in OS.get_cmdline_user_args() or OS.get_environment("XDG_DATA_HOME").is_empty():
		push_error("Use -- --native-ui and an isolated XDG_DATA_HOME.")
		quit(2)
		return
	for path in [v.LEGACY, v._path(1), v._path(2), v._path(3), v.CONFIG, Prologue.CONFIG_PATH]:
		if FileAccess.file_exists(path):
			push_error("Test refused to alter existing saves.")
			quit(2)
			return
	var f := FileAccess.open(v.LEGACY,FileAccess.WRITE)
	var legacy := JSON.stringify({"items":[7],"quest_flags":{"aya_defeated":true}})
	f.store_string(legacy)
	f.close()
	check(v.info().size()==3 and v.read_slot(1).items[0]==7, "single legacy record appears in slot 1")
	check(not v.write_slot(0,legacy) and not v.write_slot(4,legacy), "three slots only")
	Prologue.mark_seen()
	var title: Control = load("res://title.tscn").instantiate()
	root.add_child(title)
	await process_frame
	await process_frame
	var actions: Array = title.menu.find_children("*","Button",true,false)
	check(actions.size()==4 and actions[0].text=="开始游戏" and actions[3].text=="退出游戏","integrated title")
	actions[1].pressed.emit()
	await process_frame
	var dialog: Node = title.canvas.get_child(-1)
	check(dialog.buttons.size()==3 and dialog.buttons[1].text.contains("空档位"),"title exposes empty saves")
	dialog.cancelled.emit()
	actions[2].pressed.emit()
	await process_frame
	check(title.menu.find_children("*","Button",true,false).size()>=4,"native settings")
	title.queue_free()
	await process_frame
	# The Android loading curtain awaits a GPU fence, which the dummy renderer never signals.
	var w: Node = load("res://world.tscn").instantiate()
	root.add_child(w)
	await w.android_ready
	w.set_process(false)
	check(w.pack.amounts[0]==7 and w.pack.amounts[20]==1,"legacy progress restored; feather kept")
	check(w.pack.camera_drop!=Vector3.ZERO,"previously defeated Aya gets one pickup")
	for i in 20:
		w.combat.gale.advance(.05)
	check(w.pack.amounts[31]==1 and w._dialogue_id=="tengu_camera" and w.dialogue_active,"camera collection opens dialogue")
	check(not w.pack.can_discard(31) and Inventory.category_of(31)=="key","protected key item")
	w._finish_dialogue("tengu_camera")
	w.api.galgame.hide()
	w.api._show_settings()
	var save: Button
	for btn in w.api.bag_rows.find_children("*","Button",true,false):
		if btn.text.begins_with("存档"): save = btn
	check(is_instance_valid(save),"save action in settings")
	w.pack.amounts[0]=23
	w.pilot.set_mounted(true)
	w.pilot.position.y+=21.
	save.pressed.emit()
	await process_frame
	var picker: Node = w.journey_overlay.get_child(0).get_child(0)
	check(picker.buttons.size()==3 and w.paused,"native save picker suspends gameplay")
	picker.buttons[1].pressed.emit()
	await process_frame
	check(v.active==2 and v.read_slot(1).items[0]==7 and v.read_slot(2).items[0]==23,"save as does not overwrite source")
	check(not w.paused and w.api.root.visible,"input restored")
	var snapshot: Dictionary = v.read_slot(2)
	var old_pos: Vector3 = w.pilot.position
	check(FileAccess.get_file_as_string(v.LEGACY)==legacy,"legacy file unchanged")
	w._command(["save"])
	await process_frame
	picker=w.journey_overlay.get_child(0).get_child(0)
	picker.buttons[0].pressed.emit()
	check(picker.pending==1 and v.read_slot(1).items[0]==7,"overwrite requires confirmation")
	picker.cancelled.emit()
	await process_frame
	w._command(["photo",0])
	await process_frame
	var photo: Node = w.journey_overlay.get_child(0).get_child(0)
	check(not w.pilot.view_pivot.visible,"landscape clears rider")
	photo._switch(true)
	check(photo.prop.visible and w.pilot.view_pivot.visible,"selfie holds camera")
	var rig: Skeleton3D = w.pilot.rider_visual._skeleton
	var old_hand_y := -INF
	for pose in 2:
		photo._raise(pose==1)
		for emotion in 3:
			photo._expression(emotion)
			check(photo.expression==emotion and photo.raised==(pose==1) and photo.tears[0].visible==(emotion==2),"pose %d / expression %d" % [pose,emotion])
		var wrist := rig.to_global(rig.get_bone_global_pose(rig.find_bone("DEF-hand.R")).origin)
		var tip := rig.to_global(rig.get_bone_global_pose(rig.find_bone("DEF-f_index.03.R")).origin)
		var middle := rig.to_global(rig.get_bone_global_pose(rig.find_bone("DEF-f_middle.03.R")).origin)
		var hand: Vector3 = photo.face_frame.affine_inverse()*wrist
		check(hand.x<0. and hand.y>old_hand_y and tip.distance_to(middle)>.024,"peace sign spread and height %d" % pose)
		old_hand_y = hand.y
		print("wrist: ",hand," fingers: ",tip.distance_to(middle))
	photo._leave()
	await process_frame
	check(not w.paused and w.api.root.visible,"closing camera restores play")
	w.queue_free()
	await process_frame
	await process_frame
	w=load("res://world.tscn").instantiate()
	root.add_child(w)
	await w.android_ready
	w.set_process(false)
	check(w.pack.amounts[0]==23 and w.pack.amounts[31]==1 and w.pack.camera_drop==Vector3.ZERO,"reload restores active slot without repeat pickup")
	check(w.pilot.mounted and w.pilot.position.distance_to(old_pos)<.05,"position restored")
	check(snapshot.items.size()==32,"camera item serialized")
	# Use current 200 P rules; the archived v0.12 combat smoke assumes a 4 P cap.
	var combat: Node = w.combat
	combat.auto_fire = false
	w.pilot.snap(old_pos, old_pos+Vector3.DOWN*31.+Vector3.FORWARD*11.)
	w._update_pilot_camera()
	combat.set_enabled(true)
	combat.power = combat.MAX_POWER
	w._command(["combat","spark"])
	check(combat.mode=="charge" and combat.power==100., "Spark still spends 100 P to charge")
	for _i in 10: combat.advance(.1)
	check(combat.mode=="spark" and combat._field_live and combat.wind_strength>0., "Spark beam and wind remain live")
	for _i in 32: combat.advance(.1)
	check(combat.mode=="idle" and not combat._field_live and w.meadow_state.cells.is_empty(), "Spark ends without modifying meadow")
	w._command(["combat","laser"])
	for _i in 51: combat.advance(.1)
	check(combat.mode=="idle" and combat.laser_cd>0. and w.meadow_state.cells.is_empty(), "five seconds of laser cause no grass fire")
	w.queue_free()
	await process_frame
	quit(failures)
