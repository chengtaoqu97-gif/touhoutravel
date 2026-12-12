extends RefCounted
## Open sprays on a spiral, plus interleaved interior fans. No closed leaf hull.
## Stretch the whole cluster in its local frame so it works for cedars and willows.
static func cluster(st: SurfaceTool, center: Vector3, radius: Vector3, low: Color,
		high: Color, phase: float, count: int, tile_override: int = -1) -> void:
	var inner := maxi(2,count>>2)
	var outer := count-inner
	for i in count:
		var a := phase + i*2.399963
		var core := i>=outer
		var y := (.93 - 1.8*(i+.5)/outer) if not core else .46*sin(a*1.62)
		var r := sqrt(1.-y*y)
		var n := Vector3(cos(a)*r,y,sin(a)*r)
		# Splay the twigs out of each fork. Tangential layers alone would
		# enclose a ball. Drooping, diagonal and upright tips break that outline.
		var l := n.cross(Vector3.UP).normalized()
		var u := l.cross(n)
		var normal := (n+Vector3.UP*.34).normalized()
		var span := (.62 if count>14 else (.73 if count>8 else .96))*(1.+.15*cos(a*1.7))
		var reach := .68+.12*sin(a*2.71)
		var tilt := .61+.53*sin(a*2.73)
		var origin := center+radius*n*reach
		var side := l.rotated(n,.84*sin(a*1.62)+.23)
		var top := radius*(n*cos(tilt)+side.cross(n)*sin(tilt))*span
		var right := radius*side*span
		if core:
			origin=center+radius*n*.12
			top=radius*u*span*1.35
			right=radius*l*span*1.30
		var tile := tile_override if tile_override>=0 else (i+int(absf(phase)*5.))%4
		var uv := Vector2(tile%2,tile>>1)*.5
		var tone := clampf(.52+.41*y+.17*cos(a*2.83)-(.14 if core else 0.),.13,1.)
		var tint := low.lerp(high,tone)
		if not core and i%4==1:
			# Loose pendant shoots catch amber light on the underside.
			origin+=radius*n*.097
			top.y-=radius.y*.29
			right*=.81
		# Separate normals at either tip carry the shape of the whole spray,
		# instead of lighting it as a flat rectangle.
		for j: int in [0,1,2,0,2,3]:
			var x := 1. if j==1 or j==2 else -1.
			var h := 1. if j>=2 else -1.
			var tip := .5+.5*h
			st.set_color(tint.darkened(.14*(1.-tip)))
			st.set_normal((normal+.45*(l*x+u*h)).normalized())
			st.set_uv(uv+Vector2(.25+.248*x,.25-.248*h))
			st.set_uv2(Vector2(1.,tip))
			st.add_vertex(origin+right*x+top*h+radius*u*(.12*x*h))
