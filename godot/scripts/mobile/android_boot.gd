extends Control
## Give Android a visible 2D frame before any world resources or GPU work.
const WORLD := "res://world.tscn"
@onready var status: Label = $Center/Column/Status

func _ready() -> void:
	set_process(false)
	get_viewport().disable_3d = true
	await get_tree().process_frame
	await get_tree().process_frame
	# Keep the UI responsive during decoding, with a single loader for the APK.
	var err := ResourceLoader.load_threaded_request(WORLD, "PackedScene", false)
	if err == OK:
		set_process(true)
	else:
		_open_world.call_deferred(false)

func _process(_delta: float) -> void:
	var progress: Array = []
	var state := ResourceLoader.load_threaded_get_status(WORLD, progress)
	if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if not progress.is_empty():
			status.text = "正在读取场景 · %d%%" % int(progress[0]*100.0)
		return
	set_process(false)
	_stage("正在准备幻想乡")
	_open_world.call_deferred(state != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE)

func _stage(label: String) -> void:
	status.text = label
	print("TouhouTravel Android: ", label)

func _open_world(has_request: bool) -> void:
	var scene: PackedScene
	if has_request:
		scene = ResourceLoader.load_threaded_get(WORLD) as PackedScene
	if scene == null:
		_stage("正在重新读取场景")
		await get_tree().process_frame
		scene = ResourceLoader.load(WORLD, "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	if scene == null or not scene.can_instantiate():
		_stage("场景读取失败 · A01，请检查安装包是否完整")
		return
	await get_tree().process_frame
	var world := scene.instantiate()
	if world == null or not world.has_signal("android_stage") or not world.has_signal("android_ready"):
		if world != null:
			world.free()
		_stage("场景初始化失败 · A02，请检查安装包版本")
		return
	world.connect("android_stage", _stage)
	world.connect("android_ready", _reveal, CONNECT_ONE_SHOT)
	get_tree().root.add_child(world)
	get_tree().current_scene = world

func _reveal() -> void:
	_stage("正在绘制第一帧")
	get_viewport().disable_3d = false
	# Keep the opaque card in place until the camera has rendered the spawn.
	await get_tree().process_frame
	await get_tree().process_frame
	get_parent().queue_free()
	print("TouhouTravel Android: world ready")
