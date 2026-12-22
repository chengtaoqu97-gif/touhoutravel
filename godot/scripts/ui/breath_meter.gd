extends Control
## Kept on the game canvas so the same instrument works in WebGL and native.
const FONT := preload("res://scripts/ui/JourneyUI.otf")
var fill := 1.
var depth := 0.
var hint := ""
var riding := false

func setup(world: Node) -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 8
	world.add_child(canvas)
	canvas.add_child(self)
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func update_meter(state: RefCounted, touch: bool, mounted := false) -> void:
	visible = state.active
	if not visible: return
	var percent := roundf(100.*state.oxygen/state.CAPACITY)*.01
	var metres := snappedf(state.depth,.1)
	var label := "+  上浮     -  下降" if touch else "空格  上浮     Shift  下降"
	if mounted and not touch: label = "空格  上浮     Q  下降"
	if state.recovering: label = "自动上浮" if state.submerged else "恢复中"
	if label != hint or percent != fill or metres != depth or riding != mounted:
		riding = mounted
		fill = percent
		depth = metres
		hint = label
		queue_redraw()

func _draw() -> void:
	var k := clampf(size.y / 660., .76, 1.7)
	k = minf(k, size.x / 440.)
	# Keep clear of the mounted boost button and the broom tail.
	var y := size.y*(.22 if riding else .83)
	draw_set_transform(Vector2(size.x*.5,y),0.,Vector2.ONE*k)
	var ice := Color("#97f6ff") if fill>.25 else Color("#ff9c62")
	var panel := PackedVector2Array([Vector2(-139,-24),Vector2(139,-24),Vector2(131,12),Vector2(-131,12)])
	draw_colored_polygon(panel,Color("#071924d9"))
	draw_line(panel[0],panel[1],Color("#92dbe999"),1.)
	draw_arc(Vector2(-119,-6),6.,0.,TAU,22,ice,1.6,true)
	draw_circle(Vector2(-113,-15),2.6,ice)
	draw_string(FONT,Vector2(-104,-1),"O2",HORIZONTAL_ALIGNMENT_LEFT,-1,15,ice)
	draw_rect(Rect2(-78,-10,127,7),Color("#345265"))
	draw_rect(Rect2(-78,-10,127.*fill,7),ice)
	for i in range(1,5):
		draw_line(Vector2(-78+25.4*i,-10),Vector2(-78+25.4*i,-3),Color("#1e3843"),1.2)
	draw_string(FONT,Vector2(54,-1),"%d%%" % roundi(fill*100.),HORIZONTAL_ALIGNMENT_LEFT,-1,14,ice)
	draw_string(FONT,Vector2(88,-1),"%.1fm" % depth,HORIZONTAL_ALIGNMENT_RIGHT,41,13,Color.WHITE)
	draw_rect(Rect2(-92,12,184,24),Color("#081924b9"))
	draw_string(FONT,Vector2(-92,29),hint,HORIZONTAL_ALIGNMENT_CENTER,184,14,ice)
