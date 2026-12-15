extends SceneTree
## XDG_DATA_HOME=$(mktemp -d) godot --headless --path godot --script ../tests/visual_native.gd -- --native-ui
const Prologue := preload("res://scripts/mobile/prologue_manga.gd")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(passed: bool, label: String) -> void:
	print("PASS " if passed else "FAIL ",label)
	if not passed: errors+=1

func _find(container: Node, prefix: String) -> Button:
	for btn: Button in container.find_children("*","Button",true,false):
		if btn.text.begins_with(prefix): return btn
	return null

func run() -> void:
	var v: Node = root.get_node("Voyage")
	if FileAccess.file_exists(v.CONFIG) or not "--native-ui" in OS.get_cmdline_user_args() or OS.get_environment("XDG_DATA_HOME").is_empty():
		push_error("Use -- --native-ui and a separate XDG_DATA_HOME.")
		quit(2)
		return
	Prologue.mark_seen()
	var title: Control = load("res://title.tscn").instantiate()
	root.add_child(title)
	_find(title.menu,"设置").pressed.emit()
	_find(title.menu,"画质").pressed.emit()
	check(v.preference("graphics","auto")=="high","actual title settings write graphics preference")
	var cfg := ConfigFile.new()
	check(cfg.load(v.CONFIG)==OK and cfg.get_value("ui","graphics")=="high","native graphics preference saved independently")
	title.queue_free()
	await process_frame
	var w: Node = load("res://world.tscn").instantiate()
	root.add_child(w)
	await w.android_ready
	w.set_process(false)
	check(w.visual_budget.profile=="high" and w.visual_budget.best_allowed==0 and w._perf_tier==1,"initial load reads high; native starts balanced and can recover")
	var terrain: Node = w.terrain_tiles
	w.pack.amounts[0] = 7
	w.api._show_settings()
	_find(w.api.bag_rows,"画质").pressed.emit()
	check(w.visual_budget.profile=="balanced" and w.visual_budget.best_allowed==1,"actual settings menu selects balanced")
	_find(w.api.bag_rows,"画质").pressed.emit()
	check(w.visual_budget.profile=="low" and w._perf_tier==2,"actual settings menu switches to smooth")
	check(w.api.quality_label.text.contains("流畅"),"HUD reads actual running tier")
	check(w.pack.amounts[0]==7 and terrain==w.terrain_tiles,"live graphics switch leaves save state and terrain nodes intact")
	check(not w.lighting.rim.visible and not w.lighting.frame.visible and not w.lighting.atmosphere.glow_enabled,
		"smooth turns off expensive passes")
	w.queue_free()
	await process_frame
	quit(errors)
