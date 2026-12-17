extends Control
## Drawn in logical units for identical interaction zones on Android and Web.
const SkillPower = preload("res://scripts/combat/skill_power.gd")
const FONT = preload("res://scripts/patchouli/Voile.otf")
const CREAM = Color("#fff2d6")
const GOLD = Color("#f4c78d")
const SOFT = Color("#cab6e6")
const INK = Color("#21172ff5")
const PLUM = Color("#3c2951f7")
const DARK = Color("#170e25")
const MINT = Color("#92e8de")
const SKILLS = {"laser":"激光", "rainbow":"华彩", "ice":"冰锥", "moon":"宵暗", "wind":"疾风"}
const PANELS = ["总算进来了。","帕秋莉正在专心看书。","……看来得小心一些。","魔理莎靠墙躲避。"]
var source: Node
var actions := {}
var comic: Array[Texture2D] = []
var width := 960.0
var height := 540.0

func bind(owner_node: Node) -> void:
	source = owner_node
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 4:
		var path := "res://boss/patchouli/comic/%d.png" % (i+1)
		var art: Texture2D
		if ResourceLoader.exists(path): art = load(path)
		comic.append(art)
	_fit()
	get_viewport().size_changed.connect(_fit)

func _process(_delta: float) -> void:
	if is_instance_valid(source) and is_instance_valid(source.visit):
		visible = not source.visit.stopped

func _fit() -> void:
	var screen := get_viewport().get_visible_rect().size
	var scalar := maxf(0.1,minf(screen.x/930.0, screen.y/540.0))
	scale = Vector2.ONE * scalar
	size = screen/scalar
	width = size.x
	height = size.y
	queue_redraw()

func action_at(pos: Vector2) -> String:
	var p := get_global_transform().affine_inverse() * pos
	for key: String in actions:
		if actions[key].has_point(p): return key
	return ""

