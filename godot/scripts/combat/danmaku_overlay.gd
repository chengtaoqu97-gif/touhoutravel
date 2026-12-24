extends CanvasLayer
## Minimal Touhou screen-space sight-reading companion overlay.
## Completely hidden outside combat. During boss/wild battles draws:
##   1. Off-screen / blind-spot directional threat chevrons around center focus ring
##   2. Subtle crimson-gold edge pulse when a direct hit is < 0.42 s away
##   3. Sleek clickable/touchable Focus (低速读谱) pill button + focus frame glow
const FONT := preload("res://scripts/mobile/NativeHud.otf")

class DrawPane extends Control:
	var owner_layer: CanvasLayer
	var pulse_clock := 0.0

	func _draw() -> void:
		if owner_layer == null or not owner_layer.combat_active:
			return
		var sz := size
		var center := sz * 0.5
		var focus: float = owner_layer.focus_weight
		var nearest_ttc: float = owner_layer.nearest_direct_ttc

		# 1. Delicate starlight Focus Mode vignette frame (serene cyan-gold corners + 4-point Marisa stars)
		if focus > 0.02:
			var border_a := 0.28 * focus
			var edge_col := Color(0.55, 0.92, 1.0, border_a)
			var gold_col := Color(1.0, 0.90, 0.54, border_a * 0.95)
			var m := 10.0
			var arm := minf(sz.x, sz.y) * 0.058
			for corner in [
				[Vector2(m, m), Vector2(1, 0), Vector2(0, 1)],
				[Vector2(sz.x - m, m), Vector2(-1, 0), Vector2(0, 1)],
				[Vector2(m, sz.y - m), Vector2(1, 0), Vector2(0, -1)],
				[Vector2(sz.x - m, sz.y - m), Vector2(-1, 0), Vector2(0, -1)],
			]:
				var p: Vector2 = corner[0]
				var dx: Vector2 = corner[1]
				var dy: Vector2 = corner[2]
				draw_line(p, p + dx * arm, edge_col, 2.2, true)
				draw_line(p, p + dy * arm, edge_col, 2.2, true)
				var p_in := p + (dx + dy) * 5.0
				draw_line(p_in, p_in + dx * (arm * 0.52), gold_col, 1.2, true)
				draw_line(p_in, p_in + dy * (arm * 0.52), gold_col, 1.2, true)
				# Tiny 4-point star sparkle right at the inner corner
				var s_pos := p + (dx + dy) * 12.0
				var sr := 4.8 * (0.85 + 0.15 * sin(pulse_clock * 5.5))
				var star := PackedVector2Array([
					s_pos + Vector2(0, -sr), s_pos + Vector2(sr * 0.28, -sr * 0.28),
					s_pos + Vector2(sr, 0), s_pos + Vector2(sr * 0.28, sr * 0.28),
					s_pos + Vector2(0, sr), s_pos + Vector2(-sr * 0.28, sr * 0.28),
					s_pos + Vector2(-sr, 0), s_pos + Vector2(-sr * 0.28, -sr * 0.28),
				])
				draw_colored_polygon(star, Color(1.0, 0.94, 0.68, border_a * 1.45))

		# 2. Imminent direct-hit heartbeat edge warning (< 0.42 s)
		if nearest_ttc < 0.42:
			var urg := clampf(1.0 - nearest_ttc / 0.42, 0.0, 1.0)
			var beat := 0.65 + 0.35 * sin(pulse_clock * 24.0)
			var wa := urg * beat * 0.24
			draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.20, 0.30, wa), false, 14.0)
			draw_rect(Rect2(Vector2(6, 6), sz - Vector2(12, 12)), Color(1.0, 0.88, 0.44, wa * 0.55), false, 2.0)

		# 3. Blind-spot / off-screen directional threat chevrons (layered dark backing + luminous arrow)
		var threats: Array = owner_layer.blind_threats
		if not threats.is_empty():
			var ring_r := minf(sz.x, sz.y) * 0.20
			draw_arc(center, ring_r, 0.0, TAU, 48, Color(1.0, 0.90, 0.65, 0.16), 1.3, true)
			for item in threats:
				var d: Vector2 = item.dir
				var urg: float = float(item.urgency)
				var col: Color = item.color
				col.a = clampf(0.48 + urg * 0.52, 0.0, 0.96)
				var perp := Vector2(-d.y, d.x)
				var reach := ring_r + 15.0 + 4.0 * sin(pulse_clock * 16.0)
				var tip := center + d * reach
				var notch := center + d * (ring_r + 3.0)
				var base_l := center + d * (ring_r - 2.5) + perp * (8.5 + urg * 4.2)
				var base_r := center + d * (ring_r - 2.5) - perp * (8.5 + urg * 4.2)
				var shadow_tip := center + d * (reach + 2.2)
				var shadow_l := center + d * (ring_r - 4.2) + perp * (10.5 + urg * 4.5)
				var shadow_r := center + d * (ring_r - 4.2) - perp * (10.5 + urg * 4.5)
				draw_colored_polygon(PackedVector2Array([shadow_tip, shadow_l, notch - d * 2.0, shadow_r]), Color(0.03, 0.04, 0.10, col.a * 0.58))
				draw_colored_polygon(PackedVector2Array([tip, base_l, notch, base_r]), col)
				draw_polyline(PackedVector2Array([base_l, tip, base_r]), Color(1.0, 0.98, 0.90, col.a * 0.90), 1.6, true)

