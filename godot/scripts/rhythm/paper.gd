extends RefCounted
## Low-poly folded paper. Bake facet shading once and batch each moving part
## into one surface. No external models or light/shadow passes.
var surface := SurfaceTool.new()

func _init() -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

func finish() -> ArrayMesh:
	var mesh := surface.commit()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.disable_fog = true
	mesh.surface_set_material(0, mat)
	return mesh

func tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	var shade := .74 + .26 * n.dot(Vector3(-.55, .62, .55))
	surface.set_color(Color(color.r * shade, color.g * shade, color.b * shade))
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)

# Tapered cross sections along the local Y axis. Four sides make a box.
func fold(p: Vector3, bottom: Vector2, top: Vector2, h: float, color: Color, sides := 12, lean := Vector2.ZERO) -> void:
	var low := p - Vector3.UP * h * .5
	var high := low + Vector3(lean.x, h, lean.y)
	for i in sides:
		var u := Vector2.from_angle((i + .5) * TAU / sides)
		var v := Vector2.from_angle((i + 1.5) * TAU / sides)
		var a := low + Vector3(u.x * bottom.x, 0., u.y * bottom.y)
		var b := low + Vector3(v.x * bottom.x, 0., v.y * bottom.y)
		var c := high + Vector3(v.x * top.x, 0., v.y * top.y)
		var d := high + Vector3(u.x * top.x, 0., u.y * top.y)
		tri(a, d, b, color)
		tri(b, d, c, color)
		tri(a, b, low, color)
		tri(c, d, high, color)

func box(p: Vector3, size: Vector3, color: Color) -> void:
	var radius := Vector2(size.x, size.z) * .707107
	fold(p, radius, radius, size.y, color, 4)

func gem(p: Vector3, r: Vector3, color: Color) -> void:
	var radius := Vector2(r.x, r.z)
	fold(p - Vector3.UP * r.y * .5, radius * .28, radius, r.y, color)
	fold(p + Vector3.UP * r.y * .5, radius, radius * .46, r.y, color)

const HAIR := Color("342341")
const INK := Color("181328")
const GOLD := Color("ffcb65")
const RED := Color("dc2c51")
const WHITE := Color("fff7ec")
const SKIN := Color("ffdec4")

func maiden() -> ArrayMesh:
	# A bell keeper with a crescent crown, high bun and pleated hakama.
	gem(Vector3(0,.82,-.24), Vector3(.66,.65,.51), HAIR)
	gem(Vector3(0,1.42,-.22), Vector3(.37,.37,.31), HAIR)
	fold(Vector3(0,1.26,-.22), Vector2(.42,.39),Vector2(.37,.35),.10,GOLD)
	fold(Vector3(0,.77,.13), Vector2(.47,.39),Vector2(.58,.42),.63,SKIN)
	fold(Vector3(0,.385,.13), Vector2(.24,.23),Vector2(.47,.39),.16,SKIN)
	fold(Vector3(0,1.18,.06), Vector2(.626,.56),Vector2(.38,.41),.45,HAIR)
	for side: int in [-1, 1]:
		var s := float(side)
		fold(Vector3(s*.56,.36,.15), Vector2(.067,.10),Vector2(.15,.23),1.27,HAIR,8,Vector2(-s*.04,0.))
		tri(Vector3(s*.51,.77,.56),Vector3(s*.05,1.04,.63),Vector3(s*.57,1.18,.45),HAIR)
		fold(Vector3(s*.215,.68,.526),Vector2(.05,.033),Vector2(.073,.033),.18, INK,8)
		box(Vector3(s*.221,.77,.54),Vector3(.17,.032,.03),INK)
		gem(Vector3(s*.194,.726,.56),Vector3(.021,.022,.015),WHITE)
		gem(Vector3(s*.31,.556,.478),Vector3(.091,.027,.02),Color("ff9596"))
		tri(Vector3(s*.24,.974,.59),Vector3(s*.103,.833,.60),Vector3(s*.014,1.09,.612),HAIR)
		tri(Vector3(s*.48,1.16,.52),Vector3(s*.35,1.05,.55),Vector3(s*.25,1.15,.577),Color("77416a"))
		gem(Vector3(s*.626,.87,.41),Vector3(.092,.12,.08),GOLD)
		box(Vector3(s*.626,.6,.41),Vector3(.033,.39,.036),RED)
		gem(Vector3(s*.626,.41,.41),Vector3(.054,.097,.05),GOLD)
		tri(Vector3(0,1.09,.635),Vector3(s*.45,1.43,.44),Vector3(s*.32,1.12,.54),GOLD)
		# Two folded trailing sashes and the inner tabi.
		tri(Vector3(s*.25,-.16,-.1),Vector3(s*1.48,-1.12,-.28),Vector3(s*.96,-1.13,-.04),RED)
		box(Vector3(s*.235,-1.47,.05),Vector3(.20,.41,.27),WHITE)
		box(Vector3(s*.235,-1.67,.115),Vector3(.25,.10,.41),INK)
	gem(Vector3(0,1.15,.62),Vector3(.085,.17,.061),RED)
	box(Vector3(0,.486,.53),Vector3(.075,.019,.02),RED)
	fold(Vector3(0,.015,0),Vector2(.31,.24),Vector2(.42,.28),.63,WHITE)
	fold(Vector3(0,-.8,0),Vector2(.99,.74),Vector2(.31,.25),1.02,RED,16)
	fold(Vector3(0,-1.34,0),Vector2(1.03,.82),Vector2(.99,.77),.08,WHITE,16)
	fold(Vector3(0,-1.20,0),Vector2(.976,.746),Vector2(.955,.733),.044,GOLD,16)
	fold(Vector3(0,-.225,0),Vector2(.39,.32),Vector2(.37,.31),.21,INK)
	fold(Vector3(0,-.225,0),Vector2(.394,.329),Vector2(.39,.32),.036,GOLD)
	tri(Vector3(-.27,.31,.25),Vector3(.28,.31,.25),Vector3(.0,-.09,.32),RED)
	for i in 7:
		var a := -.96 + .32*i
		tri(Vector3(.34*sin(a),-.32,.29*cos(a)),Vector3(.96*sin(a),-1.144,.75*cos(a)),Vector3(.96*sin(a+.095),-1.144,.75*cos(a+.095)), Color("ff5075"))
	gem(Vector3(0,-.22,.32),Vector3(.1,.12,.06),GOLD)
	return finish()

