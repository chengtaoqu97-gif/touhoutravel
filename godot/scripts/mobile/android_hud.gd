extends CanvasLayer
## Native touch controls use the same world commands as the browser HUD.
## v0.16: three switchable skins (原作 / 手账 / 和风) plus the v0.15 look ("经典").

const Inventory = preload("res://scripts/player/flight_inventory.gd")
const SkillPower = preload("res://scripts/combat/skill_power.gd")
const Meter = preload("res://scripts/boss/health_meter.gd")
const PrologueManga = preload("res://scripts/mobile/prologue_manga.gd")
const GalgameDialogue = preload("res://scripts/mobile/galgame_dialogue.gd")
@onready var voyage: Node = get_node("/root/Voyage")
const UI_PATH := "user://ui.cfg"
const REGIONS := {"forest":"魔法森林","lake":"雾之湖","shrine":"博丽神社","ridge":"妖怪之山"}
const THEMES := ["stg","note","wa","classic"]
const THEME_NAMES := {"stg":"原作","note":"手账","wa":"和风","classic":"经典"}
const ROUTE_FONT := preload("res://scripts/mobile/Routes.otf")
const BODY_FONT := preload("res://scripts/mobile/NativeHud.otf")
const MANOR_FONT := preload("res://scripts/interior/scarlet_ui.otf")
const LIBRARY_FONT := preload("res://scripts/patchouli/Voile.otf")
const PHASES := ["凌晨","白昼","黄昏","午夜"]
const ROOMS := {"mansion":"红魔馆","library":"大图书馆","feast":"宴会礼厅"}
const GATE_FONT := preload("res://scripts/mobile/GateUI.otf")
const BRUSH_FONT := preload("res://ui/themes/fonts/ui-Brush.ttf")
const HAND_FONT := preload("res://ui/themes/fonts/ui-Hand.ttf")
const SEAL := preload("res://ui/grimoire/seal.gdshader")
# Classic theme reuses the v0.15 grimoire set.
const CLASSIC := {"shot":"shot","laser":"laser","spark":"spark","ice":"ice","moon":"moon","broom":"broom","run":"run","boost":"run",
	"jump":"jump","up":"jump","down":"jump","map":"map","bag":"bag","journal":"journal","settings":"settings","photo":"photo",
	"clock":"clock","menu":"settings","camera":"photo","help":"settings","back":"map","expand":"map","stick":"stick","knob":"knob"}

## Two 100-P spell gauge segments (0..200 P total).
class PMeter extends Control:
	var power := 200.0
	var look := "stg"
	func _draw() -> void:
		var w := size.x / 2.0
		for i in 2:
			var f := clampf((power - i * 100.0) / 100.0, 0.0, 1.0)
			var r := Rect2(i * w + 2.0, 0.0, w - 4.0, size.y)
			match look:
				"note":
					var bar := Rect2(r.position.x, size.y * 0.5 - 3.5, r.size.x, 7.0)
					draw_rect(bar, Color("#2f26202e"))
					draw_rect(Rect2(bar.position, Vector2(bar.size.x * f, bar.size.y)), Color("#d98b29") if f >= 0.999 else Color("#c9653f"))
					draw_rect(bar, Color("#2f2620aa"), false, 1.0)
				"wa":
					var bar := Rect2(r.position.x, size.y * 0.5 - 3.5, r.size.x, 7.0)
					draw_rect(bar, Color("#f4ecd92e"))
					draw_rect(Rect2(bar.position, Vector2(bar.size.x * f, bar.size.y)), Color("#e9c97f") if f >= 0.999 else Color("#B8372B"))
				_:
					var bar := Rect2(r.position.x, size.y * 0.5 - 3.0, r.size.x, 6.0)
					draw_rect(bar, Color("#ffffff2e"))
					var col := Color("#ffe082") if f >= 0.999 else Color("#f4a7c0")
					draw_rect(Rect2(bar.position, Vector2(bar.size.x * f, bar.size.y)), col)

## Persistent 3-point Marisa HP display (star-hearts).
class HpMeter extends Control:
	var hp := 3
	var max_hp := 3
	var look := "stg"
	func _draw() -> void:
		var step := size.x / maxf(1.0, float(max_hp))
		for i in max_hp:
			var c := Vector2(step * (i + 0.5), size.y * 0.5)
			var rad := minf(step * 0.38, size.y * 0.44)
			var pts := PackedVector2Array()
			for k in 10:
				var a := -PI * 0.5 + k * PI / 5.0
				var rr := rad if k % 2 == 0 else rad * 0.45
				pts.append(c + Vector2(cos(a), sin(a)) * rr)
			var filled := i < hp
			var fill_col := Color("#ff6b7a") if filled else Color("#ffffff26")
			var rim_col := Color("#fff0c4") if filled else Color("#ffffff55")
			if look == "note":
				fill_col = Color("#c83d32") if filled else Color("#2f262028")
				rim_col = Color("#2f2620")
			if filled:
				draw_circle(c, rad * 1.15, Color(1.0, 0.38, 0.48, 0.25))
			draw_colored_polygon(pts, fill_col)
			draw_polyline(pts + PackedVector2Array([pts[0]]), rim_col, 1.4, true)

## Collapsible top-left live radar minimap with terrain, player heading, and red enemy blips.
class MiniMap extends Control:
	var atlas: Texture2D
	var bounds := Rect2(-6000.0, -5000.0, 12000.0, 10000.0)
	var trail := PackedVector2Array()
	var player_pos := Vector2.ZERO
	var player_yaw := 0.0
	var enemies: Array = []
	var room := ""
	var view_radius := 240.0
	# Projection of the walkable floors in scarlet_interior.tscn (X, Z, W, D).
	const FOYER := [
		Rect2(-7.5,-15,15,20), Rect2(-15.5,-13,8,8), Rect2(7.5,-13,8,8),
		Rect2(-14.6,-25,3.6,12), Rect2(11,-25,3.6,12), Rect2(-16,-34,6,9),
		Rect2(9,-28,7,3), Rect2(-2.2,-25,4.4,10), Rect2(-10,-25,7.8,7.7),
		Rect2(2.2,-35,7.6,16.2), Rect2(7.8,-39,10,11), Rect2(-25.38,-32.81,9.34,8.16)
	]
	func _floor_plan(origin: Vector2, unit: float) -> void:
		var floor_ink := Color("#604747")
		var trim := Color("#e2bd8db0")
		if room == "library":
			draw_circle(origin,34.7*unit,floor_ink)
			for radius: float in [14.,26.,34.7]:
				draw_arc(origin,radius*unit,0,TAU,48,trim,1.,true)
		elif room == "feast":
			var hall := Rect2(origin-Vector2(23,47)*unit,Vector2(46,94)*unit)
			draw_rect(hall,floor_ink)
			draw_rect(hall,trim,false)
			for side: int in [-1,1]:
				draw_line(origin+Vector2(side*15,-42)*unit,origin+Vector2(side*15,42)*unit,trim)
		else:
			for piece: Rect2 in FOYER:
				var area := Rect2(origin+piece.position*unit,piece.size*unit)
				draw_rect(area,floor_ink)
				draw_rect(area,trim,false)

	var pulse_t := 0.0
	func _ready() -> void:
		clip_contents = true
		if ResourceLoader.exists("res://ui/atlas_minimap.webp"):
			atlas = load("res://ui/atlas_minimap.webp")
		var geo_file := FileAccess.open("res://geography-v3.json", FileAccess.READ)
		if geo_file:
			var parsed: Variant = JSON.parse_string(geo_file.get_as_text())
			if parsed is Dictionary:
				var b: Variant = parsed.get("bounds", [])
				if b is Array and b.size() == 4:
					bounds = Rect2(float(b[0]), float(b[1]), float(b[2]) - float(b[0]), float(b[3]) - float(b[1]))
				var line: Variant = parsed.get("line", [])
				if line is Array:
					trail.clear()
					for p in line:
						if p is Array and p.size() >= 2:
							trail.append(Vector2(float(p[0]), float(p[1])))
	func _process(dt: float) -> void:
		if not visible: return
		pulse_t += dt * 4.5
		if not enemies.is_empty():
			queue_redraw()
	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w <= 4.0 or h <= 4.0: return
		var c := Vector2(w * 0.5, h * 0.5)
		var r := minf(w, h) * 0.5
		draw_rect(Rect2(Vector2.ZERO, size), Color("#0d1d1a"))
		var px_per_m := r / view_radius
		var player_center := c
		if not room.is_empty():
			# Fit the entire indoor level, not a 480-metre crop of the outdoor atlas.
			var center := Vector2(-3.8,-17) if room == "mansion" else Vector2.ZERO
			var radius := 47.0 if room == "feast" else (34.7 if room == "library" else 24.0)
			px_per_m = (r-8.0) / radius
			_floor_plan(c-center*px_per_m,px_per_m)
			player_center = c+(player_pos-center)*px_per_m
		elif atlas:
			var tex_sz := atlas.get_size()
			var half_w_m := (w * 0.5) / px_per_m
			var half_h_m := (h * 0.5) / px_per_m
			var src_min := Vector2(
				(player_pos.x - half_w_m - bounds.position.x) / bounds.size.x * tex_sz.x,
				(player_pos.y - half_h_m - bounds.position.y) / bounds.size.y * tex_sz.y
			)
			var src_span := Vector2(
				(half_w_m * 2.0) / bounds.size.x * tex_sz.x,
				(half_h_m * 2.0) / bounds.size.y * tex_sz.y
			)
			draw_texture_rect_region(atlas, Rect2(Vector2.ZERO, size), Rect2(src_min, src_span), Color(0.90, 0.96, 0.92, 0.92))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.11, 0.10, 0.28))
		# Draw trail polyline
		if room.is_empty() and trail.size() >= 2:
			var pts := PackedVector2Array()
			for pt in trail:
				pts.append(c + (pt - player_pos) * px_per_m)
			draw_polyline(pts, Color("#f2d59a88"), 1.6, true)
		# Concentric range rings & crosshairs
		draw_arc(c, r * 0.45, 0.0, TAU, 36, Color("#e8d39a38"), 1.0, true)
		draw_arc(c, r * 0.88, 0.0, TAU, 48, Color("#e8d39a55"), 1.2, true)
		draw_line(Vector2(c.x, 4.0), Vector2(c.x, h - 4.0), Color("#ffffff1a"), 1.0)
		draw_line(Vector2(4.0, c.y), Vector2(w - 4.0, c.y), Color("#ffffff1a"), 1.0)
		# Enemy red dots and teleport magic circles (kind 3=unactivated cyan, 4=activated gold)
		var pulse := 0.5 + 0.5 * sin(pulse_t)
		for e in enemies:
			if not (e is Array) or e.size() < 3: continue
			var rel := (Vector2(float(e[0]), float(e[1])) - player_pos) * px_per_m
			var max_d := r - 7.0
			var clamped := room.is_empty() and rel.length() > max_d
			if clamped:
				rel = rel.normalized() * max_d
			var pos := player_center + rel
			var kind := int(e[2])
			if kind == 5:
				# Tracked quest golden star beacon
				var qr := 6.8 + pulse * 1.6
				draw_circle(pos, qr + 3.0, Color(1.0, 0.85, 0.25, 0.34 + 0.24 * pulse))
				var star := PackedVector2Array([
					pos + Vector2(0, -qr), pos + Vector2(qr * 0.42, -qr * 0.42),
					pos + Vector2(qr, 0), pos + Vector2(qr * 0.42, qr * 0.42),
					pos + Vector2(0, qr), pos + Vector2(-qr * 0.42, qr * 0.42),
					pos + Vector2(-qr, 0), pos + Vector2(-qr * 0.42, -qr * 0.42),
				])
				draw_colored_polygon(star, Color("#ffdf59"))
				draw_polyline(star + PackedVector2Array([star[0]]), Color("#3a2204"), 1.3, true)
			elif kind == 7:
				var chat := Color("#98efc6")
				var bubble := Rect2(pos-Vector2(7.,5.),Vector2(14.,10.))
				draw_rect(bubble.grow(1.2),Color("#15392f"))
				draw_rect(bubble,chat)
				draw_colored_polygon(PackedVector2Array([pos+Vector2(-4.,4.),pos+Vector2(-4.,8.),pos+Vector2(.0,4.)]),chat)
				for x in [-4.,0.,4.]:
					draw_circle(pos+Vector2(x,0.),1.1,Color("#15392f"))
			elif kind == 6:
				var dr := 4.4
				draw_circle(pos, dr + 2.0, Color(1.0, 0.85, 0.30, 0.28))
				var ch := PackedVector2Array([pos + Vector2(0, -dr), pos + Vector2(dr, 0), pos + Vector2(0, dr), pos + Vector2(-dr, 0)])
				draw_colored_polygon(ch, Color("#ffd54a"))
				draw_polyline(ch + PackedVector2Array([ch[0]]), Color("#3a2204"), 1.2, true)
			elif kind == 3 or kind == 4:
				var cr := 6.0 if kind == 4 else 4.8
				var col := Color("#ffd966") if kind == 4 else Color("#5ad6ff")
				draw_circle(pos, cr + 2.2, Color(col.r, col.g, col.b, 0.25 + 0.18 * pulse))
				draw_arc(pos, cr, 0.0, TAU, 16, col, 1.5, true)
				draw_circle(pos, 2.2, Color.WHITE)
			elif kind == 2:
				var br := 5.5 + pulse * 1.8
				draw_circle(pos, br + 2.5, Color(1.0, 0.2, 0.28, 0.32 + 0.25 * pulse))
				var diamond := PackedVector2Array([pos + Vector2(0, -br), pos + Vector2(br, 0), pos + Vector2(0, br), pos + Vector2(-br, 0)])
				draw_colored_polygon(diamond, Color("#ff2442"))
				draw_polyline(diamond + PackedVector2Array([diamond[0]]), Color("#fff3c4"), 1.3, true)
			else:
				var er := (4.2 if kind == 1 else 3.3) * (0.85 if clamped else 1.0)
				if kind == 1:
					draw_circle(pos, er + 2.4 + pulse * 1.4, Color(1.0, 0.24, 0.30, 0.38))
				draw_circle(pos, er + 0.9, Color("#24090d"))
				draw_circle(pos, er, Color("#ff3b4e") if kind == 1 else Color("#ff5964"))
		# Player view cone & golden directional arrow
		c = player_center
		var fwd := Vector2(-sin(player_yaw), -cos(player_yaw))
		var left := fwd.rotated(-0.48)
		var right := fwd.rotated(0.48)
		draw_colored_polygon(PackedVector2Array([c, c + left * 24.0, c + right * 24.0]), Color(1.0, 0.88, 0.52, 0.22))
		var side := Vector2(-fwd.y, fwd.x)
		var arrow := PackedVector2Array([c + fwd * 8.5, c - fwd * 5.0 + side * 5.2, c - fwd * 2.2, c - fwd * 5.0 - side * 5.2])
		draw_colored_polygon(arrow, Color("#ffe38c"))
		draw_polyline(arrow + PackedVector2Array([arrow[0]]), Color("#2e1c0a"), 1.3, true)
		draw_rect(Rect2(Vector2(1.0, 1.0), size - Vector2(2.0, 2.0)), Color("#e3c173aa"), false, 1.6)

