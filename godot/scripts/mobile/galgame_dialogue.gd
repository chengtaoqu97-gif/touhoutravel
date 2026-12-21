extends CanvasLayer
## Galgame dual-portrait dialogue overlay + non-blocking Spellcard full-body Cut-in (Android Native).
signal dialogue_finished(id: String)

const BODY_FONT := preload("res://scripts/mobile/NativeHud.otf")
const BRUSH_FONT := preload("res://ui/themes/fonts/ui-Brush.ttf")
const GATE_FONT := preload("res://scripts/mobile/GateUI.otf")
const GATE_POSES := {"sad":"speechless", "serious":"angry", "talk":"normal"}
const EXPR_LABELS := {
	"normal": "平常", "talk": "说话", "blush": "脸红", "sleep":"闭眼", "serious":"认真",
	"angry": "生气", "sad": "悲伤", "speechless": "无语", "smile": "笑"
}
const CHAR_COLORS := {
	"marisa": Color("#ffd86b"),
	"cirno": Color("#7ce2ff"),
	"rumia": Color("#f06c9b"),
	"aya": Color("#ff6b4a"),
	"meiling": Color("#8af4c4"),
}
const CHAR_NAMES := {
	"marisa": "雾雨魔理莎",
	"cirno": "琪露诺",
	"rumia": "露米娅",
	"aya": "射命丸文",
	"meiling": "红美铃",
}

var _dlg_root: Control
var _left_card: PanelContainer
var _right_card: PanelContainer
var _left_img: TextureRect
var _right_img: TextureRect
var _name_badge: PanelContainer
var _name_label: Label
var _expr_label: Label
var _text_label: Label
var _hint_label: Label
var _skip_btn: Button
var _choices: Array[Dictionary] = []
var _choice_menu: VBoxContainer
var _closing := false
var _silent: ShaderMaterial
var _shutter_flash: ColorRect
var _shutter_sfx: AudioStreamPlayer
var _shutter_tween: Tween

var _cutin_root: Control
var _cutin_band: PanelContainer
var _cutin_img: TextureRect
var _cutin_who: Label
var _cutin_spell: Label
var _cutin_timer: Timer
var _cutin_tween: Tween

var _active := false
var _dlg_id := ""
var _lines: Array = []
var _idx := 0
var _full_text := ""
var _shown := 0.0
var _left_char := ""
var _right_char := ""

func _ready() -> void:
	layer = 45
	_build_dialogue()
	_build_cutin()
	_init_shutter_audio()
	_dlg_root.hide()
	_cutin_root.hide()