func _text(s: String, x: float, y: float, fs: int, color: Color = CREAM, w := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(FONT,Vector2(x,y),s,align,w,fs,color)

func _center(s: String, x: float, y: float, fs: int, color: Color, w: float) -> void:
	_text(s, x, y, fs, color, w, HORIZONTAL_ALIGNMENT_CENTER)

func _card(rect: Rect2, color := INK, edge := Color("#9d80b2")) -> void:
	draw_rect(rect, color)
	draw_rect(rect, edge, false, 1.15)

func _btn(key: String, label: String, rect: Rect2, primary := false, fs := 17) -> void:
	actions[key] = rect
	_card(rect, GOLD if primary else PLUM, GOLD if primary else Color("#826691"))
	_center(label, rect.position.x, rect.get_center().y+fs*0.34,fs,DARK if primary else CREAM,rect.size.x)

func _counter(x: float,y: float,w: float,value: float,ink: Color) -> void:
	draw_rect(Rect2(x,y,w,5),Color("#604b72"))
	draw_rect(Rect2(x,y,w*clampf(value,0.,1.),5),ink)

func _draw() -> void:
	actions.clear()
	if not is_instance_valid(source) or not source.bound_ui or source.visit.stopped: return
	var x := (width-840.0)/2
	var y := (height-490.0)/2
	match source.state:
		"reading":
			_card(Rect2(width/2-166,16,332,49))
			_center("请轻声慢行   ·   她还没注意到你", width/2-166,43,16,CREAM,332)
			_counter(width/2-150,54,300, source.held_run / 2.0, GOLD)
			if not source.visit.shared_hud.enabled:
				_btn("press","星弹",Rect2(width/2-42,height-66,84,43))
		"comic": _draw_comic()
		"talk","after","chat":
			if source.line >= source.story.size(): return
			var text: Array = source.story[source.line]
			var h := height - 152.0
			_card(Rect2(x,h,840,128))
			draw_rect(Rect2(x,h,5,128),GOLD)
			_text(text[0],x+24,h+31,18,GOLD if text[0].begins_with("魔") else SOFT)
			draw_multiline_string(FONT,Vector2(x+24,h+66),text[1],HORIZONTAL_ALIGNMENT_LEFT,762,21,3,CREAM)
			_text("继续",x+774,h+112,15,SOFT)
		"social","rematch":
			var menu := ["借阅藏书","闲聊","再战","离开"] if source.state=="social" else ["普通   ×1","困难   ×2","最高   ×3","返回"]
			var keys := ["shop","chat","rematch","leave"] if source.state=="social" else ["1","2","3","back"]
			_card(Rect2(x+474,y+66,340,353))
			_text("帕秋莉·诺蕾姬",x+505,y+114,24,GOLD)
			_text("不动的大图书馆" if source.state=="social" else "选择再战难度",x+505,y+143,16,SOFT)
			for j in 4: _btn(keys[j],menu[j],Rect2(x+505,y+161+j*59,277,49),j==0,19)
		"shop": _shop(x,y)
		"fight": _battle()
		"lost": _center("生命耗尽，正在返回魔法阵……",0,height*0.5,22,GOLD,width)
	if source.status_left > 0:
		var banner := 111.0 if source.state == "fight" else height-52.0
		_card(Rect2(width/2-185,banner,370,38),DARK,GOLD)
		_center(source.status,width/2-185,banner+25,16,GOLD,370)

## Landscape uses a two-by-two page; narrow screens read top to bottom.
## Sizing follows the remaining screen height so each art bay is truly 16:9.
static func comic_layout(logical_size: Vector2) -> Array[Rect2]:
	var columns := 1 if logical_size.y > logical_size.x * 1.18 else 2
	@warning_ignore("integer_division")
	var rows := 4 / columns
	var gap := 11.0
	var caption := 30.0 if columns == 2 else 45.0
	var bay_width := minf(540.0 if columns == 2 else 850.0,
		(logical_size.x - 40.0 - gap * (columns - 1)) / float(columns))
	var usable := (logical_size.y - 98.0 - gap * (rows - 1)) / float(rows) - caption
	bay_width = maxf(2.0, minf(bay_width, usable * 16.0 / 9.0))
	var bay_height := bay_width * 9.0 / 16.0
	var panel_height := bay_height + caption
	var page_width := bay_width * columns + gap * (columns - 1)
	var page_height := panel_height * rows + gap * (rows - 1)
	var margin := (logical_size - Vector2(page_width, page_height)) * 0.5
	var bays: Array[Rect2] = []
	for i in 4:
		@warning_ignore("integer_division")
		var row := i / columns
		var at := margin + Vector2((i % columns) * (bay_width + gap), row * (panel_height + gap))
		bays.append(Rect2(at, Vector2(bay_width, bay_height)))
	return bays

## Contain the entire source in its art bay. Non-16:9 art is matted, never cropped.
static func contain_art(bay: Rect2, original: Vector2) -> Rect2:
	if original.x <= 0.0 or original.y <= 0.0: return bay
	var fitted := original * minf(bay.size.x / original.x, bay.size.y / original.y)
	return Rect2(bay.get_center() - fitted * 0.5, fitted)

func _draw_comic() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#150f21f9"))
	var bays := comic_layout(size)
	var banner_left := bays[0].position.x
	var last_top := bays[1] if is_equal_approx(bays[0].position.y, bays[1].position.y) else bays[0]
	var frame := last_top.end.x - banner_left
	var narrow := frame <= bays[0].size.x
	var caption := 45.0 if narrow else 30.0
	var title_size := 29 if narrow else 23
	var cap_size := 26 if narrow else 17
	var title_baseline := bays[0].position.y - 14.0
	_text("大图书馆     /     潜入", banner_left, title_baseline, title_size, GOLD)
	_text("0%d    /    04" % (source.panel + 1), banner_left, title_baseline, 17 if not narrow else 24,
		SOFT, frame, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in mini(4,source.panel + 1):
		var bay := bays[i]
		var panel := bay.grow_individual(0,0,0,caption)
		_card(panel,DARK,GOLD)
		if comic[i]:
			draw_texture_rect(comic[i], contain_art(bay, comic[i].get_size()), false)
		else:
			# Vector placeholder retains its authored motif; the final slot is 16:9.
			var native := Vector2(412,146)
			draw_set_transform(bay.position,0, bay.size / native)
			_vignette(i,Rect2(Vector2.ZERO,native))
			draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(Vector2(bay.position.x,bay.end.y),Vector2(bay.size.x,caption)),CREAM)
		_text(PANELS[i],bay.position.x+14,bay.end.y+caption*0.70,cap_size,DARK)
		draw_rect(panel,GOLD,false,1.0)
		if source.panel == i:
			draw_rect(panel, Color(0.08,0.045,0.12,1.0-source.flash))
	_center("点击继续",banner_left,bays[3].end.y+caption+29.0,18 if not narrow else 26,SOFT,frame)

func _shop(x: float,y: float) -> void:
	var study: RefCounted = source.pack.study
	var progress: int = study.trust if study.trust < 60 else mini(60,study.trust-60)
	var page: int = source.page
	var selected: int = source.choice
	draw_rect(Rect2(Vector2.ZERO,size),Color("#120d1e9f"))
	_card(Rect2(x,y,840,490))
	_text("大图书馆    /    借阅簿",x+25,y+42,24,GOLD)
	_text("赛钱    %d" % source.pack.amounts[source.pack.COIN],x+572,y+42,19,CREAM)
	_btn("back","返回",Rect2(x+703,y+12,110,44))
	_text("信任  Lv.%d    %d / 60" % [study.tier(),progress],x+25,y+79,17,CREAM)
	_counter(x+224,y+69,299,progress/60.0,MINT)
	_text("今日闲聊   +%d / 30" % study.today,x+564,y+79,17,SOFT)
	for j in 3:
		_btn("page"+str(j),["基础魔法","中级魔法","魔理莎的符卡"][j],Rect2(x+25+j*264,y+99,259,42),page==j)
	for j in 5:
		var idx := page*5+j
		var name_text: String = study.BOOKS[idx]
		var r := Rect2(x+25,y+153+j*50,790,46)
		_card(r,Color("#563f70") if idx==selected else PLUM,GOLD if idx==selected else Color("#58446b"))
		actions["book"+str(idx)] = r
		_text("%02d" % (idx+1),x+40,r.position.y+29,15,SOFT)
		_text(name_text,x+84,r.position.y+30,19,CREAM)
		_text(study.NOTES[idx],x+327,r.position.y+29,16,SOFT)
		var tag := "信任 Lv.%d" % (page+1) if page>=study.tier() else ("%d 赛钱" % study.PRICES[idx])
		if study.has_book(idx): tag = "已装备" if study.selected == idx else "已学习"
		_text(tag,x+688,r.position.y+29,16,MINT if study.has_book(idx) else GOLD)
	_text("选中藏书，再确认学习。已学魔法可随时切换。" if selected<0 else
		"冷却 %.1f 秒   /   %d P      U 切换    K 施放" % [study.COOLDOWNS[selected],study.cost()],x+26,y+448,16,SOFT)
	if selected>=0: _btn("borrow", "装备魔法" if study.has_book(selected) else "借阅并学习", Rect2(x+617,y+416,198,48),true,18)

func _battle() -> void:
	var b: Node = source.battle
	var ink: Color = b.INKS[b.phase]
	var x := width*0.5 - 228.0
	var y := height - 70.0
	if source.hurt>0: draw_rect(Rect2(Vector2.ZERO,size),Color(0.94,0.22,0.29,source.hurt*0.6),false,18)
	# Only the encounter-specific telegraph and hit flash stay on top of the
	# shared HUD. With no compatible frontend retain all original controls.
	if b.prep>0:
		_card(Rect2(x-14,115,430,58),INK,ink)
		_center(b.TITLES[b.phase],x-14,153,24,ink,430)
	if source.visit.shared_hud.enabled: return
	_card(Rect2(x,11,456,72))
	_center("帕秋莉·诺蕾姬     /     %02d    %s" % [b.phase+1,b.TITLES[b.phase]], x,39,17,CREAM,456)
	_counter(x+18,51,420,float(b.health)/b.max_health,ink)
	_center("生命  %d / 3          灵力  %03d / 200" % [source.user.hp,int(source.user.power)],x,76,14,MINT if b.graze_glow>0 else SOFT,456)
	var left := width*0.5 - 200.0
	_btn("autofire","自射 开" if source.user.auto_fire else "自射 关",Rect2(left,y,76,48),false,15)
	_btn("heal","治愈 %d" % SkillPower.HEAL_COST,Rect2(left+80,y,78,48),false,15)
	_btn("spark","火花 %d" % SkillPower.SPARK_COST,Rect2(left+162,y,94,48),false,15)
	_btn("skill","%s %d" % [SKILLS[source.button_key],SkillPower.cost(source.button_key)] if b.skill_cd<=0 else "%.1f" % b.skill_cd,Rect2(left+260,y,82,48),b.skill_cd<=0,16)
	_btn("cycle_skill","换",Rect2(left+346,y,46,48))
	if source.pack.study.learned != 0:
		_btn("book","藏书 %d" % source.pack.study.cost(),Rect2(left+257,y-50,84,45))
		_btn("cycle","换",Rect2(left+346,y-50,46,45))
	if not source.user.auto_fire: _btn("single","星弹",Rect2(left+160,y-50,96,45),true)

## Original, text-first paper-cut intertitles, not a substitution of unapproved
## third-party art. Four authorized panel files may be dropped in independently.
func _vignette(index: int,r: Rect2) -> void:
	var c := r.position + Vector2(206,72)
	var tint: Color = [Color("#65364c"),Color("#4e395f"),Color("#3a4268"),Color("#453252")][index]
	draw_rect(Rect2(r.position+Vector2(1,1),Vector2(410,145)), tint)
	for j in 25:
		var q := r.position+Vector2(15+fposmod(j*41.4,375.0),14+fposmod(33.1*j,114.0))
		draw_circle(q,1.2 if j%2==0 else 0.7,GOLD)
	match index:
		0:
			for k in [0,1]:
				var d := -1.0 if k==0 else 1.0
				var p := c+Vector2(d*27,0)
				draw_rect(Rect2(p+Vector2(-24,-55),Vector2(48,124)),DARK)
				draw_rect(Rect2(p+Vector2(-20,-49),Vector2(40,108)),GOLD,false,1)
				draw_circle(p+Vector2(-12*d,0),3,GOLD)
			draw_colored_polygon([c+Vector2(-2,-52),c+Vector2(2,-52),c+Vector2(3,37),c+Vector2(82,72),c+Vector2(-50,72),c+Vector2(-2,40)],CREAM)
		1:
			draw_circle(c+Vector2(0,-26),27,GOLD)
			draw_circle(c+Vector2(8,-33),24,tint)
			for d: float in [-1.0,1.0]:
				draw_colored_polygon([c+Vector2(0,16),c+Vector2(d*55,-3),c+Vector2(d*67,37),c+Vector2(0,51)],CREAM)
				for j in 4: draw_line(c+Vector2(d*9,18+j*7),c+Vector2(d*48,5+j*7),tint,1.5)
		2:
			for j in 6:
				var point := c+Vector2(-105+j*41,23-j*11+(j%2)*21)
				var step := Color(GOLD,float(7-j)/7.)
				draw_circle(point,7,step)
				draw_circle(point+Vector2(7,-6),9,step)
			_text("…",c.x+134,c.y-27,28,CREAM)
		3:
			draw_rect(Rect2(c+Vector2(-110,-70),Vector2(94,143)),DARK)
			for j in 8: draw_line(c+Vector2(-110,-65+j*18),c+Vector2(-16,-65+j*18),PLUM,2.0)
			draw_line(c+Vector2(-15,-65),c+Vector2(-15,70),GOLD,2.0)
			for k in 3: draw_line(c+Vector2(22,3),c+Vector2(63,k*26-19),CREAM,2.0)
	_text("%02d" % (index+1),r.position.x+14,r.position.y+28,15,CREAM)