var world: Node
var root: Control
var ui_theme := "stg"
var status_column: VBoxContainer
var place_label: Label
var stats: Label
var hp_label: Label
var hp_meter: HpMeter
var heal_button: Button
var autofire_button: Button
var lock_label: Label
var freeze_overlay: ColorRect
var freeze_button: Button
var power_label: Label
var pmeter: PMeter
var minimap_box: PanelContainer
var minimap: MiniMap
var minimap_toggle: Button
var minimap_coord: Label
var minimap_collapsed := false
var quest_box: PanelContainer
var quest_title_label: Label
var quest_guide_label: Label
var quest_filter := "all"
var quest_selected := ""
var player_yaw_now := 0.0
var current_hp := 3
var current_max_hp := 3
var player_xz := Vector2.ZERO
var enemy_count := 0
var toast_box: PanelContainer
var toast: Label
var spell: Label
var flash: ColorRect
var revivals: Dictionary = {}
var quality_label: Label
const VisualBudget := preload("res://scripts/env/visual_budget.gd")
var moon_button: Button
var wind_button: Button
var rainbow_button: Button
var stick: TextureRect
var knob: TextureRect
var last_photo := ""
var last_save_ok := true
var clock_preview := -1
var last_caption := ""
var interact_button: Button
var mount_button: Button
var seat_button: Button
var camera_button: Button
var shoot_button: Button
var book_button: Button
var cycle_button: Button
var potion_button: Button
var outdoor_menu: Array[Button] = []
var indoor_mode := "outside"
var indoor_data := {}
var indoor_title: FontVariation
var last_combat: Array = []
var outside_radar: Array = []
var laser_button: Button
var spark_button: Button
var up_button: Button
var run_button: Button
var bag_count: Label
var ice_voice := AudioStreamPlayer.new()
var ice_tones: Dictionary = {}
var last_chime := -200
var retreat_voice := AudioStreamPlayer.new()
var last_retreat := -200
var ice_button: Button
var boss_strip: PanelContainer
var boss_line: Label
var boss_status: Label
var health_meter: ProgressBar
var battle_music_credit: Label
var battle_music_timer: Timer
var shown_track := ""
const BATTLE_TRACKS := {"琪露诺": "冰湖追逐", "露米娅": "宵暗回旋"}
var boss_caption: Label
var boss_meter: Meter
var down_button: Button
var jump_button: Button
var bag: PanelContainer
var bag_scroll: ScrollContainer
var bag_rows: VBoxContainer
var bag_drag_finger := -1
var bag_drag_start := Vector2.ZERO
var bag_drag_last_y := 0.0
var bag_dragging := false
var menu_panel: PanelContainer
var prologue: PrologueManga
var toast_timer: Timer
var spell_timer: Timer
var move_finger := -1
var look_finger := -1
var pinch_finger := -1
var look_pos := Vector2.ZERO
var pinch_pos := Vector2.ZERO
var pinch_span := 0.0
var move_origin := Vector2.ZERO
var move_axis := Vector2.ZERO
var rise := 0.0
var buttons: Array[Button] = []
var touch_buttons: Dictionary = {}
var save_data: Dictionary = {}
var place := "forest"
var height_m := 0
var phase := "白昼"
var current_speed := 0
var wild_status := ""
var mounted_now := false
var first_person := false
var last_boss: Array = []
var stick_home := Vector2.ZERO
var galgame: CanvasLayer

func _ready() -> void:
	layer = 10
	add_child(ice_voice)
	add_child(retreat_voice)
	retreat_voice.stream = _retreat_chime()
	for sound in ["ice","shatter","graze","pichuun","break"]:
		ice_tones[sound] = ice_chime(sound)
	Input.emulate_mouse_from_touch = false
	var config := ConfigFile.new()
	if config.load(UI_PATH) == OK:
		var saved: String = config.get_value("ui","theme","stg")
		if saved in THEMES: ui_theme = saved
	toast_timer = Timer.new()
	toast_timer.one_shot = true
	toast_timer.timeout.connect(func(): if is_instance_valid(toast_box): toast_box.hide())
	add_child(toast_timer)
	spell_timer = Timer.new()
	spell_timer.one_shot = true
	spell_timer.timeout.connect(func(): if is_instance_valid(spell): spell.text = "")
	add_child(spell_timer)
	get_viewport().size_changed.connect(_safe_area,CONNECT_DEFERRED)
	_build()
	prologue = PrologueManga.new()
	prologue.finished.connect(func(): if world: world._command(["pause", false]))
	add_child(prologue)
	galgame = GalgameDialogue.new()
	galgame.dialogue_finished.connect(func(id: String): if world: world._command(["dialogue_done", id]))
	add_child(galgame)
	root.hide()

# ------------------------------------------------------------------ theme helpers
func _tex(name: String) -> Texture2D:
	if ui_theme == "classic":
		return load("res://ui/grimoire/%s.png" % CLASSIC.get(name,"map"))
	return load("res://ui/themes/%s/%s.png" % [ui_theme, name])

func _title_font() -> Font:
	return HAND_FONT if ui_theme == "note" else (BRUSH_FONT if ui_theme in ["wa","stg"] else BODY_FONT)

func _route_font(base: Font) -> Font:
	var result := FontVariation.new()
	result.base_font = base
	result.fallbacks = [ROUTE_FONT]
	return result

func _text_font() -> Font:
	return HAND_FONT if ui_theme == "note" else BODY_FONT

func _ink() -> Color:
	match ui_theme:
		"note": return Color("#2f2620")
		"wa": return Color("#F4ECD9")
		_: return Color("#fff8ec")

