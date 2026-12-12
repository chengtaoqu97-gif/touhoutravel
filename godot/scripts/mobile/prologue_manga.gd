extends CanvasLayer
## Touhou Sangetsusei-style Manga Prologue Cutscene for Native Android.
signal finished

const CONFIG_PATH := "user://prologue.cfg"
const BODY_FONT := preload("res://scripts/mobile/NativeHud.otf")

const PANELS := [
	{
		"act": "01 / 06",
		"img": "res://ui/prologue/p1.jpg",
		"corner": "幻想乡的一天",
		"speaker": "",
		"text": "晨曦洒进魔法森林，林间的鸟儿欢快地歌唱着，幻想乡迎来了宁静而明媚的一天……",
		"fx": "",
		"sfx": ""
	},
	{
		"act": "02 / 06",
		"img": "res://ui/prologue/p2.jpg",
		"corner": "",
		"speaker": "雾雨魔理莎",
		"text": "「马上就要成功了……」",
		"fx": "",
		"sfx": ""
	},
	{
		"act": "03 / 06",
		"img": "res://ui/prologue/p3a.jpg",
		"corner": "",
		"speaker": "雾雨魔理莎",
		"text": "（山林猛地剧烈震动，魔理莎手一滑，整瓶魔药试管掉进了坩埚！）「呜哇！」",
		"fx": "shake",
		"sfx": "轰隆——！"
	},
	{
		"act": "03 / 06",
		"img": "res://ui/prologue/p3b.jpg",
		"corner": "",
		"speaker": "雾雨魔理莎",
		"text": "（坩埚轰然爆炸，魔理莎被炸得一身黑灰，无奈地说）「这到底什么情况……」",
		"fx": "boom",
		"sfx": "BOOM!!"
	},
	{
		"act": "04 / 06",
		"img": "res://ui/prologue/p4.jpg",
		"corner": "",
		"speaker": "雾雨魔理莎 · 思索",
		"text": "（空气中有混乱的魔力流动！）",
		"fx": "",
		"sfx": ""
	},
	{
		"act": "05 / 06",
		"img": "res://ui/prologue/p5.jpg",
		"corner": "",
		"speaker": "雾雨魔理莎",
		"text": "（魔理莎坚定地握紧木扫把）「一定是异变发生了！」",
		"fx": "shake",
		"sfx": "刷——！"
	},
	{
		"act": "06 / 06",
		"img": "res://ui/prologue/p6.jpg",
		"corner": "",
		"speaker": "雾雨魔理莎",
		"text": "（骑上扫把飞越魔法森林上空，自信地笑）「我不能落在灵梦后面Daze ☆」",
		"fx": "",
		"sfx": "Daze ☆"
	},
]

var _root: Control
var _frame_panel: PanelContainer
var _img: TextureRect
var _flash: ColorRect
var _corner_box: PanelContainer
var _corner_label: Label
var _sfx_label: Label
var _act_label: Label
var _speaker_label: Label
var _text_label: Label
var _skip_btn: Button
var _prev_btn: Button
var _next_btn: Button
var _index := 0
var _full_text := ""
var _shown_chars := 0.0
var _active := false

static func has_seen() -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(CONFIG_PATH) == OK and bool(cfg.get_value("prologue", "seen_v19", false))

static func mark_seen() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("prologue", "seen_v19", true)
	cfg.save(CONFIG_PATH)

func _ready() -> void:
	layer = 50
	_build()
	hide()

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var bg := ColorRect.new()
	bg.color = Color("#0c1314f2")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	_root.add_child(margin)

	var page := PanelContainer.new()
	var page_style := StyleBoxFlat.new()
	page_style.bg_color = Color("#f5ebd4")
	page_style.border_color = Color("#251c16")
	page_style.set_border_width_all(3)
	page_style.set_corner_radius_all(10)
	page_style.set_content_margin_all(12)
	page.add_theme_stylebox_override("panel", page_style)
	margin.add_child(page)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	page.add_child(col)

	var top := HBoxContainer.new()
	col.add_child(top)
	_act_label = _mk_label("序幕 · 分镜 01 / 06", 18, Color("#3a2b1e"))
	_act_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_act_label)
	_skip_btn = _mk_btn("跳过剧情 ⏭", _finish)
	top.add_child(_skip_btn)

	_frame_panel = PanelContainer.new()
	_frame_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color("#121719")
	frame_style.border_color = Color("#1e1611")
	frame_style.set_border_width_all(3)
	_frame_panel.add_theme_stylebox_override("panel", frame_style)
	col.add_child(_frame_panel)

	var stage_ctrl := Control.new()
	stage_ctrl.clip_contents = true
	_frame_panel.add_child(stage_ctrl)

	_img = TextureRect.new()
	_img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	stage_ctrl.add_child(_img)

	_flash = ColorRect.new()
	_flash.color = Color(1.0, 0.96, 0.82, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_ctrl.add_child(_flash)

	_corner_box = PanelContainer.new()
	var cstyle := StyleBoxFlat.new()
	cstyle.bg_color = Color("#fff9eaee")
	cstyle.border_color = Color("#251c16")
	cstyle.set_border_width_all(2)
	cstyle.set_content_margin_all(8)
	_corner_box.add_theme_stylebox_override("panel", cstyle)
	_corner_box.position = Vector2(18, 16)
	stage_ctrl.add_child(_corner_box)
	_corner_label = _mk_label("幻想乡的一天", 24, Color("#251c16"))
	_corner_box.add_child(_corner_label)

	_sfx_label = _mk_label("", 36, Color("#ff4c3b"))
	_sfx_label.add_theme_color_override("font_outline_color", Color("#1e1611"))
	_sfx_label.add_theme_constant_override("outline_size", 8)
	_sfx_label.set_anchor(SIDE_LEFT, 0.72)
	_sfx_label.set_anchor(SIDE_TOP, 0.10)
	stage_ctrl.add_child(_sfx_label)

	# Tap overlay on artwork to advance
	var tap_btn := Button.new()
	tap_btn.flat = true
	tap_btn.focus_mode = Control.FOCUS_NONE
	tap_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tap_btn.pressed.connect(_advance)
	stage_ctrl.add_child(tap_btn)

	# Dialogue box
	var dlg := PanelContainer.new()
	var dstyle := StyleBoxFlat.new()
	dstyle.bg_color = Color("#fffbf0")
	dstyle.border_color = Color("#251c16")
	dstyle.set_border_width_all(2)
	dstyle.set_corner_radius_all(6)
	dstyle.set_content_margin_all(10)
	dlg.add_theme_stylebox_override("panel", dstyle)
	col.add_child(dlg)
	var dcol := VBoxContainer.new()
	dcol.add_theme_constant_override("separation", 4)
	dlg.add_child(dcol)
	_speaker_label = _mk_label("", 18, Color("#9a3d24"))
	dcol.add_child(_speaker_label)
	_text_label = _mk_label("", 20, Color("#231a13"))
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.custom_minimum_size = Vector2(0, 52)
	dcol.add_child(_text_label)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	col.add_child(foot)
	_prev_btn = _mk_btn("上一格", func(): if _index > 0: _show_panel(_index - 1))
	foot.add_child(_prev_btn)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spacer)
	_next_btn = _mk_btn("下一格 ▶", _advance)
	foot.add_child(_next_btn)

