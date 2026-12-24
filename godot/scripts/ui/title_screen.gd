extends Control
const UI = preload("res://scripts/ui/journey_style.gd")
const VisualBudget := preload("res://scripts/env/visual_budget.gd")
const Slots = preload("res://scripts/ui/save_slots.gd")
const Backdrop = preload("res://scripts/ui/sunrise_backdrop.gd")
var canvas := Control.new()
var art := Backdrop.new()
var menu: VBoxContainer
var services: Node
var web: Object
var records: Array
var busy := false

func _ready() -> void:
	Input.emulate_mouse_from_touch = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	services = get_node("/root/Voyage")
	web = services.web
	add_child(art)
	add_child(canvas)
	resized.connect(_layout)
	art.set_reduced_motion(not services.enabled("motion"))
	# Fit landscape and tall phone aspect ratios at the same logical size.
	var shade := TextureRect.new()
	var tex := GradientTexture2D.new()
	tex.gradient = Gradient.new()
	tex.gradient.offsets = PackedFloat32Array([0.,.28,.62])
	tex.gradient.colors = PackedColorArray([Color("#0c2637cb"),Color("#0a253870"),Color("#0a253800")])
	shade.texture = tex
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu = UI.column(canvas,10)
	menu.custom_minimum_size.x = 280
	_layout()
	if web: web.titleReady()
	records = services.info()
	_main_menu()

func _layout() -> void:
	UI.fit(canvas,size)
	if menu: menu.position = Vector2(roundf(canvas.size.x*.092),roundf((canvas.size.y-416.)*.5))

func _clear() -> void:
	for item in menu.get_children():
		menu.remove_child(item)
		item.queue_free()
	menu.size = Vector2.ZERO

func _main_menu() -> void:
	_clear()
	UI.label(menu,"T O U H O U    /    T R A V E L",14,UI.GOLD)
	UI.label(menu,"幻想乡巡游",58,UI.CREAM,true)
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 12
	spacer.draw.connect(func():
		var gold := Color("#ffdf9aae")
		for side in [-1,1]:
			var mid := Vector2(spacer.size.x*.5,5.)
			spacer.draw_line(mid+Vector2(side*10,0),mid+Vector2(side*(mid.x-2),0),gold,1.,true)
			spacer.draw_line(mid+Vector2(side*5,0),mid+Vector2(0,-4),gold,1.3,true)
			spacer.draw_line(mid+Vector2(side*5,0),mid+Vector2(0,4),gold,1.3,true)
	)
	menu.add_child(spacer)
	UI.button(menu,"开始游戏",_start.bind(services.active),true,54,21)
	UI.button(menu,"存档",_slots)
	UI.button(menu,"设置",_settings)
	UI.button(menu,"退出游戏",_quit)
	UI.label(menu,"%s    /    存档 0%d" % [ProjectSettings.get_setting("application/config/version", "0.25.0"),services.active],15,UI.CREAM)

	for item in menu.get_children():
		if item is Button:
			var focus := UI.panel(Color.TRANSPARENT,UI.GOLD)
			focus.set_border_width_all(2)
			item.add_theme_stylebox_override("focus",focus)
		if services.enabled("motion"):
			item.modulate.a = 0.
			create_tween().tween_property(item,"modulate:a",1.,.36).set_delay(.045*item.get_index())

func _slots() -> void:
	menu.hide()
	var dialog := Slots.new()
	canvas.add_child(dialog)
	dialog.chosen.connect(_start)
	dialog.cancelled.connect(func(): dialog.queue_free(); menu.show())

func _start(slot: int) -> void:
	if busy: return
	if records[slot-1] is Dictionary and records[slot-1].get("unreadable",false):
		_slots()
		return
	busy = true
	services.launched = true
	services.select(slot)
	var curtain := ColorRect.new()
	add_child(curtain)
	curtain.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	curtain.color = Color(0.,0.,0.,0.)
	for button in canvas.find_children("*","Button",true,false):
		button.disabled = true
	await create_tween().tween_property(curtain,"color:a",1.,.55 if services.enabled("motion") else .15).set_trans(Tween.TRANS_SINE).finished
	art.queue_free()
	if web:
		web.startWorld(slot)
		await get_tree().create_timer(1.65,false).timeout
	var native: bool = not OS.has_feature("web")
	# Yield to finish GUI input delivery before freeing the title.
	get_tree().change_scene_to_file.call_deferred("res://android_boot.tscn" if native else "res://world.tscn")

func _settings() -> void:
	if web:
		web.titleSettings()
		return
	_clear()
	UI.label(menu,"设置",42,UI.GOLD,true)
	for key: String in ["music","motion"]:
		var caption: String = {"music":"背景音乐","motion":"动态背景"}[key]
		UI.button(menu, caption+"    /    "+("开启" if services.enabled(key) else "关闭"), _toggle.bind(key))
	var quality: String = str(services.preference("graphics","auto"))
	UI.button(menu,"画质    /    "+str(VisualBudget.LABELS.get(quality,"自动")),func():
		var next: String = VisualBudget.PROFILES[(VisualBudget.PROFILES.find(quality)+1)%VisualBudget.PROFILES.size()]
		services.change("graphics",next)
		_settings())
	var themes := {"stg":"原作","note":"手账","wa":"和风","classic":"经典"}
	var pref := ConfigFile.new()
	pref.load("user://ui.cfg")
	var current: String = pref.get_value("ui","theme","stg")
	UI.button(menu, "界面风格    /    "+str(themes.get(current,"原作")), func():
		var next: String = themes.keys()[(themes.keys().find(current)+1)%themes.size()]
		pref.set_value("ui","theme",next)
		pref.save("user://ui.cfg")
		_settings())
	UI.button(menu,"返回",_main_menu,true)

func _toggle(key: String) -> void:
	services.change(key, not services.enabled(key))
	art.set_reduced_motion(not services.enabled("motion"))
	_settings()

func _quit() -> void:
	if not busy: services.request_exit()