func _style_label(label: Label, size: int, title := false, color := Color(0,0,0,0)) -> void:
	label.add_theme_font_override("font", _title_font() if title else _text_font())
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", _ink() if color.a == 0 else color)
	if ui_theme == "stg" or ui_theme == "classic":
		label.add_theme_color_override("font_outline_color", Color("#081228"))
		label.add_theme_constant_override("outline_size", 6 if ui_theme == "stg" else 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _panel_style(kind := "hud") -> StyleBox:
	match ui_theme:
		"note":
			var s := StyleBoxTexture.new()
			s.texture = load("res://ui/themes/note/texture.png")
			s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
			s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
			s.set_content_margin_all(12 if kind == "hud" else 22)
			return s
		"wa":
			var s := StyleBoxTexture.new()
			s.texture = load("res://ui/themes/wa/%s.png" % ("texture" if kind == "hud" else "washi"))
			s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
			s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
			s.set_content_margin_all(12 if kind == "hud" else 22)
			return s
		"stg":
			var s := StyleBoxFlat.new()
			if kind == "hud":
				s.bg_color = Color(0,0,0,0)
				s.set_content_margin_all(4)
			else:
				s.bg_color = Color("#0d1838f2")
				s.border_color = Color("#ffffff66")
				s.set_border_width_all(1)
				s.set_content_margin_all(22)
			return s
		_:
			var s := StyleBoxFlat.new()
			s.bg_color = Color("#152e27f2") if kind != "hud" else Color("#122721cb")
			s.border_color = Color("#ccad6a")
			s.set_border_width_all(1)
			s.set_corner_radius_all(9)
			s.set_content_margin_all(12 if kind == "hud" else 18)
			return s

func _panel_ink() -> Color:
	# Text colour inside opened panels (bag, settings, menu).
	match ui_theme:
		"note": return Color("#2f2620")
		"wa": return Color("#2a1a0f")
		_: return Color("#fff8ec")

func save_theme(next: String) -> void:
	if not next in THEMES: return
	ui_theme = next
	var config := ConfigFile.new()
	config.set_value("ui","theme",next)
	config.save(UI_PATH)
	_rebuild()
	message("界面风格 · " + THEME_NAMES[next])

# ------------------------------------------------------------------ layout
func _build() -> void:
	root = Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Theme.new()
	root.theme.default_font = BODY_FONT
	# The native theme fonts are subsets. Resolve room names and spell titles
	# from the in-game story fonts without mutating the active skin resource.
	indoor_title = FontVariation.new()
	indoor_title.base_font = _title_font()
	indoor_title.fallbacks = [LIBRARY_FONT, MANOR_FONT, ROUTE_FONT, preload("res://scripts/ui/JourneyUI.otf")]
	_safe_area.call_deferred()

	# Top-left: collapsible minimap + persistent Marisa HP (3) & P (200) card.
	var tl_stack := VBoxContainer.new()
	status_column = tl_stack
	tl_stack.add_theme_constant_override("separation", 6)
	tl_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pin(tl_stack, Vector2.ZERO, Vector2(14,10))

	minimap_box = PanelContainer.new()
	minimap_box.add_theme_stylebox_override("panel", _panel_style("panel" if ui_theme == "note" else "hud"))
	tl_stack.add_child(minimap_box)
	var map_col := VBoxContainer.new()
	map_col.add_theme_constant_override("separation", 4)
	minimap_box.add_child(map_col)
	var map_head := HBoxContainer.new()
	map_head.add_theme_constant_override("separation", 6)
	map_col.add_child(map_head)
	place_label = Label.new()
	_style_label(place_label, 22 if ui_theme in ["note","wa"] else 19, true)
	place_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_head.add_child(place_label)
	minimap_toggle = _button(map_head, "展开" if minimap_collapsed else "收起", _toggle_minimap, false)
	minimap_toggle.custom_minimum_size = Vector2(54, 28)
	minimap = MiniMap.new()
	minimap.custom_minimum_size = Vector2(168, 122)
	minimap.visible = not minimap_collapsed
	map_col.add_child(minimap)
	minimap_coord = Label.new()
	_style_label(minimap_coord, 13)
	minimap_coord.visible = not minimap_collapsed
	map_col.add_child(minimap_coord)

	# Below minimap: live Quest Tracker Card (tappable to open full quest details)
	quest_box = PanelContainer.new()
	quest_box.add_theme_stylebox_override("panel", _panel_style("panel" if ui_theme == "note" else "hud"))
	tl_stack.add_child(quest_box)
	var qcol := VBoxContainer.new()
	qcol.add_theme_constant_override("separation", 2)
	quest_box.add_child(qcol)
	var qhead := HBoxContainer.new()
	qhead.add_theme_constant_override("separation", 6)
	qcol.add_child(qhead)
	quest_title_label = Label.new()
	_style_label(quest_title_label, 15, true, Color("#ffe082") if ui_theme != "note" else Color("#7a3e12"))
	quest_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qhead.add_child(quest_title_label)
	var qbtn := _button(qhead, "任务", func(): _show_quests("all", ""), false)
	qbtn.custom_minimum_size = Vector2(52, 24)
	quest_guide_label = Label.new()
	_style_label(quest_guide_label, 13)
	quest_guide_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_guide_label.custom_minimum_size = Vector2(215, 0)
	qcol.add_child(quest_guide_label)

	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", _panel_style())
	tl_stack.add_child(info)
	var info_rows := VBoxContainer.new()
	info_rows.add_theme_constant_override("separation", 3)
	info.add_child(info_rows)
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 6)
	info_rows.add_child(hp_row)
	hp_label = Label.new()
	_style_label(hp_label, 16, false, Color("#ff8f9c") if ui_theme != "note" else Color("#b33b2e"))
	hp_row.add_child(hp_label)
	hp_meter = HpMeter.new()
	hp_meter.look = ui_theme
	hp_meter.hp = current_hp
	hp_meter.max_hp = current_max_hp
	hp_meter.custom_minimum_size = Vector2(74, 20)
	hp_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.add_child(hp_meter)
	heal_button = _button(hp_row, "治愈-%dP" % SkillPower.HEAL_COST, func(): world._command(["combat","heal"]), false)
	heal_button.custom_minimum_size = Vector2(76, 24)
	heal_button.add_theme_font_override("font",LIBRARY_FONT)
	heal_button.visible = current_hp < current_max_hp
	autofire_button = _button(hp_row, "自射:开", func(): world._command(["combat","autofire"]), false)
	autofire_button.custom_minimum_size = Vector2(66, 24)
	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 6)
	prow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_rows.add_child(prow)
	power_label = Label.new()
	_style_label(power_label, 16, false, Color("#ffe082") if ui_theme == "stg" else (Color("#b33b2e") if ui_theme == "note" else (Color("#e9c97f") if ui_theme == "wa" else Color(0,0,0,0))))
	prow.add_child(power_label)
	pmeter = PMeter.new()
	pmeter.look = ui_theme
	pmeter.custom_minimum_size = Vector2(116, 18)
	pmeter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prow.add_child(pmeter)
	stats = Label.new()
	_style_label(stats, 14 if ui_theme == "note" else 13)
	info_rows.add_child(stats)

	# Top centre: boss strip.
	boss_strip = PanelContainer.new()
	boss_strip.add_theme_stylebox_override("panel", _panel_style())
	boss_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pin(boss_strip, Vector2(0.5,0), Vector2(-230,10))
	boss_strip.custom_minimum_size.x = 460
	var boss_rows := VBoxContainer.new()
	boss_strip.add_child(boss_rows)
	var head := HBoxContainer.new()
	boss_rows.add_child(head)
	boss_line = Label.new()
	_style_label(boss_line, 22, true)
	head.add_child(boss_line)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	boss_status = Label.new()
	_style_label(boss_status, 15)
	head.add_child(boss_status)
	boss_meter = Meter.new()
	boss_meter.custom_minimum_size = Vector2(440, 4 if ui_theme == "stg" else 9)
	match ui_theme:
		"stg": boss_meter.back = Color("#ffffff30"); boss_meter.fill = Color.WHITE; boss_meter.tick = Color("#0d1838"); boss_meter.glow = Color("#82d2ff66")
		"note": boss_meter.back = Color("#2f262022"); boss_meter.fill = Color("#6f9fd8"); boss_meter.tick = Color("#2f2620")
		"wa": boss_meter.back = Color("#00000055"); boss_meter.fill = Color("#B8372B"); boss_meter.tick = Color("#3f2716")
	boss_rows.add_child(boss_meter)
	var health_row := HBoxContainer.new()
	boss_rows.add_child(health_row)
	var health_name := Label.new()
	health_name.text = "魔理莎"
	_style_label(health_name, 14)
	health_name.add_theme_font_override("font",LIBRARY_FONT)
	health_row.add_child(health_name)
	health_meter = ProgressBar.new()
	health_meter.max_value = 3.0
	health_meter.show_percentage = false
	health_meter.custom_minimum_size = Vector2(84, 6)
	health_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var health_fill := StyleBoxFlat.new()
	health_fill.bg_color = Color("#f1a892")
	health_meter.add_theme_stylebox_override("fill", health_fill)
	health_row.add_child(health_meter)
	battle_music_credit = Label.new()
	_style_label(battle_music_credit, 16)
	battle_music_credit.hide()
	boss_rows.add_child(battle_music_credit)
	battle_music_timer = Timer.new()
	battle_music_timer.one_shot = true
	battle_music_timer.timeout.connect(battle_music_credit.hide)
	boss_rows.add_child(battle_music_timer)
	boss_caption = Label.new()
	_style_label(boss_caption, 30 if ui_theme != "classic" else 22, true, Color("#b33b2e") if ui_theme == "note" else (Color("#e9c97f") if ui_theme == "wa" else Color(0,0,0,0)))
	boss_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if ui_theme == "stg" else HORIZONTAL_ALIGNMENT_LEFT
	boss_rows.add_child(boss_caption)
	boss_strip.hide()

	# Top-right: journal, bag, menu.
	var corner := HBoxContainer.new()
	corner.add_theme_constant_override("separation", 6)
	_pin(corner, Vector2(1,0), Vector2(-14-3*64-12,8))
	_icon_button(corner,"任务","journal",func(): _show_quests("all", ""),Vector2(64,64))
	var bag_button := _icon_button(corner,"背包","bag",_toggle_bag,Vector2(64,64))
	bag_count = Label.new()
	_style_label(bag_count, 14, false, Color.WHITE if ui_theme != "stg" else Color("#ffe28a"))
	bag_count.position = Vector2(8, 52)
	bag_count.custom_minimum_size = Vector2(48, 0)
	bag_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if ui_theme in ["note","wa"]:
		var pill := StyleBoxFlat.new()
		pill.bg_color = Color("#b33b2e") if ui_theme == "note" else Color("#B8372B")
		pill.set_corner_radius_all(10 if ui_theme == "note" else 0)
		bag_count.add_theme_stylebox_override("normal", pill)
	bag_button.add_child(bag_count)
	_icon_button(corner,"菜单","menu",_toggle_menu,Vector2(64,64))

	# Joystick.
	stick = TextureRect.new()
	knob = TextureRect.new()
	_pin(stick,Vector2(0,1),Vector2(18,-182))
	stick.size = Vector2(160,160)
	stick.texture = _tex("stick")
	stick.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stick.add_child(knob)
	knob.texture = _tex("knob")
	knob.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	knob.size = Vector2(62,62)
	knob.position = Vector2(49,49)
	knob.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Bottom-right thumb cluster: the shot in the corner, skills on an arc.
	var cluster := Control.new()
	cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cluster.size = Vector2(250,250)
	_pin(cluster, Vector2(1,1), Vector2(-260,-260))
	cluster.size = Vector2(250,250)
	shoot_button = _icon_button(cluster,"射击","shot",Callable(),Vector2(104,104) if ui_theme == "wa" else Vector2(94,94))
	_place(shoot_button, 0, 0)
	shoot_button.button_down.connect(func(): world._command(["combat","press"]))
	shoot_button.button_up.connect(func(): world._command(["combat","release"]))
	var skill := Vector2(59,118) if ui_theme == "wa" else Vector2(70,70)
	laser_button = _icon_button(cluster,"激光","laser",func(): world._command(["combat","laser"]),skill)
	spark_button = _icon_button(cluster,"极限火花 · Q · %d P" % SkillPower.SPARK_COST,"spark",func(): world._command(["combat","spark"]),skill)
	ice_button = _icon_button(cluster,"冰锥","ice",func(): world._command(["combat","ice"]),skill)
	moon_button = _icon_button(cluster,"宵暗月光弹","moon",func(): world._command(["combat","moon"]),skill)
	if ui_theme == "wa":
		_place(laser_button,159,46,-16.)
		_place(spark_button,113,103,-6.)
		_place(ice_button,59,127,4.)
		_place(moon_button,3,124,14.)
	else:
		_place(laser_button,152,12)
		_place(spark_button,134,82)
		_place(ice_button,82,134)
		_place(moon_button,12,152)
	ice_button.hide()
	moon_button.hide()
	wind_button = _icon_button(cluster,"风符「疾风红叶刃」","wind",func(): world._command(["combat","wind"]),skill)
	wind_button.hide()
	rainbow_button = _icon_button(cluster,"华彩乱战 · N · %d P · 冷却 4.5 秒" % SkillPower.RAINBOW_COST,"rainbow",func(): world._command(["combat","rainbow"]),skill)
	rainbow_button.hide()
	_layout_skill_arc()

	# Movement column left of the cluster.
	var motion := Control.new()
	motion.mouse_filter = Control.MOUSE_FILTER_IGNORE
	motion.size = Vector2(170,170)
	_pin(motion, Vector2(1,1), Vector2(-260-178,-178))
	motion.size = Vector2(170,170)
	jump_button = _icon_button(motion,"跳跃","jump",func(): world._command(["jump",0]),Vector2(78,78))
	_place(jump_button,4,4)
	up_button = _icon_button(motion,"升","up",Callable(),Vector2(70,70))
	_place(up_button,8,88)
	down_button = _icon_button(motion,"降","down",Callable(),Vector2(70,70))
	_place(down_button,8,8)
	up_button.button_down.connect(func(): _set_rise(1.0))
	up_button.button_up.connect(func(): _set_rise(0.0))
	down_button.button_down.connect(func(): _set_rise(-1.0))
	down_button.button_up.connect(func(): _set_rise(0.0))
	run_button = _icon_button(motion,"疾行","run",Callable(),Vector2(70,70))
	_place(run_button,8,92)
	run_button.toggle_mode = true
	run_button.toggled.connect(func(value: bool):
		world._command(["run",value])
		_highlight(run_button, value))
	mount_button = _icon_button(root,"骑扫帚","broom",func(): world._command(["mount",0]),Vector2(70,70))
	_pin(mount_button, Vector2(1,1), Vector2(-14-70,-260-90))
	if ui_theme != "classic":
		seat_button = _icon_button(root,"横坐","seat",func(): world._command(["seat",0]),Vector2(70,70))
		_pin(seat_button,Vector2(1,1),Vector2(-14-70-10-70,-260-90))
	else:
		seat_button = _button(root,"横坐",func(): world._command(["seat",0]),false)
		_pin(seat_button,Vector2(1,1),Vector2(-164,-337))
	seat_button.hide()

	# Same centre-bottom book slot as outdoor.gd. The outdoor caster is
	# suspended indoors, so its two actions must go to the active encounter.
	book_button = _button(root,"",func(): world._command(["combat","book"]),false)
	book_button.add_theme_font_override("font", LIBRARY_FONT)
	book_button.add_theme_font_size_override("font_size", 14)
	book_button.custom_minimum_size = Vector2(166,44)
	_pin(book_button,Vector2(.5,1),Vector2(-114,-68))
	cycle_button = _button(root,"换书",func(): world._command(["combat","cycle"]),false)
	cycle_button.add_theme_font_override("font", LIBRARY_FONT)
	cycle_button.custom_minimum_size = Vector2(58,44)
	_pin(cycle_button,Vector2(.5,1),Vector2(56,-68))
	potion_button = _button(root,"投掷",func(): world._command(["combat","potion"]),false)
	potion_button.add_theme_font_override("font",preload("res://scripts/ui/JourneyUI.otf"))
	potion_button.custom_minimum_size = Vector2(70,44)
	_pin(potion_button,Vector2(1,1),Vector2(-346,-235))
	for button: Button in [book_button,cycle_button,potion_button]:
		button.hide()
		# Buttons drawn directly over 3D need a backing (the settings panel
		# normally supplies the paper for note/wa).
		for state_name in ["normal","hover","pressed","disabled"]:
			var panel := _panel_style("panel")
			panel.set_content_margin_all(3.)
			button.add_theme_stylebox_override(state_name,panel)

	# Interact pill, toast, spell banner, flash.
	interact_button = _button(root,"互动",func(): world._command(["interact",0]),false)
	interact_button.custom_minimum_size = Vector2(170,50)
	_pin(interact_button, Vector2(0.5,1), Vector2(-85,-70))
	if ui_theme != "classic":
		var pill := _panel_style()
		if ui_theme == "stg":
			var dark := StyleBoxFlat.new()
			dark.bg_color = Color("#0a1230b0")
			dark.border_color = Color("#ffffffaa")
			dark.set_border_width_all(1)
			pill = dark
		pill.content_margin_left = 18
		pill.content_margin_right = 18
		for state_name in ["normal","hover","pressed"]:
			interact_button.add_theme_stylebox_override(state_name, pill)
		for state_name in ["font_color","font_hover_color","font_pressed_color"]:
			interact_button.add_theme_color_override(state_name, _ink())
	interact_button.hide()
	toast_box = PanelContainer.new()
	toast_box.add_theme_stylebox_override("panel", _panel_style("panel") if ui_theme != "stg" else _panel_style())
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pin(toast_box, Vector2(0.5,0), Vector2(-260,132))
	toast_box.custom_minimum_size.x = 520
	toast = Label.new()
	_style_label(toast, 20, ui_theme == "wa", _panel_ink() if ui_theme in ["note","wa"] else Color(0,0,0,0))
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_box.add_child(toast)
	toast_box.hide()
	spell = Label.new()
	_style_label(spell, 40 if ui_theme != "classic" else 28, true, Color("#ffe3a0") if ui_theme == "classic" else (Color("#b33b2e") if ui_theme == "note" else Color.WHITE))
	if ui_theme == "note" or ui_theme == "wa":
		spell.add_theme_color_override("font_outline_color", Color("#F3EAD3"))
		spell.add_theme_constant_override("outline_size", 10)
	_pin(spell,Vector2(0.38,0.30),Vector2(0,0))
	var reticle := Label.new()
	reticle.text = "＋"
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pin(reticle,Vector2(0.5,0.5),Vector2(-10,-10))
	lock_label = Label.new()
	_style_label(lock_label, 15, false, Color("#ffe282"))
	lock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lock_label.custom_minimum_size = Vector2(220, 24)
	lock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pin(lock_label, Vector2(0.5, 0.5), Vector2(-110, 16))
	lock_label.hide()
	freeze_overlay = ColorRect.new()
	freeze_overlay.color = Color(0.45, 0.85, 1.0, 0.24)
	freeze_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(freeze_overlay)
	freeze_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	freeze_overlay.hide()
	freeze_button = _button(root, "❄ 已被冰冻！狂点此处加速挣脱", func(): world._command(["combat","struggle"]), false)
	freeze_button.custom_minimum_size = Vector2(320, 62)
	_pin(freeze_button, Vector2(0.5, 0.62), Vector2(-160, 0))
	freeze_button.hide()
	flash = ColorRect.new()
	flash.color = Color(1.0,0.45,0.55,0.0) if ui_theme != "note" else Color(0.7,0.23,0.18,0.0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash)
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Panels: scrollable bag/settings/circle/quest panel clamped safely to landscape height.
	bag = PanelContainer.new()
	bag.add_theme_stylebox_override("panel", _panel_style("panel"))
	root.add_child(bag)
	bag.set_anchor(SIDE_LEFT, 0.5)
	bag.set_anchor(SIDE_RIGHT, 0.5)
	bag.set_anchor(SIDE_TOP, 0.04)
	bag.set_anchor(SIDE_BOTTOM, 0.96)
	bag.offset_left = -280
	bag.offset_right = 280
	bag.offset_top = 0
	bag.offset_bottom = 0
	bag_scroll = ScrollContainer.new()
	bag_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bag_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	bag_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bag.add_child(bag_scroll)
	bag_rows = VBoxContainer.new()
	bag_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_rows.add_theme_constant_override("separation", 8)
	bag_scroll.add_child(bag_rows)
	bag.hide()
	menu_panel = PanelContainer.new()
	menu_panel.add_theme_stylebox_override("panel", _panel_style("panel"))
	_pin(menu_panel, Vector2(1,0), Vector2(-400,0))
	menu_panel.custom_minimum_size = Vector2(400, 540)
	var menu_rows := VBoxContainer.new()
	menu_rows.add_theme_constant_override("separation", 12)
	menu_panel.add_child(menu_rows)
	var menu_title := Label.new()
	menu_title.text = "幻想乡巡游 · " + THEME_NAMES[ui_theme]
	_style_label(menu_title, 30, true, _panel_ink())
	menu_rows.add_child(menu_title)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	menu_rows.add_child(grid)
	outdoor_menu.clear()
	outdoor_menu.append(_menu_item(grid,"地图","map",_toggle_starts))
	outdoor_menu.append(_menu_item(grid,"留影","photo",func(): world._command(["photo",0])))
	outdoor_menu.append(_menu_item(grid,"昼夜","clock",_clock_preview))
	camera_button = _menu_item(grid,"第一人称" if first_person else "第三人称","camera",func(): world._command(["camera",not (world.mansion_visit.first_person if indoor_mode != "outside" and is_instance_valid(world.mansion_visit) else world.pilot.first_person)]))
	outdoor_menu.append(_menu_item(grid,"巡游","back",func(): world._command(["tour",0])))
	outdoor_menu.append(camera_button)
	_menu_item(grid,"设置","settings",_show_settings)
	var foot := HBoxContainer.new()
	menu_rows.add_child(foot)
	var cycle := _button(foot,"换界面风格",func(): save_theme(THEMES[(THEMES.find(ui_theme)+1) % THEMES.size()]),false)
	cycle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var shut := _button(foot,"关闭",func(): menu_panel.hide(),false)
	shut.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_panel.hide()
	flightMode(mounted_now)
	_refresh_stats()
	_refresh_count()
	root.resized.connect(_fit_hud_panels)
	status_column.resized.connect(_fit_hud_panels)
	boss_strip.resized.connect(_fit_hud_panels)
	_fit_hud_panels()

