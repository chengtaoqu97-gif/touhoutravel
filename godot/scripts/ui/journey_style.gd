extends RefCounted
const FONT := preload("res://scripts/ui/JourneyUI.otf")
const BRUSH := preload("res://ui/themes/fonts/ui-Brush.ttf")
const CREAM := Color("#fff6dd")
const GOLD := Color("#ffda87")
const INK := Color("#113535")
const NIGHT := Color("#0b282de0")

static func fit(canvas: Control, viewport: Vector2) -> void:
	var k := minf(viewport.x/900.,viewport.y/540.)
	if k <= 0: return
	canvas.size = viewport/k
	canvas.scale = Vector2.ONE*k

static func panel(color: Color, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(7)
	box.set_border_width_all(1)
	box.border_color = border
	box.content_margin_left = 12.
	box.content_margin_right = 12.
	box.content_margin_top = 4.
	box.content_margin_bottom = 4.
	return box

static func label(parent: Control, content: String, fs: int, color := CREAM, brush := false) -> Label:
	var node := Label.new()
	node.text = content
	node.add_theme_font_override("font",BRUSH if brush else FONT)
	node.add_theme_font_size_override("font_size",fs)
	node.add_theme_color_override("font_color",color)
	node.add_theme_color_override("font_shadow_color",Color("#081c26b2"))
	node.add_theme_constant_override("shadow_offset_y",2)
	parent.add_child(node)
	return node

static func button(parent: Control, content: String, cb: Callable, lit := false, h := 48., fs := 19) -> Button:
	var b := Button.new()
	b.text = content
	b.custom_minimum_size.y = h
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",FONT)
	b.add_theme_font_size_override("font_size",fs)
	b.add_theme_stylebox_override("normal",panel(GOLD if lit else NIGHT,Color("#fee8ad78")))
	b.add_theme_stylebox_override("pressed",panel(Color("#d7a357"),GOLD))
	b.add_theme_stylebox_override("hover",panel(CREAM,GOLD))
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	b.add_theme_color_override("font_color",INK if lit else CREAM)
	b.add_theme_color_override("font_focus_color",INK if lit else CREAM)
	b.add_theme_color_override("font_hover_color",INK)
	b.add_theme_color_override("font_pressed_color",INK)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

static func column(parent: Control, separation := 10) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",separation)
	parent.add_child(col)
	return col
