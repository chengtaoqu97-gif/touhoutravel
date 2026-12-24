extends RefCounted
## Presentation only. Never moves the registered touch area to animate an icon.
const ATLAS := preload("res://ui/orbit.png")
const SEAL := preload("res://ui/orbit_seal.gdshader")
const KEYS := ["journal","bag","menu","map","back","clock",
	"shot","laser","spark","ice","moon","wind",
	"rainbow","jump","run","up","down","boost",
	"broom","seat","heal","auto","quest","fold",
	"camera","photo","settings","help","expand","stick"]
const TINT := {"stg":"#ffe099","wa":"#ffb19c","note":"#fff0c8","classic":"#b5fae1"}

const SPELLS := ["laser","spark","ice","moon","wind","rainbow"]
const QUEST_SCROLL := preload("res://ui/quest_scroll.svg")

static func texture(key: String, theme := "stg") -> Texture2D:
	if key == "lock": return preload("res://ui/lock.svg")
	if key in ["quest","journal"]:
		return QUEST_SCROLL
	# Keep the 0.41 artwork in its own texture, including the vertical paper seals.
	if key == "shot" or key in SPELLS:
		if theme != "classic":
			return load("res://ui/themes/%s/%s.png" % [theme,key])
		if key == "wind": return preload("res://scripts/mobile/wind.svg")
		if key == "rainbow": return preload("res://scripts/mobile/rainbow.svg")
		return load("res://ui/grimoire/%s.png" % key)
	var index := KEYS.find(key)
	assert(index >= 0, "Missing HUD icon " + key)
	var tile := AtlasTexture.new()
	tile.atlas = ATLAS
	tile.region = Rect2((index%6)*144, floori(index/6.)*144, 144, 144)
	tile.filter_clip = true
	return tile

static func ink(label: Label, px: int, tint := Color.WHITE) -> void:
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_color_override("font_shadow_color", Color("#081327dd"))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_constant_override("shadow_outline_size", 3)
	label.add_theme_color_override("font_outline_color", Color("#10182c99"))
	label.add_theme_constant_override("outline_size", 3)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE

static func emblem(button: Button, key: String, inset: float, theme: String) -> void:
	var art := TextureRect.new()
	art.name = "Art"
	art.texture = texture(key,theme)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,roundi(inset))
	if key in SPELLS:
		var seal := ShaderMaterial.new()
		seal.shader = SEAL
		seal.set_shader_parameter("paper",theme=="wa")
		art.material = seal
		button.set_meta("seal",seal)
	var pulse := Pulse.new()
	pulse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(pulse)
	pulse.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.button_down.connect(pulse.press.bind(art,true))
	button.button_up.connect(pulse.press.bind(art,false))
	button.visibility_changed.connect(func():
		if button.is_visible_in_tree(): pulse.arrive(art))

class Pulse extends Control:
	var tween: Tween
	var wave := 1.
	func _start(art: Control) -> void:
		if tween: tween.kill()
		art.pivot_offset = art.size*.5
		tween = create_tween().set_parallel().set_ease(Tween.EASE_OUT)
		wave = 1.
		queue_redraw()

	func arrive(art: Control) -> void:
		_start(art)
		art.scale = Vector2.ONE*.68
		tween.tween_property(art,"scale",Vector2.ONE,.31).set_trans(Tween.TRANS_BACK)

	func press(art: Control, down: bool) -> void:
		_start(art)
		if down:
			tween.tween_property(art,"scale",Vector2.ONE*.82,.08).set_trans(Tween.TRANS_QUAD)
		else:
			tween.tween_property(art,"scale",Vector2.ONE,.26).set_trans(Tween.TRANS_BACK)
			tween.tween_method(func(t: float): wave = t; queue_redraw(),0.,1.,.33)

	func _draw() -> void:
		if wave >= 1.: return
		var r := minf(size.x,size.y)*(.34+.34*wave)
		var col := Color(1.,.89,.63,.93*(1.-wave))
		draw_arc(size*.5,r,0.,TAU,48,col,2.,true)
		for i in 4:
			var dir := Vector2.from_angle(.5 + i*PI*.5 + wave*.36)
			draw_line(size*.5+dir*(r+2.),size*.5+dir*(r+10.),col,2.,true)

class Bar extends Control:
	var shown := 1.
	var target := 1.
	func update_to(fraction: float) -> void:
		target = clampf(fraction,0.,1.)
		set_process(true)
	func _ready() -> void:
		set_process(false)
	func _process(dt: float) -> void:
		shown = lerpf(shown,target,1.-exp(-17.*dt))
		if absf(shown-target)<.001:
			shown = target
			set_process(false)
		queue_redraw()
	func paint(col: Color, thickness: float) -> void:
		var mid := size.y*.5
		var from := Vector2(0,mid)
		var to := Vector2(size.x,mid)
		draw_line(from,to,Color("#111e32be"),thickness+3.,true)
		draw_line(from,to,Color("#c5daf336"),thickness,true)
		if shown>0.:
			draw_line(from,to*Vector2(shown,1.),col,thickness,true)
			var end := Vector2(size.x*shown,mid)
			draw_line(end-Vector2(1.,thickness*.5),end+Vector2(-1.,thickness*.5),Color("#ffffe2"),2.,true)

class Knob extends TextureRect:
	func _draw() -> void:
		draw_circle(Vector2(31,31),24,Color("#ffffff38"),true,-1.,true)
		draw_circle(Vector2(31,31),18,Color("#fffef4ef"),true,-1.,true)