func sleeve(side: float) -> ArrayMesh:
	fold(Vector3(side*.86,-.33,0),Vector2(.55,.45),Vector2(.31,.28),.97,WHITE,8,Vector2(-side*.28,0.))
	fold(Vector3(side*.86,-.82,0),Vector2(.59,.48),Vector2(.55,.45),.10,RED,8)
	fold(Vector3(side*.84,-.68,0),Vector2(.57,.48),Vector2(.57,.48),.032,RED,8)
	box(Vector3(.31*side,.0,.0),Vector3(.67,.22,.33),WHITE)
	gem(Vector3(1.11*side,.03,0),Vector3(.16,.15,.14),SKIN)
	if side > 0.:
		box(Vector3(1.20,.35,.08),Vector3(.058,1.53,.06),GOLD)
		for j in 3:
			var x := 1.20 + (j-1)*.243
			var y := 1.14 - absf(j-1)*.20
			gem(Vector3(x,y,.10),Vector3(.132,.161,.132),GOLD)
			box(Vector3(x,y-.07,.225),Vector3(.17,.028,.025),INK)
			box(Vector3(x,y-.27,.08),Vector3(.054,.30,.055),RED)
	return finish()

func swallow() -> ArrayMesh:
	for side: int in [-1, 1]:
		var tip := Vector3(side*.91,.38,-.16)
		var tail := Vector3(side*.33,-.53,.07)
		tri(Vector3.ZERO,tip,tail,Color("3bcddd"))
		tri(Vector3(0,.38,.04),tip,Vector3(.21*side,-.13,.21),WHITE)
		tri(Vector3.ZERO,tail,Vector3(0,-.13,.29),GOLD)
	return finish()

func gates() -> ArrayMesh:
	for k in 5:
		var z := -29. - k * 10.
		var width := 31. + k * 1.45
		var top := 18.5 + k * .5
		var lacquer := Color("a84152").darkened(k * .13)
		for s: int in [-1,1]:
			box(Vector3(width*s,-16.,z),Vector3(1.48,69.+k,1.36),lacquer)
			box(Vector3(width*s,top-.86,z),Vector3(1.08,.32,1.04),INK)
			box(Vector3((width-1.6)*s,top-1.5,z),Vector3(.06,3.,.06),INK)
			var lamp := Vector3((width-1.6)*s,top-3.,z)
			fold(lamp,Vector2(.58,.58),Vector2(.58,.58),1.23,Color("ff8850"),8)
			for j: int in [-1,1]:
				box(lamp+Vector3.UP*.66*j,Vector3(.86,.14,.93),INK)
			box(lamp+Vector3.FORWARD*(-.56),Vector3(.20,.93,.12),Color("fff794"))
		box(Vector3(0,top,z),Vector3(width*2.+9.,1.4,1.45),lacquer)
		box(Vector3(0,top+.99,z),Vector3(width*2.+11.,.69,2.52),INK)
		box(Vector3(0,top-1.93,z),Vector3(width*2.+5.,.66,1.22),lacquer)
		box(Vector3(0,top-1.,z),Vector3(1.62,2.,.95),INK)
		box(Vector3(0,top-1.,z+.49),Vector3(.9,1.43,.16),GOLD)
	return finish()
