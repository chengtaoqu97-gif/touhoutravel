extends Control
## One local illustration at a time, released before the first 3D frame on recovery.
const UI := preload("res://scripts/ui/journey_style.gd")
const NOTES := [
	["prologue/p6.jpg","乘风而行","骑扫帚时切换横坐，可以放慢飞行速度，欣赏沿途的风景。"],
	["portraits/cirno/serious_full.jpg","破冰之法","被琪露诺冻住时，连续点按挣脱，尽快恢复行动。"],
	["portraits/aya/serious_full.jpg","擦弹的时机","让弹幕掠过淡蓝色的擦弹范围，避开中心判定点，就能回复 P 点。"],
	["portraits/rumia/serious_full.jpg","夜间索敌","在自动射击旁开启自动锁定。多个目标在视野内时，点按切换即可换敌。"]
]
var canvas := Control.new()
var picture := TextureRect.new()
var fill := ColorRect.new()

func setup(status: Label, recovery: bool) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var voyage := get_node("/root/Voyage")
	var index: int = voyage.note_index
	voyage.note_index = (index+1)%NOTES.size()
	var note: Array = NOTES[index]
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(picture)
	picture.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if not recovery:
		picture.texture = load("res://ui/"+note[0])
	var shade := TextureRect.new()
	var grad := GradientTexture2D.new()
	grad.fill_from = Vector2(.5,.32)
	grad.fill_to = Vector2(.5,1.)
	grad.gradient = Gradient.new()
	grad.gradient.colors = PackedColorArray([Color("#0a162200"),Color("#04101dfd")])
	shade.texture = grad
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(canvas)
	var col := UI.column(canvas,3)
	col.name = "Tip"
	UI.label(col,"T R A V E L    /    0%d" % (index+1),14,UI.GOLD)
	UI.label(col,note[1],38,UI.CREAM,true)
	UI.label(col,note[2],16)
	status.reparent(canvas,false)
	status.name = "Status"
	status.add_theme_font_override("font",UI.FONT)
	status.add_theme_font_size_override("font_size",14)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.mouse_filter = MOUSE_FILTER_IGNORE
	var track := ColorRect.new()
	track.name = "Track"
	track.color = Color("#ffffff42")
	canvas.add_child(track)
	fill.color = UI.GOLD
	track.add_child(fill)
	resized.connect(_layout)
	_layout()
	if voyage.enabled("motion") and not recovery:
		modulate = Color.BLACK
		create_tween().tween_property(self,"modulate",Color.WHITE,.38)
		picture.pivot_offset = size*.5
		create_tween().tween_property(picture,"scale",Vector2.ONE*1.06,10.)

func _layout() -> void:
	UI.fit(canvas,size)
	var w := canvas.size.x*.88
	var pos := Vector2(canvas.size.x*.06,canvas.size.y-36.)
	canvas.get_node("Tip").position = pos - Vector2(0,145)
	canvas.get_node("Status").position = pos - Vector2(0,31)
	canvas.get_node("Status").size = Vector2(w,24)
	canvas.get_node("Track").position = pos
	canvas.get_node("Track").size = Vector2(w,3)

func advance(progress: float) -> void:
	fill.anchor_right = maxf(fill.anchor_right,progress)
	fill.anchor_bottom = 1.

func release_picture() -> void:
	picture.texture = null
