extends Node
## The active journey is session-wide. The three saves are independent of rhythm scores.
var ui_fonts: Array[Font] = []
const CONFIG := "user://journey.cfg"
const LEGACY := "user://flight-progress.json"
const COUNT := 3
var active := 1
var launched := false
var settings := ConfigFile.new()
var web: Object
var note_index := randi_range(0,3)

func _ready() -> void:
	get_tree().quit_on_go_back = false
	if not OS.has_feature("web"): get_tree().auto_accept_quit = false
	if OS.has_feature("android"): DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	if OS.has_feature("web"):
		web = JavaScriptBridge.get_interface("Genso")
	settings.load(CONFIG)
	active = clampi(int(settings.get_value("ui","active",1)),1,COUNT)
	# The existing typefaces are font subsets. Supply the new glyphs without
	# changing the existing type treatment of the manga, HUD or dialogue.
	# Runtime loading keeps this autoload parsable on the very first editor import.
	var fallback := load("res://scripts/ui/JourneyUI.otf") as Font
	var rematch := load("res://scripts/ui/JourneyRematch.otf") as Font
	fallback.fallbacks = [rematch,load("res://scripts/ui/Dawn.otf") as Font]
	ui_fonts.append(fallback)
	ui_fonts.append(rematch)
	for path in ["res://scripts/mobile/NativeHud.otf","res://ui/themes/fonts/ui-Brush.ttf","res://ui/themes/fonts/ui-Hand.ttf"]:
		var font := load(path) as Font
		ui_fonts.append(font)
		if not fallback in font.fallbacks:
			font.fallbacks = [fallback]

func preference(key: String, default: Variant) -> Variant:
	return settings.get_value("ui",key,default)

func enabled(key: String) -> bool:
	return bool(preference(key,true))

func change(key: String, value: Variant) -> void:
	settings.set_value("ui",key,value)
	if settings.save(CONFIG) != OK:
		push_warning("Unable to write the title preferences.")

func select(slot: int) -> void:
	active = clampi(slot,1,COUNT)
	if not web: change("active",active)

func _path(slot: int) -> String:
	return "user://journey-%d.json" % slot

func read_slot(slot: int) -> Dictionary:
	if not slot in range(1,COUNT+1): return {}
	var path := _path(slot)
	if not FileAccess.file_exists(path) and slot == 1: path = LEGACY
	if not FileAccess.file_exists(path): return {}
	var file := FileAccess.open(path,FileAccess.READ)
	var data: Variant = JSON.parse_string(file.get_as_text()) if file else null
	if data is Dictionary and data.get("items") is Array: return data
	# Never turn unreadable data into an empty journey and then autosave over it.
	return {"unreadable":true}

func info() -> Array:
	if web:
		var meta: Variant = JSON.parse_string(web.slotInfo())
		if meta is Dictionary and meta.get("slots",[]) is Array and meta.slots.size()==COUNT:
			active = clampi(int(meta.get("active",1)),1,COUNT)
			return meta.slots
		return [{"unreadable":true},{"unreadable":true},{"unreadable":true}]
	return [read_slot(1), read_slot(2), read_slot(3)]

func write_slot(slot: int, serialized: String) -> bool:
	if not slot in range(1,COUNT+1): return false
	if web:
		if not web.saveSlot(slot,serialized): return false
	else:
		# Keep the previous file intact if a device runs out of space.
		var path := _path(slot)
		var temp := path+".tmp"
		var file := FileAccess.open(temp,FileAccess.WRITE)
		if not file: return false
		file.store_string(serialized)
		file.flush()
		var valid := file.get_error()==OK and file.get_length()==serialized.to_utf8_buffer().size()
		file.close()
		if not valid: return false
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(path)) != OK:
			return false
	if active!=slot: select(slot)
	return true

var _exit_layer: CanvasLayer
var _old_pause := false
var _old_mouse := false
var _old_mode := Input.MOUSE_MODE_VISIBLE
var _last_request := -500

func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_GO_BACK_REQUEST,NOTIFICATION_WM_CLOSE_REQUEST] and is_inside_tree() and not OS.has_feature("web"):
		request_exit()

func _input(event: InputEvent) -> void:
	if web or not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode == KEY_BACK or (event.keycode == KEY_ESCAPE and not OS.has_feature("android")):
		get_viewport().set_input_as_handled()
		request_exit()

func request_exit() -> void:
	if web:
		web.exitGame()
		return
	var now := Time.get_ticks_msec()
	if now-_last_request < 250: return
	_last_request = now
	var atlas := get_tree().get_first_node_in_group("travel_atlas")
	if is_instance_valid(atlas) and atlas.is_visible_in_tree():
		atlas.dismiss()
		return
	if is_instance_valid(_exit_layer):
		_cancel_exit()
		return
	var ui := load("res://scripts/ui/journey_style.gd")
	var scene := get_tree().current_scene
	if is_instance_valid(scene) and scene.has_method("_sync_journal") and scene.progress_loaded and is_instance_valid(scene.api):
		scene.api.release_controls()
	_old_pause = get_tree().paused
	_old_mouse = Input.emulate_mouse_from_touch
	_old_mode = Input.mouse_mode
	get_tree().paused = true
	Input.emulate_mouse_from_touch = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_exit_layer = CanvasLayer.new()
	_exit_layer.process_mode = PROCESS_MODE_ALWAYS
	_exit_layer.layer = 200
	add_child(_exit_layer)
	var shade := ColorRect.new()
	shade.color = Color("#03111cc4")
	_exit_layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",ui.panel(Color("#102933"),ui.GOLD))
	center.add_child(panel)
	var column: VBoxContainer = ui.column(panel,16)
	column.custom_minimum_size.x = 310
	var message: Label = ui.label(column,"真的要退出游戏吗？",24)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.custom_minimum_size.y = 62
	var keep: Button = ui.button(column,"继续游戏",_cancel_exit,true)
	var quit: Button = ui.button(column,"确认退出",_confirm_exit.bind(message))
	quit.custom_minimum_size.y = 50
	keep.grab_focus()

func _cancel_exit() -> void:
	_exit_layer.queue_free()
	_exit_layer = null
	Input.emulate_mouse_from_touch = _old_mouse
	Input.mouse_mode = _old_mode
	get_tree().paused = _old_pause

func _confirm_exit(message: Label) -> void:
	var scene := get_tree().current_scene
	if is_instance_valid(scene) and scene.has_method("_sync_journal") and scene.progress_loaded and is_instance_valid(scene.api):
		scene._sync_journal()
		if not scene.api.last_save_ok:
			message.text = "存档失败，请返回重试"
			return
	get_tree().quit()
