extends Control
var fraction := 1.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#142737"))
	draw_rect(Rect2(0,0,size.x*fraction,size.y),Color("#8ad9ed"))
	for i in range(1,6):
		var x := size.x*i/6.
		draw_line(Vector2(x,0),Vector2(x,size.y),Color("#162838"),2.)