var pane := DrawPane.new()
var focus_btn := Button.new()
var toggle_callback := Callable()
var combat_active := false
var focus_on := false
var focus_weight := 0.0
var nearest_direct_ttc := INF
var blind_threats: Array = []
var _last_on := false
var _last_visible := false

func _ready() -> void:
	layer = 4
	pane.owner_layer = self
	pane.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pane)

	focus_btn.name = "FocusReadButton"
	focus_btn.focus_mode = Control.FOCUS_NONE
	focus_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	focus_btn.text = "✦ 低速读谱"
	focus_btn.tooltip_text = "切换东方低速读谱模式（按住 Alt/Ctrl 或按 O 切换）"
	focus_btn.add_theme_font_override("font", FONT)
	focus_btn.add_theme_font_size_override("font_size", 14)
	focus_btn.custom_minimum_size = Vector2(114, 38)
	focus_btn.pressed.connect(func():
		if toggle_callback.is_valid():
			toggle_callback.call())
	add_child(focus_btn)
	_apply_button_style(false)
	focus_btn.hide()
	get_viewport().size_changed.connect(_layout_button)
	_layout_button.call_deferred()

func _layout_button() -> void:
	if not is_inside_tree(): return
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0: return
	# Sit cleanly above the bottom-left movement stick (clear of minimap, quest card, vitals & skill cluster).
	var x := 20.0
	var y := clampf(vp.y - 234.0, 148.0, vp.y - 54.0)
	focus_btn.position = Vector2(x, y)
	focus_btn.size = Vector2(116.0, 38.0)

func _apply_button_style(on: bool) -> void:
	var box := StyleBoxFlat.new()
	box.corner_radius_top_left = 19
	box.corner_radius_top_right = 19
	box.corner_radius_bottom_left = 19
	box.corner_radius_bottom_right = 19
	box.border_width_left = 2
	box.border_width_right = 2
	box.border_width_top = 2
	box.border_width_bottom = 2
	box.content_margin_left = 10
	box.content_margin_right = 10
	if on:
		box.bg_color = Color(0.10, 0.28, 0.44, 0.88)
		box.border_color = Color(0.62, 0.94, 1.0, 0.96)
		focus_btn.add_theme_color_override("font_color", Color("#fff6d4"))
		focus_btn.text = "✦ 读谱中"
	else:
		box.bg_color = Color(0.08, 0.13, 0.24, 0.68)
		box.border_color = Color(0.84, 0.76, 0.56, 0.72)
		focus_btn.add_theme_color_override("font_color", Color("#e8f2ff"))
		focus_btn.text = "◇ 低速读谱"
	for st in ["normal", "hover", "pressed", "focus"]:
		focus_btn.add_theme_stylebox_override(st, box)

func sync(active: bool, show_button: bool, is_focus: bool, f_weight: float, guide: Node, dt: float) -> void:
	combat_active = active
	focus_on = is_focus
	focus_weight = f_weight
	if guide != null and is_instance_valid(guide):
		nearest_direct_ttc = guide.nearest_direct_ttc
		blind_threats = guide.blind_threats
	else:
		nearest_direct_ttc = INF
		blind_threats = []
	var btn_vis := active and show_button
	if btn_vis != _last_visible:
		_last_visible = btn_vis
		focus_btn.visible = btn_vis
		if btn_vis:
			_layout_button()
	if is_focus != _last_on:
		_last_on = is_focus
		_apply_button_style(is_focus)
	pane.visible = active
	if active:
		pane.pulse_clock += dt
		pane.queue_redraw()
