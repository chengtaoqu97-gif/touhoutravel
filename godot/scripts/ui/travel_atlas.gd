extends Control
## North-up atlas. Everything except the HUD is projected from world (x,z) in metres.
signal closed
const Geo = preload("res://scripts/env/landscape.gd")
const Relief = preload("res://ui/atlas_minimap.webp")
const Ink = preload("res://scripts/ui/Atlas.otf")
const SEA := Color("#0b242ef2")
const PAPER := Color("#fff7d9")
const BRASS := Color("#ffda91")
const JADE := Color("#75ffe3")
const REGIONS := {
	"妖怪之山": Vector2(-5120,-4080), "红魔馆": Geo.Scarlet.ORIGIN,
	"人间之里": Geo.VILLAGE, "命莲寺": Geo.Moon.TEMPLE,
	"迷途竹林": Geo.Moon.BAMBOO, "永远亭": Geo.Moon.ESTATE, "魔法森林": Geo.FOREST, "太阳花田": Geo.Moon.SUN,
	"雾之湖": Vector2(-80,-472), "博丽神社": Geo.SHRINE,
}
const LANE := [Vector2(0,98),Vector2(0,296),Vector2(0,406),Vector2(0,422)]
var center := Vector2(-2200,-465)
var zoom := .825
var player: Vector2
var yaw: float
var circles: Array
var trail := PackedVector2Array()
var temple_road:=PackedVector2Array()
var bamboo_path:=PackedVector2Array()
var flower_path:=PackedVector2Array()
var bamboo_edge:=PackedVector2Array()
var fingers := {}
var pressed := ""
var start: Vector2
var selected := ""
var hits := {}
var moved := false
var old_mode: Input.MouseMode
var soft := StyleBoxFlat.new()
var edge := StyleBoxFlat.new()

func setup(world: Node) -> void:
	player = Vector2(world.pilot.position.x,world.pilot.position.z)
	yaw = world.pilot.yaw
	circles = world.shrines.metadata_list()
	for pt in world.geo.data.line:
		trail.append(Vector2(pt[0],pt[1]))
	for i in 64:
		var a:=TAU*i/64.
		bamboo_edge.append(Geo.Moon.outside(Vector2(35.,350.)+Vector2(525.*cos(a),745.*sin(a))))
	for i in 34:
		var z:=-1004.-i*10.
		temple_road.append(Vector2(Geo.Moon.temple_x(z),z))
	temple_road.append(Geo.Moon.TEMPLE+Vector2(0,6))
	for i in Geo.Moon.SUN_PATH.size():
		flower_path.append(Geo.Moon.SUN+Vector2(Geo.Moon.SUN_PATH[i],i*6-144))
	for i in range(27,1803,5):
		bamboo_path.append(Geo.Moon.outside(Vector2(Geo.Moon.forest_x(i),i)))
	if absf(player.x-center.x)>4750. or absf(player.y-center.y)>2850.:
		center = player

func _ready() -> void:
	add_to_group("travel_atlas")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	clip_contents = true
	old_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	soft.bg_color = SEA
	soft.set_corner_radius_all(20)
	soft.set_border_width_all(1)
	soft.border_color = Color("#ffde9988")
	edge.bg_color = Color.TRANSPARENT
	edge.set_corner_radius_all(5)
	edge.set_border_width_all(1)
	edge.border_color = Color("#ffdc9570")
	modulate.a = 0.
	create_tween().tween_property(self,"modulate:a",1.,.16)
	resized.connect(_resize)

func _exit_tree() -> void:
	Input.mouse_mode = old_mode

func _resize() -> void:
	fingers.clear()
	_limit()
	queue_redraw()

func unit() -> float:
	return maxf(.001,minf(size.x/12000.,size.y/10000.)*1.38*zoom)

func project(p: Vector2) -> Vector2:
	return size*.5+(p-center)*unit()

func at(p: Vector2) -> Vector2:
	return center+(p-size*.5)/unit()