func _fit_hud_panels() -> void:
	# A damaged player gains a heal button. Keep the wider row clear of
	# the boss bar at 16:9 and leave the stick free on paper skins.
	var available := Vector2(root.size.x*.285,root.size.y-198.)
	var fit := available/status_column.size.max(Vector2.ONE)
	status_column.scale = Vector2.ONE*clampf(minf(fit.x,fit.y),.5,1.)
	var side := maxf(226.,status_column.position.x+status_column.size.x*status_column.scale.x+10.)
	boss_strip.pivot_offset = Vector2(230.,0.)
	boss_strip.scale = Vector2.ONE*clampf((root.size.x-2.*side)/maxf(boss_strip.size.x,1.),.5,1.)

func _rebuild() -> void:
	var was_visible := root.visible
	for button: Button in touch_buttons.values():
		if is_instance_valid(button): button.button_up.emit()
	touch_buttons.clear()
	_reset_input()
	buttons.clear()
	revivals.clear()
	root.queue_free()
	_build()
	root.visible = was_visible
	if indoor_mode != "outside":
		scarletRoom(indoor_data.get("room","mansion"))
		_room_radar()
		hint(world.prompt)
		_refresh_quest_card()
	if not last_combat.is_empty(): callv("combatState",last_combat)
	if not last_boss.is_empty(): callv("bossState", last_boss)
	if is_instance_valid(world) and world.get("combat") != null:
		world.combat._previous_hud.clear()

func _place(control: Control, right: float, bottom: float, degrees := 0.0) -> void:
	var parent_size: Vector2 = control.get_parent().size
	control.size = control.custom_minimum_size
	control.position = parent_size - Vector2(right,bottom) - control.size
	if degrees != 0.0:
		control.pivot_offset = control.size * 0.5
		control.rotation_degrees = degrees

func _safe_area() -> void:
	var area := DisplayServer.get_display_safe_area()
	var pixels := DisplayServer.window_get_size()
	if not area.has_area() or pixels.x<=0 or pixels.y<=0 or not is_instance_valid(root): return
	var factor := get_viewport().get_visible_rect().size/Vector2(pixels)
	root.offset_left=maxf(0.,area.position.x*factor.x)
	root.offset_top=maxf(0.,area.position.y*factor.y)
	root.offset_right=-maxf(0.,(pixels.x-area.end.x)*factor.x)
	root.offset_bottom=-maxf(0.,(pixels.y-area.end.y)*factor.y)

func _clock_preview() -> void:
	clock_preview=(clock_preview+2)%5-1
	world._command(["lighting",clock_preview])
	message("自动昼夜" if clock_preview<0 else ["大白天","黄昏","午夜","凌晨"][clock_preview])

func remember_photo(path: String) -> void:
	last_photo=path
	var config:=ConfigFile.new()
	config.set_value("journal","photo",path)
	config.save("user://photo.cfg")

func _journal() -> void:
	_show_bag("")
	var tally: Dictionary = save_data.get("wild",{})
	var notes := "野外见闻  蓝点 %d · 妖精 %d · 毛玉 %d · 向日葵妖精 %d · 幽灵 %d · 赛钱 %d" % [
		int(tally.get("points",0)),int(tally.get("fairy",0)),int(tally.get("kedama",0)),
		int(tally.get("sunflower",0)),int(tally.get("phantom",0)),int(tally.get("offerings",0))]
	var label := _panel_label(notes, 16)
	bag_rows.add_child(label)
	bag_rows.move_child(label,1)
	if last_photo.is_empty():
		var config:=ConfigFile.new()
		if config.load("user://photo.cfg")==OK:last_photo=config.get_value("journal","photo","")
	if not last_photo.is_empty() and FileAccess.file_exists(last_photo):
		var image:=Image.load_from_file(last_photo)
		if image:
			var preview:=TextureRect.new()
			preview.texture=ImageTexture.create_from_image(image)
			preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			preview.custom_minimum_size=Vector2(220,100)
			bag_rows.add_child(preview)
			bag_rows.move_child(preview,1)

func _pin(control: Control, anchor: Vector2, offset: Vector2) -> void:
	if control.get_parent() == null: root.add_child(control)
	control.set_anchor(SIDE_LEFT,anchor.x)
	control.set_anchor(SIDE_RIGHT,anchor.x)
	control.set_anchor(SIDE_TOP,anchor.y)
	control.set_anchor(SIDE_BOTTOM,anchor.y)
	control.position = root.size * anchor + offset
	control.offset_left = offset.x
	control.offset_top = offset.y

func _register(button: Button, action: Callable) -> void:
	buttons.append(button)
	button.tree_exiting.connect(func(): buttons.erase(button))
	button.button_down.connect(func():
		button.pivot_offset = button.size * 0.5
		create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(button, "scale", Vector2(0.93, 0.93), 0.08))
	button.button_up.connect(func():
		button.pivot_offset = button.size * 0.5
		create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(button, "scale", Vector2.ONE, 0.14))
	if action.is_valid(): button.pressed.connect(action)

func _animate_show(ctrl: Control, slide_x := 0.0) -> void:
	if not is_instance_valid(ctrl): return
	ctrl.show()
	ctrl.modulate.a = 0.0
	ctrl.pivot_offset = ctrl.size * 0.5
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(ctrl, "modulate:a", 1.0, 0.18)
	if absf(slide_x) > 0.5:
		var base_x := ctrl.position.x
		ctrl.position.x = base_x + slide_x
		tw.tween_property(ctrl, "position:x", base_x, 0.22)
	else:
		ctrl.scale = Vector2(0.95, 0.95)
		tw.tween_property(ctrl, "scale", Vector2.ONE, 0.20)

## A text button for panels, styled for the active skin.
func _button(parent: Control, title: String, action: Callable, large: bool = true) -> Button:
	var button := Button.new()
	button.text = title
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(58,49) if large else Vector2(0,44)
	var style := StyleBoxFlat.new()
	var pressed: StyleBoxFlat
	var ink := _panel_ink()
	match ui_theme:
		"stg":
			style.bg_color = Color("#ffffff10")
			style.border_color = Color("#ffffff88")
			style.set_border_width_all(1)
		"note":
			style.bg_color = Color("#ffffff00")
			style.border_color = Color("#2f2620")
			style.set_border_width_all(2)
			style.set_corner_radius_all(18)
		"wa":
			style.bg_color = Color("#ffffff00")
			style.border_color = Color("#B8372B")
			style.set_border_width_all(2)
			ink = Color("#B8372B")
		_:
			style.bg_color = Color("#223b34e8")
			style.border_color = Color("#ccad6a")
			style.set_border_width_all(1)
			style.set_corner_radius_all(9)
			ink = Color("#fff0cf")
	style.content_margin_left = 12
	style.content_margin_right = 12
	pressed = style.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#62603e") if ui_theme == "classic" else Color(ink.r,ink.g,ink.b,0.18)
	button.add_theme_stylebox_override("normal",style)
	button.add_theme_stylebox_override("hover",style)
	button.add_theme_stylebox_override("pressed",pressed)
	button.add_theme_stylebox_override("disabled",style)
	button.add_theme_font_override("font", _title_font() if ui_theme in ["wa","note"] else BODY_FONT)
	button.add_theme_font_size_override("font_size", 20 if ui_theme in ["wa","note"] else 17)
	for state_name in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(state_name, ink)
	button.add_theme_color_override("font_disabled_color", Color(ink.r,ink.g,ink.b,0.45))
	parent.add_child(button)
	_register(button, action)
	return button

## An emblem button whose picture comes from the active skin.
func _icon_button(parent: Control, title: String, icon: String, action: Callable, size: Vector2) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = title
	button.accessibility_name = title
	button.custom_minimum_size = size
	button.size = size
	for state_name in ["normal","pressed","focus","hover","disabled","hover_pressed"]:
		button.add_theme_stylebox_override(state_name,StyleBoxEmpty.new())
	var art := TextureRect.new()
	art.name = "Art"
	button.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	match icon:
		"rainbow": art.texture = preload("res://scripts/mobile/rainbow.svg") if ui_theme == "classic" else _tex(icon)
		"wind": art.texture = preload("res://scripts/mobile/wind.svg") if ui_theme == "classic" else _tex(icon)
		_: art.texture = _tex(icon)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var seal := ShaderMaterial.new()
	seal.shader = SEAL
	seal.set_shader_parameter("down", ui_theme == "classic" and icon == "down")
	art.material = seal
	button.set_meta("seal",seal)
	parent.add_child(button)
	_register(button, action)
	return button

func _layout_skill_arc() -> void:
	var slots: Array = []
	for b in [laser_button, spark_button, ice_button, moon_button, wind_button, rainbow_button]:
		if is_instance_valid(b) and b.visible:
			slots.append(b)
	if slots.is_empty():
		# Place all hidden defaults cleanly so tests querying unrevealed rects never overlap.
		var def_pos := [Vector2(159,46),Vector2(113,103),Vector2(59,127),Vector2(3,124),Vector2(204,158),Vector2(148,224)] if ui_theme == "wa" else [Vector2(152,12),Vector2(134,82),Vector2(82,134),Vector2(12,152),Vector2(167,160),Vector2(167,231)]
		var def_ang := [-16.,-6.,4.,14.,-20.,-10.] if ui_theme == "wa" else [0.,0.,0.,0.,0.,0.]
		var all := [laser_button, spark_button, ice_button, moon_button, wind_button, rainbow_button]
		for i in all.size():
			if is_instance_valid(all[i]):
				_place(all[i], def_pos[i].x, def_pos[i].y, def_ang[i])
		return
	var arc_pos := [Vector2(159,46),Vector2(113,103),Vector2(59,127),Vector2(3,124),Vector2(204,158),Vector2(148,224)] if ui_theme == "wa" else [Vector2(152,12),Vector2(134,82),Vector2(82,134),Vector2(12,152),Vector2(167,160),Vector2(167,231)]
	var arc_ang := [-16.,-6.,4.,14.,-20.,-10.] if ui_theme == "wa" else [0.,0.,0.,0.,0.,0.]
	for i in slots.size():
		var idx := mini(i, arc_pos.size() - 1)
		_place(slots[i] as Button, arc_pos[idx].x, arc_pos[idx].y, arc_ang[idx])

func _menu_item(parent: Control, title: String, icon: String, action: Callable) -> Button:
	var button := _button(parent, title, func():
		menu_panel.hide()
		action.call(), false)
	button.custom_minimum_size = Vector2(112, 96)
	button.icon = _tex(icon)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.add_theme_constant_override("icon_max_width", 48)
	return button

func _highlight(button: Button, on: bool) -> void:
	button.modulate = Color(1.25,1.15,0.85) if on else Color.WHITE

func _toggle_menu() -> void:
	if menu_panel.visible:
		menu_panel.hide()
		return
	bag.hide()
	_reset_input()
	_animate_show(menu_panel, 48.0)

# ------------------------------------------------------------------ input
func _send_axes() -> void:
	knob.position = Vector2(49,49) + move_axis*44.
	world._command(["touch",move_axis.x,move_axis.y,rise,0.0,0.0])

func _set_rise(value: float) -> void:
	rise = value
	_send_axes()