func _build_dialogue() -> void:
	_dlg_root = Control.new()
	_dlg_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_dlg_root)

	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.05, 0.09, 0.56)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dlg_root.add_child(shade)

	# Left & right portrait cards
	_left_card = _make_portrait_card(true)
	_left_img = _left_card.get_meta("img") as TextureRect
	_dlg_root.add_child(_left_card)

	_right_card = _make_portrait_card(false)
	_right_img = _right_card.get_meta("img") as TextureRect
	_dlg_root.add_child(_right_card)

	# Tap anywhere to advance
	var tap := Button.new()
	tap.flat = true
	tap.focus_mode = Control.FOCUS_NONE
	tap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tap.pressed.connect(_advance)
	_dlg_root.add_child(tap)

	# Top-right skip button
	_skip_btn = Button.new()
	var skip := _skip_btn
	skip.text = "跳过对话 ⏭"
	skip.focus_mode = Control.FOCUS_NONE
	skip.add_theme_font_override("font", BODY_FONT)
	skip.add_theme_font_size_override("font_size", 17)
	var sst := StyleBoxFlat.new()
	sst.bg_color = Color("#161d2ed8")
	sst.border_color = Color("#ffd88299")
	sst.set_border_width_all(2)
	sst.set_corner_radius_all(18)
	sst.content_margin_left = 14
	sst.content_margin_right = 14
	sst.content_margin_top = 6
	sst.content_margin_bottom = 6
	skip.add_theme_stylebox_override("normal", sst)
	skip.add_theme_stylebox_override("hover", sst)
	skip.add_theme_stylebox_override("pressed", sst)
	skip.add_theme_color_override("font_color", Color("#ffefc2"))
	skip.set_anchor(SIDE_LEFT, 1.0)
	skip.set_anchor(SIDE_RIGHT, 1.0)
	skip.offset_left = -152
	skip.offset_right = -22
	skip.offset_top = 18
	skip.offset_bottom = 56
	skip.pressed.connect(_finish)
	_dlg_root.add_child(skip)

	# Bottom Galgame text box
	var box_holder := Control.new()
	box_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box_holder.set_anchor(SIDE_LEFT, 0.05)
	box_holder.set_anchor(SIDE_RIGHT, 0.95)
	box_holder.set_anchor(SIDE_TOP, 0.67)
	box_holder.set_anchor(SIDE_BOTTOM, 0.96)
	_dlg_root.add_child(box_holder)

	var box := PanelContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bst := StyleBoxFlat.new()
	bst.bg_color = Color("#0c1324e8")
	bst.border_color = Color("#f2cf7ec4")
	bst.set_border_width_all(2)
	bst.set_corner_radius_all(14)
	bst.content_margin_left = 24
	bst.content_margin_right = 24
	bst.content_margin_top = 18
	bst.content_margin_bottom = 14
	box.add_theme_stylebox_override("panel", bst)
	box_holder.add_child(box)

	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 8)
	box.add_child(v)

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 10)
	v.add_child(head)

	_name_badge = PanelContainer.new()
	_name_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nst := StyleBoxFlat.new()
	nst.bg_color = Color("#241b12ee")
	nst.border_color = Color("#ffd86b")
	nst.set_border_width_all(2)
	nst.set_corner_radius_all(8)
	nst.content_margin_left = 14
	nst.content_margin_right = 14
	nst.content_margin_top = 4
	nst.content_margin_bottom = 4
	_name_badge.add_theme_stylebox_override("panel", nst)
	head.add_child(_name_badge)

	_name_label = Label.new()
	_name_label.add_theme_font_override("font", BRUSH_FONT)
	_name_label.add_theme_font_size_override("font_size", 24)
	_name_label.add_theme_color_override("font_color", Color("#ffe7a0"))
	_name_badge.add_child(_name_label)

	_expr_label = Label.new()
	_expr_label.add_theme_font_override("font", BODY_FONT)
	_expr_label.add_theme_font_size_override("font_size", 16)
	_expr_label.add_theme_color_override("font_color", Color("#c8d6f0"))
	head.add_child(_expr_label)

	_text_label = Label.new()
	_text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_label.add_theme_font_override("font", BODY_FONT)
	_text_label.add_theme_font_size_override("font_size", 23)
	_text_label.add_theme_color_override("font_color", Color("#fff8eb"))
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_text_label)

	_hint_label = Label.new()
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint_label.add_theme_font_override("font", BODY_FONT)
	_hint_label.add_theme_font_size_override("font_size", 15)
	_hint_label.add_theme_color_override("font_color", Color("#ffd87a"))
	_hint_label.text = "轻触画面继续 ▼"
	v.add_child(_hint_label)

	_choice_menu = VBoxContainer.new()
	_choice_menu.set_anchors_preset(Control.PRESET_CENTER)
	_choice_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_choice_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_choice_menu.add_theme_constant_override("separation",12)
	_choice_menu.hide()
	_dlg_root.add_child(_choice_menu)

	_silent = ShaderMaterial.new()
	_silent.shader = Shader.new()
	_silent.shader.code = """
shader_type canvas_item;
void fragment() {
	float y = dot(COLOR.rgb, vec3(0.2126, 0.7152, 0.0722));
	COLOR = vec4(vec3(y), COLOR.a);
}
"""

	_shutter_flash = ColorRect.new()
	_shutter_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shutter_flash.color = Color(1.0, 1.0, 1.0, 0.0)
	_shutter_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dlg_root.add_child(_shutter_flash)

