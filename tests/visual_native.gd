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
	check(w.visual_budget.profile=="high" and w.visual_budget.best_allowed==0 and w._perf_tier==0,"initial load reads high and starts at full portable resolution")
	var terrain: Node = w.terrain_tiles
	w.pack.amounts[0] = 7
	w.api._show_settings()
	_find(w.api.bag_rows,"画质").pressed.emit()
	check(w.visual_budget.profile=="balanced" and w.visual_budget.best_allowed==1,"actual settings menu selects balanced")
	_find(w.api.bag_rows,"画质").pressed.emit()
	check(w.visual_budget.profile=="low" and w._perf_tier==2,"actual settings menu switches to smooth")
	check(w.api.quality_label.text.contains("流畅") and w.api.quality_label.text.contains("3D "),"HUD reads actual running tier")
	check(w.pack.amounts[0]==7 and terrain==w.terrain_tiles,"live graphics switch leaves save state and terrain nodes intact")
	check(not w.lighting.rim.visible and not w.lighting.frame.visible and not w.lighting.atmosphere.glow_enabled,
		"smooth turns off expensive passes")
	_find(w.api.bag_rows,"画质").pressed.emit()
	check(w.visual_budget.profile=="auto" and w._perf_tier==1,"auto starts balanced before checking headroom")
	for i in 440: w._apply_tier(w.visual_budget.advance(.016, 0))
	check(w._perf_tier == 0,"auto promotes from balanced on a sustained fast device")
	await process_frame
	check(w.lighting.frame.visible and w.lighting.film.get_shader_parameter("compact"),"handheld AA does not require MSAA")
	var samples := []
	for i in 70:
		w._apply_tier(w.visual_budget.advance(.052,240))
		if i in [0,22,69]: samples.append(w._perf_tier)
	check(samples==[0,1,2],"live governor steps down under sustained bullet load")
	for i in 510: w._apply_tier(w.visual_budget.advance(.016,240))
	check(w._perf_tier==2 and w.terrain_tiles==terrain,"no promotion during active barrage or terrain rebuild")
	for i in 1050: w._apply_tier(w.visual_budget.advance(.016,0))
	check(w._perf_tier==0 and w.pack.amounts[0]==7,"promotes to full resolution when sustained load ends; inventory preserved")
	w._notification(Node.NOTIFICATION_OS_MEMORY_WARNING)
	w._command(["quality","high"])
	await process_frame
	check(w._perf_tier==2 and w.visual_budget.locked and root.scaling_3d_scale <= .581, "memory warning survives another graphics request")
	check(not w.lighting.frame.visible and root.msaa_3d == Viewport.MSAA_DISABLED, "no extra buffer in recovery")
	w.queue_free()
	await process_frame
	quit(errors)