func _overlay_active() -> bool:
	return (is_instance_valid(prologue) and prologue.is_open()) or (is_instance_valid(galgame) and galgame.is_open())

func _input(event: InputEvent) -> void:
	if _overlay_active(): return
	if not is_instance_valid(root) or not root.visible: return
	# Handle finger drag-scrolling inside the centered scrollable panel (bag / circle / quests / settings)
	if is_instance_valid(bag) and bag.visible:
		if event is InputEventScreenDrag and event.index == bag_drag_finger:
			if (event.position - bag_drag_start).length() > 10.0:
				bag_dragging = true
				var held_btn: Button = touch_buttons.get(event.index)
				if is_instance_valid(held_btn):
					touch_buttons.erase(event.index)
					held_btn.button_up.emit()
			if bag_dragging and is_instance_valid(bag_scroll):
				var dy: float = event.position.y - bag_drag_last_y
				bag_scroll.scroll_vertical = maxi(0, bag_scroll.scroll_vertical - roundi(dy))
			bag_drag_last_y = event.position.y
			get_viewport().set_input_as_handled()
			return
	# A drag can cross a HUD control after it has been captured. Process it
	# before GUI routing, including when the two thumbs move in one frame.
	if event is InputEventScreenDrag and not bag.visible and not menu_panel.visible:
		if event.index == move_finger or event.index == look_finger or event.index == pinch_finger:
			_drag_control(event)
			get_viewport().set_input_as_handled()
			return
	if not event is InputEventScreenTouch: return
	if event.pressed:
		var in_bag: bool = is_instance_valid(bag) and bag.visible and bag.get_global_rect().has_point(event.position)
		if in_bag:
			bag_drag_finger = event.index
			bag_drag_start = event.position
			bag_drag_last_y = event.position.y
			bag_dragging = false
		for index in range(buttons.size()-1,-1,-1):
			var button := buttons[index]
			if not button.is_visible_in_tree() or button.disabled: continue
			if is_instance_valid(bag_scroll) and bag_scroll.is_ancestor_of(button):
				if not bag.visible or not bag_scroll.get_global_rect().has_point(event.position): continue
			elif in_bag:
				continue
			if button.get_global_rect().has_point(event.position):
				touch_buttons[event.index] = button
				button.button_down.emit()
				get_viewport().set_input_as_handled()
				return
		if in_bag:
			get_viewport().set_input_as_handled()
			return
		# Tapping the quest tracker card opens quest details
		if is_instance_valid(quest_box) and quest_box.visible and quest_box.get_global_rect().has_point(event.position):
			_show_quests("all", "")
			get_viewport().set_input_as_handled()
			return
	else:
		var was_drag := false
		if event.index == bag_drag_finger:
			was_drag = bag_dragging
			bag_drag_finger = -1
			bag_dragging = false
		var button: Button = touch_buttons.get(event.index)
		if is_instance_valid(button):
			touch_buttons.erase(event.index)
			button.button_up.emit()
			if not was_drag and not event.canceled and button.is_visible_in_tree() and not button.disabled and button.get_global_rect().has_point(event.position):
				if button.toggle_mode: button.button_pressed = not button.button_pressed
				button.pressed.emit()
			get_viewport().set_input_as_handled()
		if event.index == move_finger:
			move_finger = -1
			stick.position = Vector2(18,root.size.y-182)
			move_axis = Vector2.ZERO
			_send_axes()
		if event.index == pinch_finger:
			pinch_finger = -1
			pinch_span = 0.0
		elif event.index == look_finger:
			if pinch_finger != -1:
				# Promote remaining finger seamlessly without jumping camera angle.
				look_finger = pinch_finger
				look_pos = pinch_pos
				pinch_finger = -1
				pinch_span = 0.0
			else:
				look_finger = -1

func _unhandled_input(event: InputEvent) -> void:
	if _overlay_active(): return
	if not root.visible or bag.visible or menu_panel.visible or not is_instance_valid(world): return
	if event is InputEventScreenTouch and event.pressed:
		# Assign a finger once by its starting half. Crossing the centre during
		# a drag never turns the joystick into a zoom or camera gesture.
		if event.position.x < root.size.x * 0.47:
			if move_finger != -1: return
			pinch_finger = -1
			pinch_span = 0.
			move_finger = event.index
			move_origin = event.position
			stick.global_position = move_origin-stick.size*.5
		elif look_finger == -1:
			look_finger = event.index
			look_pos = event.position
		elif move_finger == -1 and pinch_finger == -1 and event.index != look_finger:
			pinch_finger = event.index
			pinch_pos = event.position
			pinch_span = look_pos.distance_to(pinch_pos)

func _drag_control(event: InputEventScreenDrag) -> void:
	if event.index == move_finger:
		var raw := (event.position-move_origin)/78.
		move_axis = raw.normalized() * clampf((raw.length()-.055)/.945,0.,1.)
		_send_axes()
	elif event.index == look_finger or event.index == pinch_finger:
		if event.index == look_finger:
			look_pos = event.position
		else:
			pinch_pos = event.position
		if look_finger != -1 and pinch_finger != -1:
			var new_span := look_pos.distance_to(pinch_pos)
			if pinch_span > 12.0:
				var delta_dist := -(new_span - pinch_span) * (6.8 / maxf(1.0, minf(root.size.x, root.size.y)))
				if absf(delta_dist) > 0.001:
					world._command(["camera_zoom", delta_dist])
			pinch_span = new_span
		elif event.index == look_finger:
			var angle: Vector2 = event.relative * (2.75 / maxf(1.0,minf(root.size.x,root.size.y)))
			world._command(["touch",move_axis.x,move_axis.y,rise,angle.x,angle.y])

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and is_instance_valid(world):
		for button: Button in touch_buttons.values():
			if is_instance_valid(button): button.button_up.emit()
		touch_buttons.clear()
		_reset_input()
		world._command(["pause",true])
	elif what == NOTIFICATION_APPLICATION_RESUMED and is_instance_valid(world):
		world._command(["pause",false])

# ------------------------------------------------------------------ world API
func options() -> String:
	save_data = voyage.read_slot(voyage.active)
	_refresh_count()
	return JSON.stringify({"device":"mobile","low":true,"scene":"forest","flight_save":save_data,"audio":voyage.enabled("music"),"quality":voyage.preference("graphics","auto")})

func _toggle_minimap() -> void:
	minimap_collapsed = not minimap_collapsed
	if is_instance_valid(minimap):
		if not minimap_collapsed:
			_animate_show(minimap)
		else:
			minimap.hide()
	if is_instance_valid(minimap_coord): minimap_coord.visible = not minimap_collapsed
	if is_instance_valid(minimap_toggle): minimap_toggle.text = "展开" if minimap_collapsed else "收起"
	_refresh_stats()

func location(id: String) -> void:
	place = id
	_refresh_stats()
func ready() -> void:
	root.show()
	if not PrologueManga.has_seen():
		_open_prologue()

func photoMode(active: bool) -> void:
	if active:
		_reset_input()
		bag.hide()
		menu_panel.hide()
		for btn: Button in touch_buttons.values():
			if is_instance_valid(btn): btn.button_up.emit()
		touch_buttons.clear()
	root.visible = not active

func rhythmMode(active: bool) -> void:
	if active:
		_reset_input()
		for button: Button in touch_buttons.values():
			if is_instance_valid(button): button.button_up.emit()
		touch_buttons.clear()
		bag.hide()
		menu_panel.hide()
	root.visible = not active

func _open_prologue() -> void:
	if not is_instance_valid(prologue): return
	bag.hide()
	menu_panel.hide()
	_reset_input()
	if world: world._command(["pause", true])
	prologue.open()
func position(x: float,z: float,yaw: float) -> void:
	player_xz = Vector2(x, z)
	player_yaw_now = yaw
	if is_instance_valid(minimap):
		minimap.player_pos = player_xz
		minimap.player_yaw = yaw
		if minimap.visible: minimap.queue_redraw()
	if is_instance_valid(minimap_coord):
		var foe_note := "  ·  敌影 %d" % enemy_count if enemy_count > 0 else "  ·  周边平静"
		minimap_coord.text = "X %d  Z %d%s" % [roundi(x), roundi(z), foe_note]
	_refresh_quest_card()
func radar(serialized: String) -> void:
	var parsed: Variant = JSON.parse_string(serialized)
	if parsed is Array and is_instance_valid(minimap):
		outside_radar = parsed
		minimap.enemies = parsed
		var foes := 0
		for e in parsed:
			if e is Array and e.size() >= 3 and int(e[2]) <= 2:
				foes += 1
		enemy_count = foes
		if minimap.visible: minimap.queue_redraw()
		if is_instance_valid(minimap_coord):
			var foe_note := "  ·  敌影 %d" % enemy_count if enemy_count > 0 else "  ·  周边平静"
			minimap_coord.text = "X %d  Z %d%s" % [roundi(player_xz.x), roundi(player_xz.y), foe_note]
func camera(first: bool) -> void:
	first_person = first
	if is_instance_valid(camera_button): camera_button.text = "第一人称" if first else "第三人称"
func hint(value: String) -> void:
	if value == "神乐之夜":
		interact_button.add_theme_font_override("font", preload("res://scripts/rhythm/Kagura.otf"))
		interact_button.text = value
		interact_button.show()
		return
	var gate := value.contains("红美铃")
	var regular := _title_font() if ui_theme in ["wa","note"] else BODY_FONT
	var indoors := indoor_mode != "outside"
	interact_button.add_theme_font_override("font", indoor_title if indoors else (MANOR_FONT if value.contains("红魔馆") else (GATE_FONT if gate else regular)))
	interact_button.text = ("采 · " + value) if not indoors and not gate and ui_theme != "classic" and not value.is_empty() else value
	interact_button.visible = not value.is_empty()
func message(value: String) -> void:
	toast.add_theme_font_override("font", GATE_FONT if value.contains("华彩乱战") else (_title_font() if ui_theme=="wa" else _text_font()))
	toast.text = value
	_animate_show(toast_box)
	toast_timer.start(2.9)
func dialogue(payload_json: String) -> void:
	if is_instance_valid(galgame):
		galgame.open_dialogue(payload_json)
func spellCutin(char_id: String, spell_name: String) -> void:
	if is_instance_valid(galgame):
		galgame.show_cutin(char_id, spell_name)
func station(id: String) -> void:
	if id.begins_with("circle:"):
		_show_circle(id.trim_prefix("circle:"))
	else:
		_show_bag(id)
func visit(_meal: bool,_tonic: bool) -> void: message("拜访了博丽灵梦")
func sfx(_name: String) -> void: pass
func touring(active: bool) -> void:
	if active: message("沿路巡游 · 滑动可接管")
func clockPhase(stage: int) -> void:
	phase = PHASES[posmod(stage,4)]
	_refresh_stats()
func seatMode(side: bool) -> void:
	if ui_theme != "classic":
		seat_button.tooltip_text = "跨坐" if side else "横坐"
		seat_button.accessibility_name = seat_button.tooltip_text
	else:
		seat_button.text = "跨坐" if side else "横坐"
	_highlight(seat_button,side)
	run_button.disabled = side

func swimMode(active: bool) -> void:
	rise = 0.
	if not active:
		flightMode(world.pilot.mounted)
		return
	run_button.button_pressed = false
	run_button.hide()
	jump_button.hide()
	up_button.show()
	down_button.show()
	up_button.accessibility_name = "上浮"
	down_button.accessibility_name = "下潜"

func flightMode(mounted: bool) -> void:
	run_button.show()
	up_button.accessibility_name = "升"
	down_button.accessibility_name = "降"
	seat_button.visible = mounted
	seatMode(mounted and (world.mansion_visit.side_saddle if indoor_mode != "outside" and is_instance_valid(world.mansion_visit) else world.pilot.side_saddle))
	mounted_now = mounted
	mount_button.accessibility_name = "收扫帚" if mounted else "骑扫帚"
	_highlight(mount_button, mounted)
	jump_button.visible = not mounted
	up_button.visible = mounted
	down_button.visible = mounted
	# Walking: run sits above jump. Flying: boost sits left of descend.
	if mounted:
		_place(run_button, 92, 8)
	else:
		_place(run_button, 8, 96)
	(run_button.get_node("Art") as TextureRect).texture = _tex("boost" if mounted else "run")
	if not mounted and world.pilot.swim.active and indoor_mode == "outside": swimMode(true)

func telemetry(height: float,speed: float,_time: float,_buff: int,extra: String = "") -> void:
	height_m = roundi(height)
	current_speed = roundi(speed*3.6)
	wild_status = extra
	_refresh_stats()