func _make_portrait_card(is_left: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color("#111726")
	st.border_color = Color("#f5d78c99")
	st.set_border_width_all(3)
	st.set_corner_radius_all(12)
	st.set_content_margin_all(4)
	card.add_theme_stylebox_override("panel", st)
	if is_left:
		card.set_anchor(SIDE_LEFT, 0.05)
		card.set_anchor(SIDE_RIGHT, 0.34)
	else:
		card.set_anchor(SIDE_LEFT, 0.66)
		card.set_anchor(SIDE_RIGHT, 0.95)
	card.set_anchor(SIDE_TOP, 0.08)
	card.set_anchor(SIDE_BOTTOM, 0.72)
	var img := TextureRect.new()
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	card.add_child(img)
	card.set_meta("img", img)
	return card

func _build_cutin() -> void:
	_cutin_root = Control.new()
	_cutin_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_cutin_root)

	_cutin_band = PanelContainer.new()
	_cutin_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_band.set_anchor(SIDE_LEFT, 0.0)
	_cutin_band.set_anchor(SIDE_RIGHT, 1.0)
	_cutin_band.set_anchor(SIDE_TOP, 0.27)
	_cutin_band.set_anchor(SIDE_BOTTOM, 0.56)
	var cst := StyleBoxFlat.new()
	cst.bg_color = Color("#0c1124eb")
	cst.border_color = Color("#ffe082ee")
	cst.border_width_top = 4
	cst.border_width_bottom = 4
	_cutin_band.add_theme_stylebox_override("panel", cst)
	_cutin_root.add_child(_cutin_band)

	var inner := Control.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.clip_contents = true
	_cutin_band.add_child(inner)

	_cutin_img = TextureRect.new()
	_cutin_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cutin_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cutin_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	inner.add_child(_cutin_img)

	var text_col := VBoxContainer.new()
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.set_anchor(SIDE_LEFT, 0.05)
	text_col.set_anchor(SIDE_RIGHT, 0.62)
	text_col.set_anchor(SIDE_TOP, 0.16)
	text_col.set_anchor(SIDE_BOTTOM, 0.88)
	text_col.add_theme_constant_override("separation", 6)
	inner.add_child(text_col)

	_cutin_who = Label.new()
	_cutin_who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_who.add_theme_font_override("font", BODY_FONT)
	_cutin_who.add_theme_font_size_override("font_size", 20)
	_cutin_who.add_theme_color_override("font_color", Color("#ffe6a3"))
	_cutin_who.add_theme_color_override("font_outline_color", Color("#080d1c"))
	_cutin_who.add_theme_constant_override("outline_size", 6)
	text_col.add_child(_cutin_who)

	_cutin_spell = Label.new()
	_cutin_spell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_spell.add_theme_font_override("font", BRUSH_FONT)
	_cutin_spell.add_theme_font_size_override("font_size", 38)
	_cutin_spell.add_theme_color_override("font_color", Color("#ffffff"))
	_cutin_spell.add_theme_color_override("font_outline_color", Color("#110a24"))
	_cutin_spell.add_theme_constant_override("outline_size", 10)
	text_col.add_child(_cutin_spell)

	_cutin_timer = Timer.new()
	_cutin_timer.one_shot = true
	_cutin_timer.timeout.connect(_hide_cutin)
	add_child(_cutin_timer)

func is_open() -> bool:
	return _active

func _input(event: InputEvent) -> void:
	if not _active: return
	if _closing:
		get_viewport().set_input_as_handled()
		return
	if _choice_menu.visible:
		_choice_input(event)
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			var pos: Vector2 = event.position
			if is_instance_valid(_skip_btn) and _skip_btn.get_global_rect().grow(10.0).has_point(pos):
				_finish()
			else:
				_advance()
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_RIGHT]:
			_advance()
		elif event.keycode == KEY_ESCAPE:
			_finish()
		get_viewport().set_input_as_handled()

