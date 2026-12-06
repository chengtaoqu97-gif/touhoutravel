extends Control
var fraction := 1.
var back := Color("#142737")
var fill := Color("#8ad9ed")
var tick := Color("#162838")
var glow := Color(0,0,0,0)
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),back)
	if glow.a > 0.:
		draw_rect(Rect2(0,-2,size.x*fraction,size.y+4),glow)
	draw_rect(Rect2(0,0,size.x*fraction,size.y),fill)
	for i in range(1,6):
		var x := size.x*i/6.
		draw_line(Vector2(x,0),Vector2(x,size.y),tick,2.)