func _limit() -> void:
	# Leave space to bring boundary locations out from behind the controls.
	var margin := ((size*.5-Vector2(110,90))/unit()).clamp(Vector2.ZERO,(Geo.MAX_BOUND-Geo.MIN_BOUND)*.5)
	center = center.clamp(Geo.MIN_BOUND+margin,Geo.MAX_BOUND-margin)

func scale_at(factor: float, anchor: Vector2, target: Vector2) -> void:
	var fixed := at(anchor)
	zoom = clampf(zoom*factor,1./1.38,70.)
	center = fixed-(target-size*.5)/unit()
	_limit()
	queue_redraw()

func _label(t: String, p: Vector2, px: int, color := PAPER, outline := 0) -> void:
	var pos := (p+Vector2(-Ink.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5,(Ink.get_ascent(px)-Ink.get_descent(px))*.5)).round()
	if outline:
		draw_string_outline(Ink,pos,t,HORIZONTAL_ALIGNMENT_LEFT,-1,px,outline,SEA)
	draw_string(Ink,pos,t,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _diamond(p: Vector2, r: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r]),c)

func _button(id: String, p: Vector2, w: float, symbol: String) -> void:
	var box := Rect2(p-Vector2(w/2.,21),Vector2(w,42))
	hits[id] = box.grow(3)
	draw_style_box(soft,box)
	if id == "close":
		for sign_x in [-1.,1.]:
			var v := Vector2(sign_x*7,7)
			draw_line(p-v,p+v,PAPER,2.2,true)
	elif id == "+" or id == "-":
		draw_line(p-Vector2(8,0),p+Vector2(8,0),BRASS,2.,true)
		if id=="+": draw_line(p-Vector2(0,8),p+Vector2(0,8),BRASS,2.,true)
	else:
		_label(symbol,p,17,BRASS)

func _town() -> void:
	var p := project(Geo.VILLAGE)
	var u := unit()
	if u < .22 or not Rect2(Vector2.ZERO,size).grow(440*u).has_point(p): return
	draw_set_transform(p,0.,Vector2.ONE*u)
	var tint := Color("#ffde9ea1")
	var half := Vector2(Geo.Village.HALF_WIDTH,Geo.Village.HALF_DEPTH)
	var cut := Geo.Village.CUT
	var border := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		var x := corner*(half-Vector2(cut,0))
		var z := corner*(half-Vector2(0,cut))
		border.append(z if corner.x==corner.y else x)
		border.append(x if corner.x==corner.y else z)
	draw_colored_polygon(border,Color("#172e35cb"))
	border.append(border[0])
	draw_polyline(border,tint,1.5/u,true)
	for z in [-60.,4.,24.,60.]:
		draw_line(Vector2(-78,z),Vector2(78,z),tint,5.)
	for x in [-78.,78.]:
		draw_line(Vector2(x,-78),Vector2(x,80),tint,5.)
	draw_line(Vector2(0,43),Vector2(0,99),tint,6.)
	draw_rect(Geo.Village.CHANNEL,Color("#5bbcc9"))
	draw_rect(Rect2(19.2,-33.5,8.6,8.6),Color("#4ba8b0"))
	draw_rect(Rect2(13.9,9.8,11.9,5.6),Color("#b88d5c"))
	for x: float in Geo.Village.CROSSINGS:
		draw_line(Vector2(x,8), Vector2(x,20),BRASS,4.)
	for h: Array in Geo.Village.Blocks.HOUSES:
		var d := Vector2(h[2],h[3])
		draw_rect(Rect2(Vector2(h[0],h[1])-d*.5,d),Color("#d9b886"))
	draw_rect(Rect2(-27.3,-29.2,5.2,11.4),Color("#c9a574"))
	draw_rect(Rect2(80.1,19.4,2.8,2.8),Color("#d96a4e"))
	draw_rect(Rect2(-121.3,25.4,13.4,11.2),Color("#bfa275"))
	draw_polyline(PackedVector2Array(LANE),BRASS,4.,true)
	draw_polyline(PackedVector2Array(Geo.Village.NE_PATH),BRASS,3.,true)
	draw_set_transform(Vector2.ZERO)