func open_dialogue(payload_json: String) -> void:
	var parsed: Variant = JSON.parse_string(payload_json)
	if not (parsed is Dictionary):
		dialogue_finished.emit("")
		return
	var data: Dictionary = parsed
	_dlg_id = str(data.get("id", ""))
	_closing = false
	_choices.clear()
	_choice_menu.hide()
	_skip_btn.show()
	var raw_choices: Variant = data.get("choices",[])
	if raw_choices is Array:
		for option: Variant in raw_choices:
			if option is Dictionary and not str(option.get("id","")).is_empty() and not str(option.get("text","")).is_empty():
				_choices.append(option)
	var raw_lines: Variant = data.get("lines", [])
	_lines = raw_lines if raw_lines is Array else []
	if _lines.is_empty():
		dialogue_finished.emit(_dlg_id)
		return
	_left_char = ""
	_right_char = ""
	for item_v: Variant in _lines:
		if item_v is Dictionary:
			var item: Dictionary = item_v
			var side: String = str(item.get("side", "left"))
			var cid: String = str(item.get("char", "marisa"))
			if side == "left" and _left_char.is_empty(): _left_char = cid
			elif side == "right" and _right_char.is_empty(): _right_char = cid
	if _dlg_id == "meiling_decline": _left_char = "marisa"
	var gate := _right_char == "meiling"
	_name_label.add_theme_font_override("font", GATE_FONT if gate else BRUSH_FONT)
	_text_label.add_theme_font_override("font", GATE_FONT if gate else BODY_FONT)
	_expr_label.add_theme_font_override("font", GATE_FONT if gate else BODY_FONT)
	_hint_label.add_theme_font_override("font", GATE_FONT if gate else BODY_FONT)
	_left_card.visible = not _left_char.is_empty()
	_right_card.visible = not _right_char.is_empty()
	if not _left_char.is_empty():
		_load_portrait(_left_card, _left_img, _left_char, "normal")
	if not _right_char.is_empty():
		_load_portrait(_right_card, _right_img, _right_char, "normal")
	_active = true
	_dlg_root.show()
	_dlg_root.modulate.a = 0.0
	create_tween().tween_property(_dlg_root, "modulate:a", 1.0, 0.22)
	_show_line(0)

func _load_portrait(card: PanelContainer, rect: TextureRect, char_id: String, expr: String) -> void:
	var png_path := "res://ui/portraits/%s/%s.png" % [char_id, expr]
	var jpg_path := "res://ui/portraits/%s/%s.jpg" % [char_id, expr]
	var is_cutout := false
	if char_id == "meiling":
		var path := "res://ui/portraits/meiling/%s.webp" % GATE_POSES.get(expr,expr)
		rect.texture = load(path if ResourceLoader.exists(path) else "res://ui/portraits/meiling/normal.webp")
		is_cutout = true
	elif ResourceLoader.exists(png_path):
		rect.texture = load(png_path)
		is_cutout = true
	elif ResourceLoader.exists(jpg_path):
		rect.texture = load(jpg_path)
	else:
		var fb_png := "res://ui/portraits/%s/normal.png" % char_id
		var fb_jpg := "res://ui/portraits/%s/normal.jpg" % char_id
		if ResourceLoader.exists(fb_png):
			rect.texture = load(fb_png)
			is_cutout = true
		elif ResourceLoader.exists(fb_jpg):
			rect.texture = load(fb_jpg)
	if is_cutout:
		card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	else:
		var st := StyleBoxFlat.new()
		st.bg_color = Color("#111726")
		st.border_color = Color("#f5d78c99")
		st.set_border_width_all(3)
		st.set_corner_radius_all(12)
		st.set_content_margin_all(4)
		card.add_theme_stylebox_override("panel", st)
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED

func _show_line(index: int) -> void:
	_idx = index
	var line: Dictionary = _lines[index]
	var side: String = str(line.get("side", "left"))
	var cid: String = str(line.get("char", "marisa"))
	var expr: String = str(line.get("expr", "normal"))
	var speaker: String = str(line.get("name", CHAR_NAMES.get(cid, cid)))
	_full_text = str(line.get("text", ""))
	_shown = 0.0
	_text_label.text = ""
	_name_label.text = speaker
	var accent: Color = CHAR_COLORS.get(cid, Color("#ffd86b"))
	_name_label.add_theme_color_override("font_color", accent)
	_expr_label.text = "· %s" % str(line.get("expr_label", EXPR_LABELS.get(expr, "平常")))
	_hint_label.text = "轻触开始 / 结束对话 ▶" if index == _lines.size() - 1 else "轻触继续 ▼"
	if not _choices.is_empty() and index == _lines.size()-1:
		_hint_label.text = "轻触选择回答 ▼"

	if side == "left":
		_load_portrait(_left_card, _left_img, cid, expr)
	else:
		_load_portrait(_right_card, _right_img, cid, expr)

	# Highlight active speaker, dim & gray out silent character
	var active_mod := Color(1.0, 1.0, 1.0, 1.0)
	var dim_mod := Color(0.38, 0.40, 0.46, 0.90)
	_left_img.material = _silent if _right_char=="meiling" and side=="right" else null
	_right_img.material = _silent if _right_char=="meiling" and side=="left" else null
	if _left_card.visible:
		_left_card.pivot_offset = _left_card.size * 0.5
		var tw_l := create_tween().set_parallel(true)
		tw_l.tween_property(_left_card, "modulate", active_mod if side == "left" else dim_mod, 0.20)
		tw_l.tween_property(_left_card, "scale", Vector2(1.04, 1.04) if side == "left" else Vector2(0.95, 0.95), 0.20)
	if _right_card.visible:
		_right_card.pivot_offset = _right_card.size * 0.5
		var tw_r := create_tween().set_parallel(true)
		tw_r.tween_property(_right_card, "modulate", active_mod if side == "right" else dim_mod, 0.20)
		tw_r.tween_property(_right_card, "scale", Vector2(1.04, 1.04) if side == "right" else Vector2(0.95, 0.95), 0.20)
	if str(line.get("fx", "")) == "shutter":
		_play_shutter_flash()