func _mk_label(text: String, size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font", BODY_FONT)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	return lbl

func _mk_btn(title: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(110, 42)
	b.add_theme_font_override("font", BODY_FONT)
	b.add_theme_font_size_override("font_size", 18)
	var st := StyleBoxFlat.new()
	st.bg_color = Color("#251c16")
	st.set_corner_radius_all(6)
	st.content_margin_left = 14
	st.content_margin_right = 14
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", st)
	b.add_theme_color_override("font_color", Color("#ffe6a5"))
	b.add_theme_color_override("font_hover_color", Color("#fff5d2"))
	b.add_theme_color_override("font_pressed_color", Color("#ffd570"))
	b.pressed.connect(action)
	return b

func is_open() -> bool:
	return _active

func open() -> void:
	_active = true
	show()
	_show_panel(0)

func _input(event: InputEvent) -> void:
	if not _active: return
	if event is InputEventScreenTouch:
		if event.pressed:
			var pos: Vector2 = event.position
			if is_instance_valid(_skip_btn) and _skip_btn.get_global_rect().grow(10.0).has_point(pos):
				_finish()
			elif is_instance_valid(_prev_btn) and not _prev_btn.disabled and _prev_btn.get_global_rect().grow(10.0).has_point(pos):
				_show_panel(_index - 1)
			elif is_instance_valid(_next_btn) and _next_btn.get_global_rect().grow(10.0).has_point(pos):
				_advance()
			else:
				_advance()
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_RIGHT]:
			_advance()
		elif event.keycode == KEY_LEFT and _index > 0:
			_show_panel(_index - 1)
		elif event.keycode == KEY_ESCAPE:
			_finish()
		get_viewport().set_input_as_handled()

func _show_panel(i: int) -> void:
	_index = i
	var p: Dictionary = PANELS[i]
	_act_label.text = "序幕 · 分镜 " + str(p.act)
	var path := str(p.img)
	if ResourceLoader.exists(path):
		_img.texture = load(path)
	_img.modulate.a = 0.0
	create_tween().tween_property(_img, "modulate:a", 1.0, 0.28)

	var corner := str(p.corner)
	_corner_box.visible = not corner.is_empty()
	_corner_label.text = corner

	var sfx := str(p.sfx)
	_sfx_label.visible = not sfx.is_empty()
	_sfx_label.text = sfx

	var speaker := str(p.speaker)
	_speaker_label.visible = not speaker.is_empty()
	_speaker_label.text = speaker

	_full_text = str(p.text)
	_shown_chars = 0.0
	_text_label.text = ""
	_prev_btn.disabled = i == 0
	_next_btn.text = "骑上扫把 · 启程幻想乡 ☆" if i == PANELS.size() - 1 else "下一格 ▶"

	var fx := str(p.fx)
	if fx == "boom":
		_flash.color.a = 0.95
		create_tween().tween_property(_flash, "color:a", 0.0, 0.65)
	if fx == "shake" or fx == "boom":
		var base := _frame_panel.position
		var tw := create_tween()
		for k in 5:
			var dx := 10.0 if k % 2 == 0 else -10.0
			tw.tween_property(_frame_panel, "position", base + Vector2(dx, -dx * 0.4), 0.06)
		tw.tween_property(_frame_panel, "position", base, 0.06)

func _process(dt: float) -> void:
	if not _active: return
	if _shown_chars < float(_full_text.length()):
		_shown_chars = minf(float(_full_text.length()), _shown_chars + dt * 42.0)
		_text_label.text = _full_text.substr(0, int(_shown_chars))

func _advance() -> void:
	if not _active: return
	if int(_shown_chars) < _full_text.length():
		_shown_chars = float(_full_text.length())
		_text_label.text = _full_text
		return
	if _index < PANELS.size() - 1:
		_show_panel(_index + 1)
	else:
		_finish()

func _finish() -> void:
	if not _active: return
	_active = false
	mark_seen()
	hide()
	finished.emit()
