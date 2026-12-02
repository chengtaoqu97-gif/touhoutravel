extends Control
## Paint a loading screen before opening the packed world and its textures.
const WORLD := "res://world.tscn"
@onready var status: Label = $Center/Column/Status

func _ready() -> void:
	if ResourceLoader.load_threaded_request(WORLD) != OK:
		status.text = "场景读取失败，请重新打开游戏"
		set_process(false)

func _process(_delta: float) -> void:
	var progress: Array = []
	match ResourceLoader.load_threaded_get_status(WORLD, progress):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if not progress.is_empty():
				status.text = "正在读取场景 · %d%%" % int(progress[0]*100.0)
		ResourceLoader.THREAD_LOAD_LOADED:
			set_process(false)
			status.text = "正在准备幻想乡"
			_open_world.call_deferred()
		_:
			set_process(false)
			status.text = "场景读取失败，请重新打开游戏"

func _open_world() -> void:
	var scene := ResourceLoader.load_threaded_get(WORLD) as PackedScene
	if scene == null:
		status.text = "场景读取失败，请重新打开游戏"
		return
	# Yield once so the loading UI is presented before the geography is decoded.
	await get_tree().process_frame
	var world := scene.instantiate()
	world.android_stage.connect(func(label: String): status.text = label)
	world.android_ready.connect(get_parent().queue_free)
	get_tree().root.add_child(world)
	get_tree().current_scene = world