func _init_shutter_audio() -> void:
	_shutter_sfx = AudioStreamPlayer.new()
	var clip_path := "res://audio/sfx/shutter.ogg"
	if ResourceLoader.exists(clip_path):
		_shutter_sfx.stream = load(clip_path)
		_shutter_sfx.volume_linear = 0.58
		add_child(_shutter_sfx)
		return
	var rate := 22050
	var count := int(rate * 0.095)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 40709
	for i in count:
		var t := float(i) / float(rate)
		var env := 0.0
		if t < 0.018:
			env = sin(t / 0.018 * PI) * 0.85
		elif t >= 0.042 and t < 0.068:
			env = sin((t - 0.042) / 0.026 * PI) * 0.95
		var click := (sin(t * 2800.0 * TAU) * 0.35 + rng.randf_range(-0.65, 0.65)) * env
		var s := clampi(roundi(click * 24000.0), -32767, 32767)
		data[i * 2] = s & 0xff
		data[i * 2 + 1] = (s >> 8) & 0xff
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	_shutter_sfx.stream = wav
	add_child(_shutter_sfx)

func _play_shutter_flash() -> void:
	if is_instance_valid(_shutter_sfx):
		_shutter_sfx.play()
	if is_instance_valid(_shutter_flash):
		if _shutter_tween and _shutter_tween.is_valid():
			_shutter_tween.kill()
		_shutter_flash.color.a = 0.94
		_shutter_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_shutter_tween.tween_property(_shutter_flash, "color:a", 0.0, 0.38)

func _process(dt: float) -> void:
	if not _active: return
	if _shown < float(_full_text.length()):
		_shown = minf(float(_full_text.length()), _shown + dt * 44.0)
		_text_label.text = _full_text.substr(0, int(_shown))

func _advance() -> void:
	if not _active or _choice_menu.visible or _closing: return
	if int(_shown) < _full_text.length():
		_shown = float(_full_text.length())
		_text_label.text = _full_text
		return
	if _idx < _lines.size() - 1:
		_show_line(_idx + 1)
	else:
		_finish()

func _show_choices() -> void:
	# Skip jumps to the decision, never straight into a fight.
	if _idx != _lines.size()-1: _show_line(_lines.size()-1)
	_shown = float(_full_text.length())
	_text_label.text = _full_text
	_hint_label.text = "轻触选项或按数字键选择"
	_skip_btn.hide()
	for child in _choice_menu.get_children():
		_choice_menu.remove_child(child)
		child.queue_free()
	for i in _choices.size():
		var button := Button.new()
		button.text = "%d   %s" % [i+1, _choices[i].text]
		button.custom_minimum_size = Vector2(272,57)
		button.add_theme_font_override("font",GATE_FONT)
		button.add_theme_font_size_override("font_size",21)
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(8)
		style.set_border_width_all(2)
		style.border_color = Color("#f7d393")
		style.bg_color = Color("#642337f5") if i==0 else Color("#102536f5")
		button.add_theme_stylebox_override("normal",style)
		var lit := style.duplicate() as StyleBoxFlat
		lit.bg_color = style.bg_color.lightened(.18)
		lit.border_color = Color("#fff5d0")
		for state in ["hover","pressed","focus"]:
			button.add_theme_stylebox_override(state,lit)
		button.pressed.connect(_choose.bind(i))
		_choice_menu.add_child(button)
	_choice_menu.show()
	_choice_menu.reset_size()
	_choice_menu.position = _dlg_root.size * Vector2(.5,.36) - _choice_menu.size*.5
	(_choice_menu.get_child(0) as Button).grab_focus()

