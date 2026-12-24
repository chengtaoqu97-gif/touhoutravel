extends Control
## Give Android a visible 2D frame before any world resources or GPU work.
const WORLD := "res://world.tscn"
const START_PENDING := "user://android-start-v214.pending"
var card := preload("res://scripts/ui/travel_card.gd").new()
var _shown := 0.
var _recovery := false
@onready var status: Label = $Center/Column/Status

func _ready() -> void:
	set_process(false)
	get_viewport().disable_3d = true
	# An interrupted launch must not alter player data or settings.
	_recovery = FileAccess.file_exists(START_PENDING)
	$Center.hide()
	add_child(card)
	card.setup(status,_recovery)
	var marker := FileAccess.open(START_PENDING, FileAccess.WRITE)
	if marker:
		marker.store_8(1)
		marker.close()
	_stage("正在读取场景")
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	if _recovery:
		_open_world(false)
		return
	# Keep the UI responsive during decoding, with a single loader for the APK.
	var err := ResourceLoader.load_threaded_request(WORLD, "PackedScene", false)
	if err == OK:
		set_process(true)
	else:
		_open_world.call_deferred(false)

func _process(delta: float) -> void:
	_shown += delta
	var progress: Array = []
	var state := ResourceLoader.load_threaded_get_status(WORLD, progress)
	if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if not progress.is_empty():
			card.advance(.08+progress[0]*.51)
			status.text = "正在读取场景 · %d%%" % int(progress[0]*100.0)
		return
	if _shown < 1.9: return
	set_process(false)
	_stage("正在准备幻想乡")
	_open_world.call_deferred(state != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE)

func _stage(label: String) -> void:
	card.advance({"正在读取场景":.08,"正在准备幻想乡":.61,"正在准备魔理莎":.69,"正在绘制第一帧":1.}.get(label,minf(.94,card.fill.anchor_right+.04)))
	status.text = ("兼容模式 · " if _recovery else "") + label
	print("TouhouTravel Android: ", label)

func _open_world(has_request: bool) -> void:
	var scene: PackedScene
	if has_request:
		scene = ResourceLoader.load_threaded_get(WORLD) as PackedScene
	if scene == null:
		_stage("正在重新读取场景")
		await get_tree().process_frame
		scene = ResourceLoader.load(WORLD, "PackedScene", ResourceLoader.CACHE_MODE_REUSE) as PackedScene
	if scene == null or not scene.can_instantiate():
		_stage("场景读取失败 · A01，请检查安装包是否完整")
		return
	await get_tree().process_frame
	_stage("正在准备魔理莎")
	var world := scene.instantiate()
	if world == null or not world.has_signal("android_stage") or not world.has_signal("android_ready"):
		if world != null:
			world.free()
		_stage("场景初始化失败 · A02，请检查安装包版本")
		return
	world.set("android_recovery", _recovery)
	world.set("boot_render_pending", true)
	world.connect("android_stage", _stage)
	world.connect("android_ready", _reveal.bind(world), CONNECT_ONE_SHOT)
	get_tree().root.add_child(world)
	get_tree().current_scene = world

func _reveal(world: Node) -> void:
	# Don't compile the landscape and shadow passes behind an opaque comic.
	var hud: Object = world.get("api")
	world.tree_exiting.connect(get_parent().queue_free,CONNECT_ONE_SHOT)
	if is_instance_valid(hud) and is_instance_valid(hud.prologue) and hud.prologue.is_open():
		hide()
		await hud.prologue.finished
		show()
	_stage("正在绘制第一帧")
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	if not is_instance_valid(world) or not world.is_inside_tree(): return
	world.finish_boot_render()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if visible and not _recovery:
		await create_tween().tween_property(self,"modulate:a",0.,.34).finished
	get_parent().hide()
	card.release_picture()
	print("TouhouTravel Android: world ready")
	for _i in 12:
		await RenderingServer.frame_post_draw
	if FileAccess.file_exists(START_PENDING):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(START_PENDING))
	get_parent().queue_free()

func _notification(what: int) -> void:
	if what == NOTIFICATION_OS_MEMORY_WARNING and is_instance_valid(card):
		card.release_picture()
		_recovery = true
