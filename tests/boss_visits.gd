extends SceneTree
## XDG_DATA_HOME=$(mktemp -d) godot --headless --path godot --script ../tests/boss_visits.gd -- --native-ui
const Prologue := preload("res://scripts/mobile/prologue_manga.gd")
const Visit := preload("res://scripts/ui/boss_visit.gd")
var world: Node
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func _check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures+=1

func _target(id: String, range_m := 3.) -> void:
	var host: Node = world._social_host(id)
	var point: Vector3 = world._social_point(id, host)
	world.pilot.set_mounted(true)
	world.pilot.snap(point+Vector3.BACK*range_m, point)
	world._update_pilot_camera()
	world._nearby()

func _open(id: String) -> ColorRect:
	_target(id)
	_check(world.selected.get("id","")==id and world.selected.get("action","")=="boss_visit",
		"nearby hint selects "+id)
	world.api.interact_button.pressed.emit()
	if not is_instance_valid(world.journey_overlay):
		print("blocked interact: selection=",world.selected," paused=",world.paused,
			" dialogue=",world._dialogue_id," cinematic=",world.cinematic," suspended=",world.suspended,
			" overview=",world.overview," availability=",world._social_available()," bag=",world.api.bag.visible)
		_check(false,"actual interact button opens modal")
		return null
	var view: ColorRect = world.journey_overlay.get_child(0).get_child(0)
	_check(world.paused and not world.api.root.visible,"modal pauses combat and hides HUD")
	return view

func _press(view: Control, name: String) -> bool:
	for child in view.actions.get_children():
		if child is Button and child.text.begins_with(name):
			child.pressed.emit()
			return true
	_check(false,"missing "+name)
	return false

func run() -> void:
	var voyage: Node = root.get_node("Voyage")
	if not "--native-ui" in OS.get_cmdline_user_args() or OS.get_environment("XDG_DATA_HOME").is_empty():
		push_error("Use -- --native-ui and an isolated XDG_DATA_HOME.")
		quit(2)
		return
	for path in [voyage.LEGACY, voyage._path(1), voyage.CONFIG, Prologue.CONFIG_PATH]:
		if FileAccess.file_exists(path):
			push_error("Test refused to alter existing player saves.")
			quit(2)
			return
	Prologue.mark_seen()
	var items: Array = []
	items.resize(32)
	items.fill(0)
	items[31] = 1
	var bosses := ["cirno","rumia","aya"]
	var legacy := JSON.stringify({"items":items,"quest_flags":{
		"cirno_defeated":true,"rumia_defeated":true,"aya_defeated":true,
	}, "rest_seconds":{"cirno":.05,"rumia":.05,"aya":.05}})
	var file := FileAccess.open(voyage.LEGACY,FileAccess.WRITE)
	file.store_string(legacy)
	file.close()
	world=load("res://world.tscn").instantiate()
	root.add_child(world)
	await world.android_ready
	world.set_process(false)
	_check(world.pack.amounts[31]==1,"v0.23 camera carried forward from legacy save")
	for id in bosses:
		_check(not world._social_host(id).can_rematch(), "resting "+id+" does not offer rematch")
	world._process(.06)
	for id in bosses:
		_check(world._social_host(id).can_rematch(), "timed revival is neutral: "+id)
	for id in bosses:
		_target(id,22.)
		_check(world.selected.get("action","")!="boss_visit","cannot initiate at range: "+id)
		_target(id)
		world._process(.25)
		_check(not world.combat.current_boss().active and not world.dialogue_active,"close approach does not auto-battle: "+id)
		var view := _open(id)
		if view == null:
			quit(1)
			return
		_check(view.actions.get_child_count()==3,"exactly three options")
		_press(view,"闲聊")
		_check(world._dialogue_id=="boss_chat_"+id and world.api.galgame.is_open(),"idle chat reaches actual galgame: "+id)
		_check(world.api.galgame._lines==Visit.chat_lines(id,0),"actual character-specific text")
		world.api.galgame._finish()
		_check(not world.dialogue_active and not world.combat.current_boss().active,"end of chat stays peaceful")
		view = _open(id)
		if view == null:
			quit(1)
			return
		_press(view,"再战")
		_check(view.choosing and not world.combat.current_boss().active,"difficulty explicit: "+id)
		_press(view,"返回")
		_press(view,"离开")
		_check(not world.paused and world.api.root.visible and not world.combat.current_boss().active,"leaving restores input and stays peaceful")
		# Also exercise the already-existing immediate Settings revival.
		world.pack.begin_rest(id)
		world._process(.04)
		world.api._show_settings()
		var revive: Button = world.api.revivals[id]
		_check(not revive.disabled, "settings offers early revival: "+id)
		revive.pressed.emit()
		_check(world._social_host(id).can_rematch(), "settings revival stays neutral: "+id)
		world.api.bag.hide()
		await process_frame
		view = _open(id)
		if view == null:
			quit(1)
			return
		_press(view,"再战")
		_press(view,"最高")
		var fight: Node = world.combat.current_boss()
		_check(fight.active and fight.rematch_difficulty==3 and fight.hp==fight.MAX_HP*3,"choosing highest starts actual fight with triple HP: "+id)
		_check(not is_instance_valid(world.journey_overlay) and not world.paused,"combat input available")
		# An actual player loss should not consume the post-victory unlock.
		world.combat.hp = 1
		fight.immune = 0.
		fight.strike()
		_check(not fight.active and world._social_host(id).can_rematch(),"lost rematch may be retried by choice: "+id)
		await process_frame
	_check(FileAccess.get_file_as_string(voyage.LEGACY)==legacy,"legacy save remains byte-for-byte")
	world.queue_free()
	for _frame in 5: await process_frame
	quit(failures)
