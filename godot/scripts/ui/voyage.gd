extends Node
## The active journey is session-wide. The three saves are independent of rhythm scores.
var ui_fonts: Array[Font] = []
const CONFIG := "user://journey.cfg"
const LEGACY := "user://flight-progress.json"
const COUNT := 3
var active := 1
var launched := false
var settings := ConfigFile.new()
var clicks := AudioStreamPlayer.new()
var web: Object

func _ready() -> void:
	if OS.has_feature("web"):
		web = JavaScriptBridge.get_interface("Genso")
	settings.load(CONFIG)
	active = clampi(int(settings.get_value("ui","active",1)),1,COUNT)
	# The existing typefaces are font subsets. Supply the new glyphs without
	# changing the existing type treatment of the manga, HUD or dialogue.
	# Runtime loading keeps this autoload parsable on the very first editor import.
	var fallback := load("res://scripts/ui/JourneyUI.otf") as Font
	var rematch := load("res://scripts/ui/JourneyRematch.otf") as Font
	fallback.fallbacks = [rematch]
	ui_fonts.append(fallback)
	ui_fonts.append(rematch)
	for path in ["res://scripts/mobile/NativeHud.otf","res://ui/themes/fonts/ui-Brush.ttf","res://ui/themes/fonts/ui-Hand.ttf"]:
		var font := load(path) as Font
		ui_fonts.append(font)
		if not fallback in font.fallbacks:
			font.fallbacks = [fallback]
	var clip_path := "res://audio/sfx/ui_ok.ogg"
	if ResourceLoader.exists(clip_path):
		clicks.stream = load(clip_path)
		clicks.volume_linear = 0.42
	else:
		var sound := AudioStreamWAV.new()
		sound.mix_rate = 22050
		sound.format = AudioStreamWAV.FORMAT_16_BITS
		var pcm := PackedByteArray()
		pcm.resize(4200)
		for i in 2100:
			var t := float(i)/22050.
			var tone := sin(TAU*932.*t)+.45*sin(TAU*1397.*t)
			pcm.encode_s16(i*2, int(7100.*tone*exp(-52.*t)*minf(1.,t/.002)))
		sound.data = pcm
		clicks.stream = sound
	clicks.max_polyphony = 3
	add_child(clicks)
	get_tree().node_added.connect(_connect_click)

func _connect_click(node: Node) -> void:
	if node is BaseButton and not node.button_down.is_connected(_click):
		node.button_down.connect(_click)

func _click() -> void:
	if web:
		var options: Variant = JSON.parse_string(web.options())
		if options is Dictionary and not options.get("audio", true): return
	elif not enabled("clicks"): return
	clicks.play()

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