func combatState(power: float,left: float,laser_wait: float,spark_wait: float,mode: String,enabled: bool,hp: int = 3,max_hp: int = 3,auto_fire: bool = true,locked_name: String = "",freeze_left: float = 0.0, wind_on: bool = false, wind_cd: float = 0.0, mimic_progress: float = -1.0, rainbow_on: bool = false, rainbow_cd: float = 0.0) -> void:
	last_combat = [power,left,laser_wait,spark_wait,mode,enabled,hp,max_hp,auto_fire,locked_name,freeze_left,wind_on,wind_cd,mimic_progress,rainbow_on,rainbow_cd]
	var dirty := false
	if pmeter.power != power:
		pmeter.power = power
		pmeter.queue_redraw()
		dirty = true
	if hp != current_hp or max_hp != current_max_hp:
		current_hp = hp
		current_max_hp = max_hp
		if is_instance_valid(hp_meter):
			hp_meter.hp = hp
			hp_meter.max_hp = max_hp
			hp_meter.queue_redraw()
		dirty = true
	if is_instance_valid(heal_button):
		heal_button.visible = hp < max_hp
		heal_button.disabled = not enabled or hp >= max_hp or power < SkillPower.HEAL_COST
	if is_instance_valid(autofire_button):
		autofire_button.text = "自射:开" if auto_fire else "自射:关"
	if is_instance_valid(lock_label):
		lock_label.visible = enabled and not locked_name.is_empty()
		if lock_label.visible:
			lock_label.text = "◎ 锁定 · " + locked_name
	if is_instance_valid(freeze_overlay) and is_instance_valid(freeze_button):
		var frozen := enabled and freeze_left > 0.02
		var mimic_trapped := enabled and mimic_progress >= 0.0
		freeze_overlay.visible = frozen
		freeze_button.visible = frozen or mimic_trapped
		if mimic_trapped:
			freeze_button.text = "💢 被宝箱怪咬住了 (%d%%) · 狂点加速挣脱！" % roundi(clampf(mimic_progress, 0.0, 1.0) * 100.0)
		elif frozen:
			freeze_button.text = "❄ 已被冰冻 (%.1fs) · 狂点加速挣脱！" % freeze_left
	if dirty:
		_refresh_stats()
	var laser_eq: bool = world.pack.is_skill_equipped("laser") if world != null else true
	var spark_eq: bool = world.pack.is_skill_equipped("spark") if world != null else true
	wind_button.visible = wind_on
	wind_button.disabled = power < SkillPower.SKILL_COST or not enabled or mode!="idle" or wind_cd>.001 or freeze_left>0.
	_seal(wind_button,wind_cd/4.)
	rainbow_button.visible = rainbow_on
	rainbow_button.disabled = power < SkillPower.RAINBOW_COST or not enabled or mode!="idle" or rainbow_cd>.001 or freeze_left>0.0 or mimic_progress>=0.0
	if rainbow_on:
		_seal(rainbow_button,rainbow_cd/4.5)
	laser_button.visible = laser_eq
	laser_button.disabled = not enabled or not laser_eq or (mode!="laser" and (power < SkillPower.SKILL_COST or mode!="idle" or laser_wait>0.01 or freeze_left>0.))
	_highlight(laser_button, mode == "laser")
	_seal(laser_button,left/5. if mode=="laser" else laser_wait/7.)
	spark_button.visible = spark_eq
	spark_button.disabled = not enabled or not spark_eq or power < SkillPower.SPARK_COST or mode not in ["idle","laser"] or spark_wait>0.01 or freeze_left>0.
	_seal(spark_button,spark_wait/4.,power>=SkillPower.MAX_POWER and spark_wait<=0.01)

	if not last_boss.is_empty():
		ice_button.disabled = power < SkillPower.SKILL_COST or last_boss[8] > .01
		moon_button.disabled = power < SkillPower.SKILL_COST or last_boss[11] > .01
	_layout_skill_arc()

func _seal(button: Button, remaining: float, charged := false) -> void:
	var mat := button.get_meta("seal") as ShaderMaterial
	mat.set_shader_parameter("remaining",clampf(remaining,0.,1.))
	mat.set_shader_parameter("charged",1. if charged and ui_theme == "classic" else 0.)
	if charged and ui_theme != "classic":
		button.modulate = Color(1.2,1.12,0.85)
	elif not button.button_pressed:
		button.modulate = Color.WHITE

func bossState(live: bool,hp: int,maximum: int,stage_no: int,life: int,graze: int,label: String,learned: bool,cooldown: float,boss_name: String="琪露诺",moon_learned: bool=false,moon_cd: float=0.) -> void:
	last_boss = [live,hp,maximum,stage_no,life,graze,label,learned,cooldown,boss_name,moon_learned,moon_cd]
	boss_strip.visible = live
	var gate := boss_name == "红美铃"
	var spent := clampi(floori((stage_no-1)/2.),0,3)
	boss_line.text = "%s  %s" % [boss_name,"★".repeat(3-spent) + ("☆".repeat(spent) if gate else "")]
	if indoor_mode == "fight":
		boss_line.add_theme_font_override("font",indoor_title)
		boss_caption.add_theme_font_override("font",indoor_title)
		lock_label.add_theme_font_override("font",indoor_title)
	elif gate != boss_line.has_meta("gate"):
		if gate: boss_line.set_meta("gate",true)
		else: boss_line.remove_meta("gate")
		boss_line.add_theme_font_override("font",GATE_FONT if gate else _title_font())
		boss_caption.add_theme_font_override("font",GATE_FONT if gate else _title_font())
	boss_status.text = "%d/6   GRAZE %d" % [stage_no,graze]
	health_meter.value = life
	var track: String = BATTLE_TRACKS.get(boss_name, "") if live else ""
	if track != shown_track:
		shown_track = track
		battle_music_credit.text = "♪ %s · 幻想乡巡游" % track
		battle_music_credit.visible = not track.is_empty()
		if not track.is_empty(): battle_music_timer.start(5.0)
	boss_meter.fraction = float(hp)/maximum
	if ui_theme == "stg":
		boss_meter.glow = Color("#77edb680") if gate else (Color("#c88dff66") if boss_name == "露米娅" else Color("#82d2ff66"))
	boss_meter.queue_redraw()
	boss_caption.text = label
	boss_caption.visible = not label.is_empty()
	if live and label!=last_caption and not label.is_empty():
		boss_caption.modulate.a=0.
		create_tween().tween_property(boss_caption,"modulate:a",1.,.25)
	last_caption=label
	moon_button.visible=moon_learned
	moon_button.disabled=pmeter.power < SkillPower.SKILL_COST or moon_cd>.01
	_seal(moon_button,moon_cd/4.)
	ice_button.visible = learned
	ice_button.disabled = pmeter.power < SkillPower.SKILL_COST or cooldown>.01
	_seal(ice_button,cooldown/3.5)
	_layout_skill_arc()
	# The shared bridge emits indoorHud, combatState and then bossState.
	# Apply only room-specific restrictions after the normal skin and seals.
	if indoor_mode != "outside": _room_buttons()

func ice_chime(kind: String) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var samples := PackedByteArray()
	var long := kind in ["pichuun","break"]
	var n := 8800 if long else 3308
	samples.resize(n*2)
	var f := {"graze":1460.,"pichuun":1180.,"break":520.}.get(kind,1890.) as float
	var sweep := {"graze":2300.,"pichuun":-1350.,"break":1250.}.get(kind,-3000.) as float
	for i in n:
		var t := float(i)/wav.mix_rate
		var tone := TAU*(f*t+sweep*t*t)
		var body := signf(sin(tone))*.55 if kind == "pichuun" else sin(tone)
		var value := (body+.34*sin(1.52*tone))*minf(t*270.,1.)*exp(-t*(7.5 if long else 34.))
		samples.encode_s16(i*2,roundi(2700.*value))
	wav.data = samples
	return wav

func _retreat_chime() -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var samples := PackedByteArray()
	var count := roundi(wav.mix_rate * 0.23)
	samples.resize(count * 2)
	for i in count:
		var t := float(i) / wav.mix_rate
		var echo := maxf(0.0, t - 0.046)
		var first := sin(TAU * (880.0 * t - 140.0 * t * t)) * minf(t / 0.008, 1.0) * exp(-38.0 * t)
		var second := sin(TAU * (1175.0 * echo - 180.0 * echo * echo)) * minf(echo / 0.008, 1.0) * exp(-36.0 * echo)
		var tail := minf((count - 1 - i) / (0.018 * wav.mix_rate), 1.0)
		samples.encode_s16(i * 2, roundi((first * 2150.0 + second * 1350.0) * tail))
	wav.data = samples
	return wav

func combatEvent(event: String,_strength: int) -> void:
	var has_sfx: bool = world != null and world.get("sfx") != null and is_instance_valid(world.sfx)
	var now := Time.get_ticks_msec()
	if not has_sfx and (event == "retreat" or event == "defeat") and world.audio_enabled and now - last_retreat >= 130:
		last_retreat = now
		retreat_voice.play()
	if not has_sfx and ice_tones.has(event) and world.audio_enabled and now-last_chime>=65:
		last_chime = now
		ice_voice.stream = ice_tones[event]
		ice_voice.play()
	if event == "charge":
		spell.text = "恋符「极限火花」"
		spell_timer.start(1.8)
	elif event == "pichuun":
		_flash(0.62, 0.42)
		Input.vibrate_handheld(140)
	elif event == "break" or event == "defeat":
		_flash(0.30, 0.5, Color(1,1,1))
		Input.vibrate_handheld(60 if event == "break" else 220)

func _flash(strength: float, seconds: float, tint := Color(0,0,0,0)) -> void:
	if not is_instance_valid(flash): return
	var base := flash.color
	if tint.a > 0.0: base = Color(tint.r,tint.g,tint.b,0.0)
	elif ui_theme == "note": base = Color(0.7,0.23,0.18,0.0)
	else: base = Color(1.0,0.45,0.55,0.0)
	flash.color = Color(base.r,base.g,base.b,strength)
	create_tween().tween_property(flash,"color:a",0.0,seconds)

func _refresh_stats() -> void:
	if not is_instance_valid(stats): return
	var region_name: String = REGIONS.get(place, "河谷原野" if place == "valley" else place)
	var badge := (" · 红点%d" % enemy_count) if minimap_collapsed and enemy_count > 0 else ""
	if indoor_mode != "outside":
		var local_phase: String = PHASES[posmod(int(indoor_data.get("phase",1)),4)]
		place_label.text = ROOMS.get(minimap.room,"红魔馆") + " · " + local_phase
		stats.text = "Y %.1f m   %.1f km/h" % [indoor_data.get("y",0.),float(indoor_data.get("speed",0.))*3.6]
	else:
		place_label.text = region_name + " · " + phase + badge
		stats.text = "海拔 %d m   航速 %d km/h" % [height_m,current_speed]
		if not wild_status.is_empty(): stats.text += "\n" + wild_status
	if is_instance_valid(hp_label):
		hp_label.text = "生命 %d/%d" % [current_hp, current_max_hp]
	var p := floori(pmeter.power + 0.001)
	power_label.text = ("P %d/200" if ui_theme != "wa" else "灵力 %d/200") % p

func _refresh_count() -> void:
	if is_instance_valid(bag_count): bag_count.text = "×%d" % int(save_data.get("used",0))

func progress(serialized: String) -> void:
	var data: Variant = JSON.parse_string(serialized)
	if not data is Dictionary: return
	save_data = data
	last_save_ok = voyage.write_slot(voyage.active,serialized)
	if not last_save_ok:
		message("存档失败")
	_refresh_count()
	_refresh_revival()
	_refresh_quest_card()

# ------------------------------------------------------------------ panels
func _panel_label(text: String, size := 18, title := false) -> Label:
	var label := Label.new()
	label.text = text
	_style_label(label, size, title, _panel_ink())
	label.remove_theme_constant_override("outline_size")
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _show_settings() -> void:
	_reset_panel()
	bag_rows.add_child(_panel_label("探索设置", 30, true))
	var journey := HBoxContainer.new()
	bag_rows.add_child(journey)
	_button(journey,"存档 0%d" % voyage.active,func(): world._command(["save"]),false).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(journey,"返回标题",func(): world._command(["title"]),false).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var quality: String = str(voyage.preference("graphics","auto"))
	var current: String = VisualBudget.LABELS.get(quality,"自动")
	_button(bag_rows,"画质 · "+current,func():
		var next: String = VisualBudget.PROFILES[(VisualBudget.PROFILES.find(quality)+1)%VisualBudget.PROFILES.size()]
		voyage.change("graphics",next)
		world._command(["quality",next])
		_show_settings(), false)
	quality_label = _panel_label("",16)
	bag_rows.add_child(quality_label)
	graphicsTier(world._perf_tier)
	bag_rows.add_child(_panel_label("界面风格"))
	var picks := HBoxContainer.new()
	picks.add_theme_constant_override("separation", 8)
	bag_rows.add_child(picks)
	for id: String in THEMES:
		var pick := _button(picks, ("✓ " if id == ui_theme else "") + THEME_NAMES[id], save_theme.bind(id), false)
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_rows.add_child(_panel_label("妖精与首领战败后休养一个昼夜\n游玩 10 分钟后，便会重返原地。", 16))
	for id: String in ["cirno","rumia","aya"]:
		revivals[id]=_button(bag_rows,"",_revive.bind(id),false)
	_refresh_revival()
	_button(bag_rows,"重温序幕漫画剧情",_open_prologue,false)
	_button(bag_rows,"关闭",bag.hide,false)

func graphicsTier(tier: int) -> void:
	if is_instance_valid(quality_label) and tier in [0,1,2]:
		var scale := get_viewport().scaling_3d_scale
		if is_instance_valid(world) and world.get("_pending_render_scale") != null and float(world._pending_render_scale) > 0.0:
			scale = float(world._pending_render_scale)
		var raster := Vector2(get_window().size) * scale
		quality_label.text = "当前画质 · %s · 3D %d × %d（自动保帧）" % [VisualBudget.TIER_LABELS[tier],roundi(raster.x),roundi(raster.y)]

func _revive(id: String) -> void:
	world._command(["revive",id])

func _refresh_revival() -> void:
	for id: String in revivals:
		var button: Button=revivals[id]
		if not is_instance_valid(button): continue
		var seconds:=ceili(float(world.pack.rest_seconds.get(id,0.)))
		var who:="露米娅" if id=="rumia" else "琪露诺"
		var site: String=" · "+world.combat.rumia.whereabouts() if id=="rumia" else " · 已在雾之湖"
		if id=="aya":
			who="射命丸文"
			site=" · 已在妖怪之山北岭"
		button.disabled=seconds<=0 or indoor_mode!="outside"
		button.text=who+(" · 立即复活（%d:%02d）" % [floori(seconds/60.),seconds%60] if seconds>0 else site)

