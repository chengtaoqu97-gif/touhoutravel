extends ColorRect
signal chosen(enter: bool)
const UI = preload("res://scripts/ui/journey_style.gd")
const FONT = preload("res://scripts/interior/scarlet_ui.otf")
var enter_button: Button
var decline_button: Button
var frame: PanelContainer
var _decided := false

func _ready() -> void:
	color = Color("#130d244d")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame = PanelContainer.new()
	add_child(frame)
	var style := UI.panel(Color("#251b34f5"),Color("#e9be84"))
	style.set_content_margin_all(24)
	frame.add_theme_stylebox_override("panel",style)
	var content := UI.column(frame,14)
	content.custom_minimum_size.x = 330
	var tag := UI.label(content,"红魔馆  ·  不动的大图书馆",17,Color("#e8bf8e"))
	tag.add_theme_font_override("font",FONT)
	var title := UI.label(content,"前有迷雾笼罩……",30,UI.CREAM)
	title.add_theme_font_override("font",FONT)
	var note := UI.label(content,"保持安静。跑步超过两秒或攻击会惊动她。",16,Color("#e2cee9"))
	note.add_theme_font_override("font",FONT)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation",12)
	content.add_child(buttons)
	enter_button = UI.button(buttons,"进入",_finish.bind(true),true,56.,20)
	decline_button = UI.button(buttons,"先不进",_finish.bind(false),false,56.,20)
	for button: Button in [enter_button,decline_button]:
		button.add_theme_font_override("font",FONT)
	resized.connect(_fit)
	_fit.call_deferred()
func _fit() -> void:
	var s := frame.get_combined_minimum_size()
	var factor := clampf(minf(size.x/435.,size.y/300.),.35,1.75)
	frame.size = s
	frame.position = ((size-s*factor)*.5).floor()
	frame.scale = Vector2.ONE*factor
func _finish(enter: bool) -> void:
	if _decided: return
	_decided = true
	chosen.emit(enter)
func route(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE,KEY_BACKSPACE]: _finish(false)
		elif event.keycode in [KEY_ENTER,KEY_KP_ENTER]: _finish(true)
	if event is InputEventScreenTouch and event.pressed:
		# Native HUD normally disables mouse emulation. Touch and mouse both
		# resolve to the same two controls; consuming it prevents a second shot.
		for button: Button in [enter_button,decline_button]:
			if button.get_global_rect().has_point(event.position):
				get_viewport().set_input_as_handled()
				_finish(button==enter_button)
				return