func _precincts() -> void:
	var u:=unit()
	draw_set_transform(project(Vector2.ZERO),0.,Vector2.ONE*u)
	if bamboo_edge.size()>=3:
		draw_colored_polygon(bamboo_edge,Color("#174a3c9b"))
		draw_polyline(bamboo_edge,Color("#91dba397"),1.0/u,true)
	draw_circle(Geo.Moon.SUN,126.,Color("#e8b229a8"))
	draw_arc(Geo.Moon.SUN,126.,0.,TAU,48,BRASS,1./u,true)
	for path:PackedVector2Array in [temple_road,bamboo_path,flower_path]:
		if path.size()<2: continue
		draw_polyline(path,Color("#1a282ccb"),3.2/u,true)
		draw_polyline(path,Color("#f0daa7"),1.52/u,true)
	if zoom>=6.:
		draw_set_transform(project(Geo.Moon.SUN),0.,Vector2.ONE*u)
		draw_rect(Rect2(-17,-9,10,8),Color("#6c2925"))
		draw_rect(Rect2(-17,-9,10,8),BRASS,false,1./u)
		draw_rect(Rect2(5,-35,5,9),Color("#255449"))
		draw_set_transform(project(Geo.Moon.TEMPLE),0.,Vector2.ONE*u)
		draw_rect(Rect2(-30,-18,60,52),Color("#372921ab"))
		draw_rect(Rect2(-30,-18,60,52),BRASS,false,1./u)
		for rect:Rect2 in [Rect2(-12,-14,24,17),Rect2(-8,30,16,8),Rect2(-25,4,8,8),Rect2(35,35,7,29)]:
			draw_rect(rect,Color("#e9b996"))
		draw_set_transform(project(Geo.Moon.ESTATE),-Geo.Moon.ROTATION,Vector2.ONE*u)
		draw_rect(Rect2(-21,-23,43,50),Color("#132418cf"))
		draw_rect(Rect2(-21,-23,43,50),BRASS,false,1./u)
		draw_circle(Vector2(-2.,12.),10.,Color("#56adc2"))
		for rect:Rect2 in [Rect2(-10,-10,20,10),Rect2(10,-22,2,46),Rect2(-20,-1,8,12),Rect2(12,6,8,12),Rect2(12,-22,8,12)]:
			draw_rect(rect,Color("#e9b996"))
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	hits.clear()
	var frame := Rect2(Vector2.ZERO,size)
	draw_rect(frame,Color("#102c35"))
	var area := Rect2(project(Geo.MIN_BOUND),(Geo.MAX_BOUND-Geo.MIN_BOUND)*unit())
	draw_texture_rect(Relief,area,false,Color("#daecde"))
	draw_rect(area,Color("#06394130"))
	var grid := 1000. if zoom<2.7 else (250. if zoom<12. else 50.)
	var a := at(Vector2.ZERO).max(Geo.MIN_BOUND)
	var b := at(size).min(Geo.MAX_BOUND)
	var ink := Color("#ffead821")
	for i in range(ceili(a.x/grid),ceili(b.x/grid)):
		draw_line(project(Vector2(i*grid,a.y)),project(Vector2(i*grid,b.y)),ink)
	for i in range(ceili(a.y/grid),ceili(b.y/grid)):
		draw_line(project(Vector2(a.x,i*grid)),project(Vector2(b.x,i*grid)),ink)
	_precincts()
	_town()
	draw_set_transform(project(Vector2.ZERO),0.,Vector2.ONE*unit())
	draw_polyline(trail,Color("#362e2699"),4./unit(),true)
	draw_polyline(trail,BRASS,1.9/unit(),true)
	draw_set_transform(Vector2.ZERO)
	var active := 0
	var occupied: Array[Rect2] = []
	var here := project(player)
	occupied.append(Rect2(here-Vector2(17,17),Vector2(34,34)))
	for c: Dictionary in circles:
		if c.active: active+=1
		if zoom<1.6: continue
		var p := project(Vector2(c.x,c.z))
		if not frame.grow(12).has_point(p): continue
		var tone := JADE if c.active else PAPER
		_diamond(p,11,SEA)
		_diamond(p,8,tone)
		_diamond(p,5,SEA)
		if c.active: _diamond(p,3,JADE)
		hits[c.id] = Rect2(p-Vector2(15,15),Vector2(30,30))
		if zoom>=6. and selected!=c.id:
			var w := Ink.get_string_size(c.short,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+10.
			var r := Rect2(p+Vector2(-.5*w,12),Vector2(w,22))
			if not occupied.any(func(o): return o.intersects(r)):
				occupied.append(r)
				_label(c.short,r.get_center(),15,PAPER,5)
	if zoom>=20.:
		for site in [["柳桥",3.84,14.08],["铃奈庵",0,-5],["鲵吞亭",13,35],["稗田邸",17,-44],["寺子屋",-12,-30]]:
			var point := project(Geo.VILLAGE+Vector2(site[1],site[2]))
			var label := Rect2(point-Vector2(25,11),Vector2(50,22))
			if frame.has_point(point) and not occupied.any(func(o):return o.intersects(label)):
				_label(site[0],point,14,BRASS,4)
				occupied.append(label)
	if zoom<6.:
		for n: String in REGIONS:
			var p := project(REGIONS[n])
			if not frame.grow(60).has_point(p): continue
			if zoom<1.6:
				hits[n] = Rect2(p-Vector2(20,20),Vector2(40,40))
				draw_circle(p,10,SEA)
				draw_arc(p,10,0,TAU,32,BRASS,1.4,true)
				_diamond(p,6,BRASS)
			var tag := p+Vector2(0,-29 if p.y>115 else 29)
			if n=="命莲寺": tag=p+Vector2(38,-25)
			if n=="人间之里": tag=p+Vector2(-39,25)
			if n=="迷途竹林": tag=p+Vector2(-49,-22)
			if n=="永远亭": tag=p+Vector2(52,5)
			if tag.distance_to(here)<47: tag = p+Vector2(0,-47 if p.y>120 else 47)
			_label(n,tag,21,PAPER,6)
			var tag_rect := Rect2(tag-Vector2(48,15),Vector2(96,30))
			hits[n] = tag_rect.merge(hits[n]) if hits.has(n) else tag_rect
	# Position indicator shares the pilot's negative-Z forward convention.
	draw_circle(here,21,Color("#56f7e53a"))
	draw_arc(here,17,0,TAU,36,JADE,1.6,true)
	draw_set_transform(here,-yaw)
	draw_colored_polygon(PackedVector2Array([Vector2(0,-16),Vector2(12,12),Vector2(0,7),Vector2(-12,12)]),SEA)
	draw_colored_polygon(PackedVector2Array([Vector2(0,-13),Vector2(9,9),Vector2(0,5),Vector2(-9,9)]),JADE)
	draw_set_transform(Vector2.ZERO)
	draw_style_box(edge,frame.grow(-8))
	draw_style_box(soft,Rect2(22,19,259,50))
	_diamond(Vector2(48,44),12,BRASS)
	_diamond(Vector2(48,44),8,SEA)
	_diamond(Vector2(48,44),4,JADE)
	_label("幻想乡",Vector2(104,43),22)
	draw_line(Vector2(153,30),Vector2(153,58),Color("#ffdb9260"))
	_label("魔法阵  %d / %d"%[active,circles.size()],Vector2(216,43),14,JADE)
	_button("close",Vector2(size.x-45,44),46,"")
	var north := Vector2(size.x-47,132)
	draw_circle(north,25,SEA)
	draw_arc(north,22,0,TAU,48,BRASS,1.,true)
	_label("N",north-Vector2(0,36),16,PAPER,4)
	for d in [-1,1]:
		draw_colored_polygon(PackedVector2Array([north+Vector2(0,18*d),north+Vector2(-6,0),north+Vector2(6,0)]),BRASS if d<0 else Color("#6f9899"))
	_button("+",Vector2(size.x-46,size.y*.5-26),44,"")
	_button("-",Vector2(size.x-46,size.y*.5+26),44,"")
	_button("fit",Vector2(size.x-186,size.y-43),78,"全境")
	_button("locate",Vector2(size.x-82,size.y-43),108,"我的位置")
	var meters := 10.
	for step: float in [20,50,100,200,500,1000,2000]:
		if step*unit()<132.: meters=step
	var l := Vector2(36,size.y-30)
	var r := l+Vector2.RIGHT*meters*unit()
	draw_polyline(PackedVector2Array([l-Vector2(0,6),l,r,r-Vector2(0,6)]),PAPER,2.)
	_label("%d m"%meters,(l+r)*.5-Vector2(0,17),15,PAPER,4)
	var info := "拖动查看  ·  缩放地图  ·  点选地名"
	if zoom>=1.6: info="魔法阵    已激活  ◆     未激活  ◇"
	for c: Dictionary in circles:
		if c.id==selected:
			var p := project(Vector2(c.x,c.z))
			draw_arc(p,16,0,TAU,36,BRASS,2.,true)
			info = "%s   ·   %s   ·   %d m"%[c.name,"已激活" if c.active else "未激活",roundi(player.distance_to(Vector2(c.x,c.z)))]
	if size.x>=800:
		var width := Ink.get_string_size(info,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+36.
		var bar := Rect2(Vector2(size.x*.5-width*.5,size.y-61),Vector2(width,36))
		draw_style_box(soft,bar)
		_label(info,bar.get_center(),15)

func _hit(pos: Vector2) -> String:
	var keys := hits.keys()
	keys.reverse()
	for key: String in keys:
		if hits[key].has_point(pos): return key
	return ""

func _tap(id: String) -> void:
	selected = ""
	match id:
		"close": dismiss()
		"+","-": scale_at(1.6 if id=="+" else 1./1.6,size*.5,size*.5)
		"fit":
			zoom = 1./1.38
			center = (Geo.MIN_BOUND+Geo.MAX_BOUND)*.5
		"locate":
			zoom = maxf(zoom,8.)
			center = player
		_:
			if id in REGIONS:
				center = REGIONS[id]
				zoom = 15. if id in ["人间之里","太阳花田"] else (33. if id in ["永远亭","命莲寺"] else 5.)
			elif id!="":
				selected = id
	_limit()
	queue_redraw()

func dismiss() -> void:
	if not visible: return
	hide()
	closed.emit()

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if e is InputEventKey:
		if e.pressed and not e.echo and e.keycode in [KEY_ESCAPE,KEY_M,KEY_BACK]: dismiss()
	elif e is InputEventScreenTouch or e is InputEventMouseButton:
		var p := get_global_transform_with_canvas().affine_inverse()*Vector2(e.position)
		var id := -1
		if e is InputEventScreenTouch:
			id = e.index
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if e.pressed: scale_at(1.24 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1./1.24,p,p)
			get_viewport().set_input_as_handled()
			return
		elif e.button_index!=MOUSE_BUTTON_LEFT: return
		if e.pressed:
			if fingers.is_empty():
				pressed = _hit(p)
				start = p
				moved = false
			else:
				moved = true
				pressed = ""
			fingers[id] = p
		elif fingers.has(id):
			fingers.erase(id)
			if fingers.is_empty() and not moved and pressed==_hit(p) and start.distance_to(p)<10.: _tap(pressed)
	elif e is InputEventScreenDrag or e is InputEventMouseMotion:
		var id := int(e.index) if e is InputEventScreenDrag else -1
		if not fingers.has(id): return
		var p := get_global_transform_with_canvas().affine_inverse()*Vector2(e.position)
		var prev: Vector2 = fingers[id]
		fingers[id] = p
		if fingers.size()==2:
			var keys := fingers.keys()
			var other: Vector2 = fingers[keys[1] if keys[0]==id else keys[0]]
			scale_at(maxf(8.,p.distance_to(other))/maxf(8.,prev.distance_to(other)),(prev+other)*.5,(p+other)*.5)
		elif fingers.size()==1 and (moved or p.distance_to(start)>6.):
			scale_at(1.,prev,p)
			moved = true
	get_viewport().set_input_as_handled()