func _reset_input() -> void:
	move_finger = -1
	look_finger = -1
	pinch_finger = -1
	pinch_span = 0.
	stick.position = Vector2(18,root.size.y-182)
	move_axis = Vector2.ZERO
	_set_rise(0.0)

func _reset_panel(animate: bool = true) -> void:
	quality_label = null
	revivals.clear()
	_reset_input()
	menu_panel.hide()
	bag_drag_finger = -1
	bag_dragging = false
	if is_instance_valid(bag_scroll):
		bag_scroll.scroll_vertical = 0
	for child in bag_rows.get_children():
		bag_rows.remove_child(child)
		child.queue_free()
	if animate:
		_animate_show(bag)

func _toggle_starts() -> void:
	if bag.visible:
		bag.hide()
		return
	_reset_panel()
	bag_rows.add_child(_panel_label("选择起点", 28, true))
	bag_rows.add_child(_panel_label("露米娅　白天在湖南岸看湖，夜里在森林入口前方上空。", 16))
	for id in ["forest","lake","shrine"]:
		_button(bag_rows,REGIONS[id],_choose_start.bind(id),false)
	_button(bag_rows,"关闭",bag.hide,false)

func _choose_start(id: String) -> void:
	bag.hide()
	var config := {"device":"mobile","low":true,"scene":id,"flight_save":save_data}
	world._command(["load",JSON.stringify(config)])

var _bag_tab := "all"

func _toggle_bag() -> void:
	if bag.visible: bag.hide()
	else: _show_bag("", true)

func _show_bag(station_id: String, animate: bool = true) -> void:
	_reset_panel(animate)
	var used_slots := int(save_data.get("used",0))
	var items: Array = save_data.get("items",[])
	var cat_counts := {"all": 0, "daily": 0, "key": 0, "consumable": 0}
	var count_items := mini(items.size(), Inventory.ITEMS.size())
	for ci in count_items:
		var qty := int(items[ci])
		if qty <= 0: continue
		cat_counts["all"] += qty
		cat_counts[Inventory.category_of(ci)] += qty
	if station_id.is_empty():
		var hero := HBoxContainer.new()
		hero.add_theme_constant_override("separation", 14)
		bag_rows.add_child(hero)
		if ResourceLoader.exists("res://ui/portraits/marisa.jpg"):
			var frame := PanelContainer.new()
			var frame_style := StyleBoxFlat.new()
			frame_style.bg_color = Color("#161d2e")
			frame_style.border_color = Color("#e3c173")
			frame_style.set_border_width_all(2)
			frame_style.set_corner_radius_all(10)
			frame_style.set_content_margin_all(3)
			frame.add_theme_stylebox_override("panel", frame_style)
			var portrait := TextureRect.new()
			portrait.texture = load("res://ui/portraits/marisa.jpg")
			portrait.custom_minimum_size = Vector2(114, 152)
			portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			frame.add_child(portrait)
			hero.add_child(frame)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 4)
		info.add_child(_panel_label("雾雨魔理沙", 26, true))
		info.add_child(_panel_label("普通的魔法使 · ∞ 无限行囊（已收纳 %d 件）" % used_slots, 16))
		var spells_line := "已掌握：八卦炉"
		if world.pack.ice_unlocked: spells_line += " · 冰锥"
		if world.pack.wind_unlocked: spells_line += " · 疾风红叶刃"
		if world.pack.moon_unlocked: spells_line += " · 宵暗月光弹"
		if world.pack.rainbow_unlocked: spells_line += " · 华彩乱战"
		var spell_list := _panel_label(spells_line, 15)
		if world.pack.rainbow_unlocked: spell_list.add_theme_font_override("font", GATE_FONT)
		info.add_child(spell_list)
		var tally: Dictionary = save_data.get("wild", {})
		var defeats := int(tally.get("fairy",0)) + int(tally.get("kedama",0)) + int(tally.get("sunflower",0)) + int(tally.get("phantom",0))
		info.add_child(_panel_label("野外退治 %d · 蓝[点] %d" % [defeats, int(tally.get("points",0))], 15))
		hero.add_child(info)
	else:
		bag_rows.add_child(_panel_label("魔理莎的背包 · ∞ 无限行囊（%d 件）" % used_slots, 26, true))

	var cat_tabs := HBoxContainer.new()
	cat_tabs.add_theme_constant_override("separation", 6)
	bag_rows.add_child(cat_tabs)
	for ct in [["all", "全部"], ["daily", "日常道具"], ["key", "重要线索"], ["consumable", "消耗道具"]]:
		var cid := str(ct[0])
		var active_tab := _bag_tab == cid
		var ct_btn := _button(cat_tabs, "%s %s (%d)" % [("▸" if active_tab else ""), str(ct[1]), int(cat_counts[cid])], func():
			_bag_tab = cid
			_show_bag(station_id, false), false)
		ct_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if active_tab:
			ct_btn.modulate = Color(1.08, 1.04, 0.88, 1.0)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	bag_rows.add_child(grid)
	var cat_badges := {"daily": ["日常", Color("#6dbb8d")], "key": ["线索", Color("#eab95c")], "consumable": ["消耗", Color("#dc8fc1")]}
	var card_idx := 0
	for i in count_items:
		var amount := int(items[i])
		if amount <= 0: continue
		var cat := Inventory.category_of(i)
		if _bag_tab != "all" and cat != _bag_tab: continue
		var badge_info: Array = cat_badges[cat]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card_sb := StyleBoxFlat.new()
		card_sb.bg_color = Color("#1e342df0")
		card_sb.border_color = Color(badge_info[1], 0.52)
		card_sb.set_border_width_all(1)
		card_sb.border_width_left = 4
		card_sb.set_corner_radius_all(8)
		card_sb.set_content_margin_all(8)
		card.add_theme_stylebox_override("panel", card_sb)
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		card.add_child(row)
		row.add_child(_panel_label("[%s] %s  ×%d" % [str(badge_info[0]), Inventory.ITEMS[i], amount], 16, true))
		if indoor_mode == "outside" and (Inventory.usable(i) or world.pack.can_discard(i)):
			var act_row := HBoxContainer.new()
			act_row.add_theme_constant_override("separation", 6)
			row.add_child(act_row)
			if Inventory.usable(i):
				var verb := "投掷" if Inventory.is_attack_potion(i) else ("饮用" if (i >= 7 and i <= 9) or (i >= 17 and i <= 19) else "享用")
				var ubtn := _button(act_row, verb, _use.bind(i), false)
				ubtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if world.pack.can_discard(i):
				var dbtn := _button(act_row, "丢弃", func():
					world._command(["discard", i])
					_show_bag(station_id, false), false)
				dbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		card.modulate = Color(1, 1, 1, 0)
		var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_interval(minf(float(card_idx), 10.0) * 0.022)
		tw.tween_property(card, "modulate:a", 1.0, 0.18)
		card_idx += 1
	if world.pack.seen.has(Inventory.FEATHER) and (_bag_tab == "all" or _bag_tab == "key"):
		bag_rows.add_child(_panel_label("天狗疾风羽 · "+Inventory.FEATHER_NOTE,15))
	if grid.get_child_count() == 0:
		var empty_txt := "当前分类暂无道具。"
		if _bag_tab == "all": empty_txt = "背包是空的。低空飞进魔法森林，靠近蘑菇或开启宝箱即可收获！"
		elif _bag_tab == "key": empty_txt = "暂无重要线索。击败首领或开启大吉宝箱后将收录于此。"
		elif _bag_tab == "consumable": empty_txt = "暂无消耗道具。在火锅台或炼药台制作药水与料理吧！"
		bag_rows.add_child(_panel_label(empty_txt, 16))
	if station_id=="alchemy":
		bag_rows.add_child(_panel_label("实用魔药", 18, true))
	if not station_id.is_empty():
		for recipe: int in Inventory.RECIPES:
			if Inventory.RECIPES[recipe].station == station_id:
				var parts: PackedStringArray = []
				for part: int in Inventory.RECIPES[recipe].parts:
					parts.append("%s×%d" % [Inventory.ITEMS[part],int(Inventory.RECIPES[recipe].parts[part])])
				_button(bag_rows,"制作 %s（%s）" % [Inventory.ITEMS[recipe],"、".join(parts)],_craft.bind(recipe,station_id),false)
	var spells: bool = station_id=="alchemy" and ((not world.pack.ice_unlocked and items.size()>Inventory.CRYSTAL and int(items[Inventory.CRYSTAL])>0) or (not world.pack.moon_unlocked and items.size()>Inventory.DUSK and int(items[Inventory.DUSK])>0))
	var learn_wind: bool=station_id=="alchemy" and not world.pack.wind_unlocked and world.pack.amounts[Inventory.FEATHER]>0
	if spells or learn_wind:
		bag_rows.add_child(_panel_label("永久魔法", 18, true))
	if learn_wind:
		_button(bag_rows,"天狗疾风羽 × 1 · 炼制风符「疾风红叶刃」",_craft.bind(Inventory.WIND_RECIPE,station_id),false)
	if station_id=="alchemy" and not world.pack.ice_unlocked and items.size()>Inventory.CRYSTAL and int(items[Inventory.CRYSTAL])>0:
		_button(bag_rows,"用冰晶炼制冰锥魔法",_craft.bind(Inventory.ICE_RECIPE,station_id),false)
	if station_id=="alchemy" and not world.pack.moon_unlocked and items.size()>Inventory.DUSK and int(items[Inventory.DUSK])>0:
		_button(bag_rows,"用宵暗结晶炼制月光弹",_craft.bind(Inventory.MOON_RECIPE,station_id),false)
	_button(bag_rows,"关闭",bag.hide,false)

func _show_circle(cid: String) -> void:
	_reset_panel()
	var circles: Array = save_data.get("circles", [])
	var title := "魔法阵"
	for c in circles:
		if c is Dictionary and str(c.get("id", "")) == cid:
			title = str(c.get("name", title))
	var route_font := _route_font(_title_font())
	var heading_label := _panel_label("✦ " + title, 28, true)
	heading_label.add_theme_font_override("font", route_font)
	bag_rows.add_child(heading_label)
	var respawn_id := str(save_data.get("last_circle", ""))
	bag_rows.add_child(_panel_label("⇅ 上下滑动查看全部内容 · ①休息 ②整备 ③传送 ④炼药", 14))
	_button(bag_rows, "① 休息 · 恢复所有生命 (%d/3)" % current_hp, func(): world._command(["circle_rest", 0]); _show_circle(cid), false)
	var eq_count: int = world.pack.equipped_skill_count()
	bag_rows.add_child(_panel_label("② 整备 · 技能与符卡（已携带 %d/%d，超出需在此更换）" % [eq_count, Inventory.MAX_EQUIPPED_SKILLS], 19, true))
	var skill_grid := GridContainer.new()
	skill_grid.columns = 2
	skill_grid.add_theme_constant_override("h_separation", 8)
	skill_grid.add_theme_constant_override("v_separation", 6)
	bag_rows.add_child(skill_grid)
	var skills := [["laser", "激光魔法", true], ["spark", "恋符「极限火花」", true], ["ice", "冰锥攻击", world.pack.ice_unlocked], ["moon", "宵暗月光弹", world.pack.moon_unlocked], ["wind","疾风红叶刃",world.pack.wind_unlocked], ["rainbow","华彩乱战",world.pack.rainbow_unlocked]]
	for sk in skills:
		var sid: String = str(sk[0])
		var sname: String = "%s · %dP" % [sk[1],SkillPower.cost(sid)]
		var unlocked: bool = bool(sk[2])
		if not unlocked:
			var locked_btn := _button(skill_grid, sname + "（未领悟）", Callable(), false)
			locked_btn.disabled = true
			locked_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			var eq: bool = world.pack.is_skill_equipped(sid)
			var full := (not eq) and eq_count >= Inventory.MAX_EQUIPPED_SKILLS
			var label := ("✓ " if eq else "× ") + sname + (" [卸下]" if eq else (" [已满4/4]" if full else " [装备]"))
			var btn := _button(skill_grid, label, func(): world._command(["toggle_skill", sid]); _show_circle(cid), false)
			btn.disabled = full
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if sid=="rainbow":
			var rainbow_row := skill_grid.get_child(-1) as Button
			rainbow_row.tooltip_text = "N · 扇形七彩星弹 · %d P · 冷却 4.5 秒" % SkillPower.RAINBOW_COST
			if ui_theme == "classic":
				rainbow_row.add_theme_font_override("font", GATE_FONT)
				rainbow_row.icon = preload("res://scripts/mobile/rainbow.svg")
				rainbow_row.add_theme_constant_override("icon_max_width",30)
	bag_rows.add_child(_panel_label("③ 传送 · 前往已激活魔法阵（传送后自动设为复活点）", 19, true))
	var areas := {}
	for c in circles:
		if not (c is Dictionary): continue
		var area := str(c.get("region", "其他"))
		if not areas.has(area): areas[area] = []
		areas[area].append(c)
	for area: String in areas:
		var stops: Array = areas[area]
		var count := 0
		var rows := VBoxContainer.new()
		rows.hide()
		for c: Dictionary in stops:
			var tid := str(c.id)
			var tactive := bool(c.active)
			if tactive: count += 1
			if tid == cid: rows.show()
			var suffix := " · 当前" if tid == cid else (" · 复活点" if tid == respawn_id else "")
			var stop_title := ("✦ " if tactive else "◇ ") + str(c.short) + (suffix if tactive else "（未激活）")
			stop_title += "   X %d  Z %d" % [int(c.x), int(c.z)]
			var tbtn := _button(rows, stop_title, func(): bag.hide(); world._command(["teleport", tid]), false)
			tbtn.add_theme_font_override("font", route_font)
			tbtn.disabled = not tactive or tid == cid
		var heading := "%s　%d / %d 已激活" % [area, count, stops.size()]
		if rows.visible: heading += " · 当前区域"
		var toggle := _button(bag_rows, heading, func(): rows.visible = not rows.visible, false)
		toggle.add_theme_font_override("font", route_font)
		bag_rows.add_child(rows)
	bag_rows.add_child(_panel_label("④ 炼药 · 调制药剂与魔法", 19, true))
	_button(bag_rows, "打开炼药台配方", func(): _show_bag("alchemy"), false)
	_button(bag_rows, "关闭", bag.hide, false)