func _choice_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			for i in _choices.size():
				var button := _choice_menu.get_child(i) as Button
				if button.get_global_rect().has_point(event.position):
					_choose(i)
					break
	elif event is InputEventKey:
		if event.pressed and not event.echo:
			if event.keycode >= KEY_1 and event.keycode <= KEY_9:
				_choose(event.keycode-KEY_1)
			elif event.keycode == KEY_ESCAPE:
				_choose(_choices.size()-1)
			else:
				# Let the focused buttons handle arrows, Tab and Enter.
				return
		else:
			return
	elif not event is InputEventScreenDrag:
		return
	get_viewport().set_input_as_handled()

func _choose(index: int) -> void:
	if not _choice_menu.visible or index<0 or index>=_choices.size(): return
	_choice_menu.hide()
	_dlg_id = str(_choices[index].id)
	_choices.clear()
	_finish()

func _finish() -> void:
	if not _active or _closing: return
	if not _choices.is_empty():
		if not _choice_menu.visible: _show_choices()
		return
	if _dlg_id=="meiling_decline":
		_closing = true
		await create_tween().tween_property(_dlg_root,"modulate:a",0.,.17).finished
	_active = false
	var done_id := _dlg_id
	_dlg_root.hide()
	dialogue_finished.emit(done_id)

func show_cutin(char_id: String, spell_name: String) -> void:
	if is_instance_valid(_cutin_tween):
		_cutin_tween.kill()
		_cutin_tween = null
	var path := "res://ui/portraits/%s/serious_full.jpg" % char_id
	var gate := char_id=="meiling"
	if gate: path = "res://ui/portraits/meiling/serious_full.webp"
	_cutin_spell.add_theme_font_override("font",GATE_FONT if gate else BRUSH_FONT)
	_cutin_who.add_theme_font_override("font",GATE_FONT if gate else BODY_FONT)
	if ResourceLoader.exists(path):
		_cutin_img.texture = load(path)
	var is_full_action := char_id == "aya" or gate
	_cutin_band.set_anchor(SIDE_TOP, 0.22 if is_full_action else 0.29)
	_cutin_band.set_anchor(SIDE_BOTTOM, 0.52 if is_full_action else 0.48)
	_cutin_img.set_anchor(SIDE_LEFT, 0.55 if gate else (0.24 if is_full_action else 0.0))
	_cutin_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if is_full_action else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var cst := _cutin_band.get_theme_stylebox("panel") as StyleBoxFlat
	if cst:
		cst.bg_color = Color("#132533d8") if is_full_action else Color("#0c1124d4")
		if gate: cst.bg_color = Color("#102c36db")
		cst.border_color = Color(CHAR_COLORS.get(char_id, Color("#ffe082")), 0.93)
	var accent: Color = CHAR_COLORS.get(char_id, Color("#ffe082"))
	_cutin_who.text = "SPELL CARD // " + str(CHAR_NAMES.get(char_id, char_id))
	_cutin_who.add_theme_color_override("font_color", accent)
	_cutin_spell.text = spell_name
	_cutin_root.show()
	_cutin_band.modulate.a = 0.0
	_cutin_band.position.x = -120.0 if char_id == "marisa" else 120.0
	_cutin_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_cutin_tween.tween_property(_cutin_band, "modulate:a", 1.0, 0.12)
	_cutin_tween.tween_property(_cutin_band, "position:x", 0.0, 0.14)
	_cutin_timer.start(0.74)

func _hide_cutin() -> void:
	if is_instance_valid(_cutin_tween):
		_cutin_tween.kill()
	_cutin_tween = create_tween()
	_cutin_tween.tween_property(_cutin_band, "modulate:a", 0.0, 0.16)
	_cutin_tween.finished.connect(func(): if is_instance_valid(_cutin_root): _cutin_root.hide())