func _use(id: int) -> void:
	world._command(["use",id])
	if Inventory.is_attack_potion(id):
		bag.hide()
	else:
		_show_bag("")

func _craft(id: int,station_id: String) -> void:
	world._command(["craft",id])
	_show_bag(station_id)

func _bearing_arrow(tx: float, tz: float) -> String:
	var dx := tx - player_xz.x
	var dz := tz - player_xz.y
	var rel := fposmod(atan2(dx, -dz) + player_yaw_now + PI / 8.0, TAU)
	var arrows := ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"]
	return arrows[clampi(int(rel / (TAU / 8.0)), 0, 7)]

func _format_dist(tx: float, tz: float) -> String:
	var d := Vector2(tx - player_xz.x, tz - player_xz.y).length()
	return "%.1f km" % (d / 1000.0) if d >= 1000.0 else "%d m" % roundi(d)

func _refresh_quest_card() -> void:
	if not is_instance_valid(quest_title_label) or not is_instance_valid(quest_guide_label):
		return
	var qs_v: Variant = save_data.get("quest_state", {})
	var qs: Dictionary = qs_v if qs_v is Dictionary else {}
	var active_v: Variant = qs.get("active", {})
	var active: Dictionary = active_v if active_v is Dictionary else {}
	if active.is_empty():
		quest_title_label.text = "★ 主线 · 调查异变"
		quest_guide_label.text = "点击查看任务详情"
		return
	var done_all: bool = str(active.get("status", "")) == "completed"
	if done_all:
		quest_title_label.text = "✓ 主线 · 调查异变（已查明）"
		quest_guide_label.text = "琪露诺与露米娅线索已全部查明 · 点击查看详情"
		return
	quest_title_label.text = "★ " + str(active.get("short_title", "调查异变"))
	var tgt_v: Variant = active.get("target", [])
	var guide := str(active.get("summary", ""))
	if indoor_mode == "outside" and tgt_v is Array and tgt_v.size() >= 3:
		var tx := float(tgt_v[0])
		var tz := float(tgt_v[2])
		guide = "%s %s · %s\n%s" % [_bearing_arrow(tx, tz), str(active.get("location", "")), _format_dist(tx, tz), guide]
	quest_guide_label.text = guide

func _show_quests(filter_cat: String = "all", selected_id: String = "") -> void:
	quest_filter = filter_cat
	quest_selected = selected_id
	_reset_panel()
	var qs_v: Variant = save_data.get("quest_state", {})
	var qs: Dictionary = qs_v if qs_v is Dictionary else {}
	var all_v: Variant = qs.get("quests", [])
	var all_quests: Array = all_v if all_v is Array else []
	var tracked_id := str(qs.get("tracked", ""))
	var main_done := int(qs.get("main_done", 0))
	var main_total := int(qs.get("main_total", 2))

	bag_rows.add_child(_panel_label("★ 幻想乡任务志 · 调查异变 (%d/%d)" % [main_done, main_total], 26, true))
	bag_rows.add_child(_panel_label("⇅ 上下滑动查看 · 点击任意任务可查看详情与地点指引", 14))

	if not selected_id.is_empty():
		var found: Dictionary = {}
		for q_v: Variant in all_quests:
			if q_v is Dictionary and str(q_v.get("id", "")) == selected_id:
				found = q_v
				break
		if not found.is_empty():
			var status := str(found.get("status", "active"))
			var badge := "✓ 已完成" if status == "completed" else ("★ 追踪中" if selected_id == tracked_id else "进行中")
			bag_rows.add_child(_panel_label("%s  [%s]" % [str(found.get("chapter", "")), badge], 18, true))
			bag_rows.add_child(_panel_label(str(found.get("title", "")), 24, true))
			bag_rows.add_child(_panel_label(str(found.get("description", "")), 16))
			var tgt_v: Variant = found.get("target", [])
			var loc_line := "地点：" + str(found.get("location", ""))
			if indoor_mode == "outside" and tgt_v is Array and tgt_v.size() >= 3:
				loc_line += "（%s %s）" % [_bearing_arrow(float(tgt_v[0]), float(tgt_v[2])), _format_dist(float(tgt_v[0]), float(tgt_v[2]))]
			bag_rows.add_child(_panel_label(loc_line, 16))
			bag_rows.add_child(_panel_label("触发条件：" + str(found.get("time_hint", "")), 15))
			bag_rows.add_child(_panel_label("任务步骤：", 18, true))
			var steps_v: Variant = found.get("steps", [])
			if steps_v is Array:
				for st_v: Variant in steps_v:
					if st_v is Dictionary:
						var sdone := bool(st_v.get("done", false))
						bag_rows.add_child(_panel_label(("✓ " if sdone else "▶ ") + str(st_v.get("text", "")), 16))
			bag_rows.add_child(_panel_label("完成奖励：" + str(found.get("reward", "")), 15))
			if status != "completed":
				var tbtn := _button(bag_rows, "★ 已在追踪中" if selected_id == tracked_id else "★ 设为当前任务指引", func(): world._command(["track_quest", selected_id]); _show_quests(filter_cat, selected_id), false)
				tbtn.disabled = selected_id == tracked_id
			_button(bag_rows, "← 返回任务列表", func(): _show_quests(filter_cat, ""), false)
			_button(bag_rows, "关闭", bag.hide, false)
			return

	# Category filter tabs (ready for future main & side quests)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	bag_rows.add_child(tabs)
	for tab in [["all", "全部任务"], ["main", "主线 · 调查异变"], ["side", "支线委托"]]:
		var tid := str(tab[0])
		var tlabel := ("▸ " if filter_cat == tid else "") + str(tab[1])
		var tb := _button(tabs, tlabel, func(): _show_quests(tid, ""), false)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var shown := 0
	for q_v: Variant in all_quests:
		if not (q_v is Dictionary): continue
		var q: Dictionary = q_v
		var cat := str(q.get("category", "main"))
		if filter_cat != "all" and cat != filter_cat: continue
		shown += 1
		var qid := str(q.get("id", ""))
		var status := str(q.get("status", "active"))
		var prefix := "✓ " if status == "completed" else ("★ " if qid == tracked_id else "○ ")
		var tgt_v: Variant = q.get("target", [])
		var dtxt := ""
		if status != "completed" and tgt_v is Array and tgt_v.size() >= 3:
			dtxt = " · %s %s" % [_bearing_arrow(float(tgt_v[0]), float(tgt_v[2])), _format_dist(float(tgt_v[0]), float(tgt_v[2]))]
		var btn_text := "%s%s：%s%s\n%s" % [prefix, str(q.get("chapter", "")), str(q.get("title", "")), dtxt, str(q.get("summary", ""))]
		var qb := _button(bag_rows, btn_text, func(): _show_quests(filter_cat, qid), false)
		qb.alignment = HORIZONTAL_ALIGNMENT_LEFT

	if shown == 0:
		bag_rows.add_child(_panel_label("暂无支线委托 · 后续版本将在幻想乡各地陆续开放更多主线章节与支线任务！", 16))

	if world.pack.seen.has(Inventory.FEATHER):
		bag_rows.add_child(_panel_label("天狗疾风羽",19,true))
		bag_rows.add_child(_panel_label(Inventory.FEATHER_NOTE,16))
	# Compact wild encounter tally at the bottom
	var tally: Dictionary = save_data.get("wild", {})
	var cs: Dictionary = save_data.get("chest_stats", {})
	bag_rows.add_child(_panel_label("寻宝见闻  宝箱 %d/%d（森%d · 湖%d · 山%d · 假箱%d）" % [
		int(cs.get("opened_total", 0)), int(cs.get("total", 150)),
		int(cs.get("forest_opened", 0)), int(cs.get("lake_opened", 0)), int(cs.get("mountain_opened", 0)),
		int(cs.get("mimics_opened", 0))], 14))
	bag_rows.add_child(_panel_label("野外见闻  蓝点 %d · 妖精 %d · 毛玉 %d · 向日葵妖精 %d · 幽灵 %d" % [
		int(tally.get("points", 0)), int(tally.get("fairy", 0)), int(tally.get("kedama", 0)),
		int(tally.get("sunflower", 0)), int(tally.get("phantom", 0))], 14))
	_button(bag_rows, "关闭", bag.hide, false)

func scarletRoom(id: String) -> void:
	run_button.button_pressed = false
	run_button.visible = true
	run_button.disabled = false
	mount_button.visible = true
	jump_button.visible = true
	mount_button.disabled = false
	jump_button.disabled = false
	var indoor_mounted: bool = is_instance_valid(world.mansion_visit) and world.mansion_visit.mounted
	flightMode(indoor_mounted)
	camera_button.text = "第一人称" if is_instance_valid(world.mansion_visit) and world.mansion_visit.first_person else "第三人称"
	for button in outdoor_menu: button.disabled = true
	minimap.room = id
	place_label.add_theme_font_override("font",indoor_title)
	_refresh_stats()

func _room_radar() -> void:
	minimap.player_pos = Vector2(indoor_data.get("x",0.),indoor_data.get("z",0.))
	minimap.player_yaw = indoor_data.get("yaw",0.)
	minimap.enemies = indoor_data.get("radar",[])
	minimap_coord.text = "X %d  Z %d" % [roundi(minimap.player_pos.x),roundi(minimap.player_pos.y)]
	if minimap.visible: minimap.queue_redraw()
	_refresh_stats()

func _room_buttons() -> void:
	var fight := indoor_mode == "fight"
	var attack := fight or indoor_mode == "reading"
	var skills: Dictionary = indoor_data.get("skills",{})
	var waiting := float(indoor_data.get("skillCd",0.)) > 0. or float(indoor_data.get("prep",0.)) > 0.
	shoot_button.disabled = not attack
	autofire_button.disabled = not fight
	heal_button.disabled = not fight or current_hp >= current_max_hp or pmeter.power < SkillPower.HEAL_COST
	var actions := {"laser":laser_button,"spark":spark_button,"ice":ice_button,"moon":moon_button,"wind":wind_button,"rainbow":rainbow_button,"potion":potion_button}
	for key: String in actions:
		var button: Button = actions[key]
		button.visible = skills.get(key,false)
		var cost := 0. if key == "potion" else SkillPower.cost(key)
		button.disabled = not attack or waiting or pmeter.power < cost
		# seal.gdshader writes its own COLOR. Use the full radial shade
		# for an unavailable action; leave the live cooldown arc intact.
		if button.disabled and not waiting and key != "potion": _seal(button,1.)
	for button: Button in [shoot_button,run_button,jump_button,mount_button]:
		_seal(button,1. if button.disabled else 0.)
	var book: Dictionary = indoor_data.get("book",{})
	var learned := int(book.get("learned",0))
	book_button.visible = learned != 0 and int(book.get("selected",-1)) >= 0
	cycle_button.visible = book_button.visible
	if book_button.visible:
		var seconds := float(book.get("cd",0.))
		var cost := int(book.get("cost",SkillPower.SKILL_COST))
		var detail := "%.1f 秒" % seconds if seconds > 0. else "施放 · %d P" % cost
		book_button.text = "%s\n%s" % [book.get("label","藏书"),detail]
		book_button.disabled = not attack or seconds > 0. or pmeter.power < cost or float(indoor_data.get("prep",0.)) > 0.
		cycle_button.disabled = not fight or (learned & (learned-1)) == 0
	_layout_skill_arc()

func indoorHud(mode: String, metadata: String = "{}") -> void:
	if mode == "outside":
		interior_mode(false)
		return
	var data: Variant = JSON.parse_string(metadata)
	if not data is Dictionary: return
	indoor_mode = mode
	indoor_data = data
	var id: String = data.get("room","mansion")
	if minimap.room != id: scarletRoom(id)
	_room_radar()

func interior_mode(active: bool) -> void:
	if active:
		indoor_mode = "peace"
		scarletRoom("mansion")
		_refresh_quest_card()
		return
	if indoor_mode == "outside": return
	indoor_mode = "outside"
	indoor_data.clear()
	minimap.room = ""
	minimap.enemies = outside_radar
	place_label.add_theme_font_override("font",_title_font())
	if boss_line.has_meta("gate"): boss_line.remove_meta("gate")
	boss_line.add_theme_font_override("font",_title_font())
	boss_caption.add_theme_font_override("font",_title_font())
	lock_label.add_theme_font_override("font",_route_font(_text_font()))
	boss_strip.hide()
	position(player_xz.x,player_xz.y,player_yaw_now)
	_refresh_stats()
	for button in outdoor_menu: button.disabled = false
	camera(first_person)
	for button: Button in [shoot_button,mount_button,jump_button,autofire_button,run_button]:
		button.disabled = false
	for button: Button in [shoot_button,mount_button,jump_button,run_button,ice_button,moon_button,wind_button,rainbow_button,laser_button,spark_button]:
		_seal(button,0.)
	book_button.hide()
	cycle_button.hide()
	potion_button.hide()
	run_button.button_pressed = false
	flightMode(mounted_now)
