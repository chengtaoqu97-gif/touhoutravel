extends Control
## Draw and hit-test in the same logical coordinates, including native touch.
const Chart = preload("res://scripts/rhythm/chart.gd")
const Route = preload("res://scripts/rhythm/route.gd")
const Duel = preload("res://scripts/rhythm/duel.gd")
const CJK = preload("res://scripts/rhythm/Kagura.otf")
const BRUSH = preload("res://ui/themes/fonts/ui-Brush.ttf")
const INK := Color("0d0e25")
const PAPER := Color("fff7e2")
const GOLD := Color("ffda91")
const CYAN := Color("86faff")
const PINK := Color("ff799b")
const MUTED := Color("bfbcd8")
const TARGET := Vector2(480, 485)
const CENTER := Vector2(480,270)
enum Page { SELECT, PLAY, PAUSE, RESULT }

var page := Page.SELECT
var track := 0
var level := 1
var variation := 0
var best := 0
var preview := false
var muted := false
var touch := false
var duel: Duel
var camera: Camera3D
var zones := {}
var factor := 1.
var offset := Vector2.ZERO
var hover := Vector2(-1,-1)
var portrait := false

func layout() -> void:
	portrait = size.x < size.y and page != Page.PLAY
	factor = minf(size.x / 960., size.y / 540.)
	var origin := CENTER
	if portrait:
		factor = minf(size.x / 520., size.y / 570.)
		if page == Page.SELECT: origin.x = 690.
	offset = size * .5 - origin * factor

func logical(pos: Vector2) -> Vector2:
	return (pos - offset) / factor

func action_at(pos: Vector2) -> String:
	for id: String in zones:
		if zones[id].has_point(logical(pos)): return id
	return ""

func _text(x: float, y: float, value: String, px: int, color := PAPER, align := 0., font: Font = CJK) -> void:
	# Rasterize at the target size to keep small labels sharp at high DPI.
	if value.is_valid_ascii_identifier() or value.is_valid_int(): font = ThemeDB.fallback_font
	var fs := maxi(8, roundi(px * factor))
	var length := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := (offset + Vector2(x,y) * factor - Vector2(length*align,0.)).round()
	draw_set_transform(Vector2.ZERO)
	draw_string(font,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,color)
	draw_set_transform(offset,0.,Vector2.ONE*factor)

func _diamond(p: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r]),color)

func _button(id: String, box: Rect2, label: String, active := false, px := 17) -> void:
	zones[id] = box
	var over := box.has_point(hover)
	var base := GOLD if active else Color("26233f")
	draw_rect(box, base.lightened(.16) if over else base)
	draw_rect(box, PAPER if over else Color(GOLD,.44 if active else .19), false,1.)
	_text(box.get_center().x,box.get_center().y+px*.35,label,px,INK if active else PAPER,.5)

func _draw() -> void:
	layout()
	zones.clear()
	draw_set_transform(offset,0.,Vector2.ONE*factor)
	if page == Page.SELECT:
		_selection()
	elif page == Page.PLAY:
		_battle()
	else:
		_summary()

func _selection() -> void:
	var song: Dictionary = Chart.SONGS[track]
	var tint: Color = song.tint
	if not portrait:
		draw_rect(Rect2(36,430,374,81),Color(INK,.84))
		_text(55,461,"守铃巫女",24,GOLD)
		_text(390,461,song.spell,18,tint,1.)
		_text(55,491,"岔路左右选线，低飞击拍有加成。",16)
		_button("close",Rect2(34,24,110,43),"返回巡游",false,16)
	draw_rect(Rect2(450,14,480,512),Color("0e0e23f5"))
	draw_rect(Rect2(455,19,470,502),Color(GOLD,.31),false,1.)
	_text(480,69,"神乐之夜",39,PAPER,0.,BRUSH)
	_text(899,48,"R H Y T H M    /    0%d" % (track+1),13,tint,1.)
	_text(899,72,"试听中" if preview else "点击曲名试听" if not muted else "静音模式",15,MUTED,1.)
	for i in Chart.SONGS.size():
		var entry: Dictionary = Chart.SONGS[i]
		var y := 90 + 53*i
		var b := Rect2(480,y,420,48)
		zones["song%d"%i] = b
		var color: Color = entry.tint
		var selected := track == i
		draw_rect(b,Color(color,.20 if selected else (.13 if b.has_point(hover) else .055)))
		if selected:
			draw_rect(b,Color(color,.60),false,1.)
			draw_rect(Rect2(480,y,4,48),color)
		_diamond(Vector2(505,y+24),9.,color)
		if not selected: _diamond(Vector2(505,y+24),7.,INK)
		_text(530,y+32,entry.name,22,color if selected else PAPER)
		_text(638,y+30,Route.NAMES[i],15,color)
		var secs := roundi(60.*entry.beats/entry.bpm)
		_text(810,y+30,"%d BPM" % entry.bpm,15,MUTED,1.)
		_text(882,y+30,"%02d:%02d" % [floori(secs/60.),secs%60],16,PAPER,1.)
	_text(480,275,"难度",15,GOLD)
	_text(900,275,"BEST   %07d" % best if variation == 0 else "变奏  %04d" % variation,15,MUTED,1.)
	for i in 4:
		_button("level%d"%i,Rect2(480+i*106,286,101,41),Chart.LEVELS[i],level==i,16)
	if touch:
		_text(480,357,"拖动扫帚升降和转向，穿过青色光环。",16)
		_text(480,385,"右手击拍，左侧释放大招。",16)
	else:
		_text(480,357,"飞行    WASD  /  拖动",16)
		_text(480,385,"击拍    Z  /  空格",16)
		_text(712,357,"慢速    Shift",16)
		_text(712,385,"大招    X",16)
	_text(480,413,"金色音符到达圆心时击拍，满灵力后清弹。",15,tint)
	_button("reroll",Rect2(480,433,108,52),"随机变奏" if variation==0 else "还原谱面",false,16)
	_button("start",Rect2(598,433,302,52),"起飞",true,21)
	if portrait:
		_button("close",Rect2(480,493,420,44),"返回巡游",false,15)
	else:
		_text(690,509,"演奏结束前击破结界，并坚持到曲终" if touch else "上下选曲     左右切换难度     Enter 开始",14,MUTED,.5)

func _battle() -> void:
	var c := duel.chart
	var t := duel.beat
	var tint: Color = c.song.tint
	var spell := t >= c.end - Chart.FINALE - 4.
	var pad := clampf((size.y/factor-540.)*.5,0.,110.)
	var top := -pad
	draw_rect(Rect2(-1200,top-5,3400,73),Color(INK,.88))
	_text(38,top+29,"%07d"%duel.score,23,GOLD)
	_text(38,top+53,"%s   /   %s"%[c.song.name,Chart.LEVELS[level]],15,PAPER)
	_text(480,top+29,c.song.spell if spell else "守铃巫女    /    结界",20,tint if spell else PAPER,.5)
	draw_rect(Rect2(307,top+43,346,5),Color(PAPER,.18))
	draw_rect(Rect2(307,top+43,346*duel.barrier/duel.maximum,5),PINK if spell else tint)
	for j in Duel.MAX_HP[level]:
		_diamond(Vector2(834-18*j,top+24),7.8,PINK if j<duel.hp else Color(PAPER,.21))
	_text(841,top+53,"擦弹  %03d"%duel.grazes,16,CYAN,1.)
	_button("pause",Rect2(858,top+10,68,46),"暂停",false,16)
	draw_rect(Rect2(0,top+65,960*t/c.end,2.4),tint)
	# Project the rider and the safe opening from world coordinates. The
	# moving camera also changes their separation on screen.
	var player := _project(duel.player)
	var unit := player.distance_to(_project(duel.player+Vector2.RIGHT))
	if t>=8. and t<Route.SPLIT:
		_guide(Vector2(-3,0),CYAN,unit*Route.RADIUS)
		_guide(Vector2(3,0),GOLD,unit*Route.RADIUS)
		draw_rect(Rect2(303,75,354,40),Color(INK,.84))
		_text(390,102,"左  ·  "+Route.FORKS[track][0],18,CYAN,.5)
		_text(570,102,Route.FORKS[track][1]+"  ·  右",18,GOLD,.5)
	else:
		_guide(duel.opening(t),CYAN,unit*Chart.GAP[level]*.78)
	draw_circle(player,9.,INK)
	draw_circle(player,6.6,Color.WHITE)
	draw_circle(player,4.4,Color("ff2f54"))
	draw_arc(player,Duel.GRAZE*unit,0.,TAU,32,Color(PAPER,.69),1.,true)
	_altimeter()
	if t-duel.damage_at<.65:
		draw_rect(Rect2(0,0,960,540),Color(PINK,(.65-t+duel.damage_at)*.7),false,12.)
	if t<3.6:
		draw_rect(Rect2(300,228,360,104),Color(INK,.74))
		_text(480,286,str(4-floori(t)),58,GOLD,.5)
		_text(480,323,"穿环积攒灵力，金色音符到圆心时击拍",16,PAPER,.5)
	if spell and t<c.end-Chart.FINALE:
		_banner(c.song.spell, tint)
	if t-duel.cast_at < Duel.PIERCING: _banner("星祓「天河返照」",GOLD)
	_lane(t,pad)
	draw_rect(Rect2(23,75,130,74),Color(INK,.75))
	_text(88,118,str(duel.combo),38,GOLD,.5)
	_text(88,140,"COMBO",15,PAPER,.5)
	if t-duel.feedback_at < 1.:
		var col := GOLD if duel.feedback=="PERFECT" else (CYAN if duel.feedback=="GOOD" else PINK)
		draw_rect(Rect2(23,151,130,38),Color(INK,.72))
		_text(88,177-4.*(t-duel.feedback_at),duel.feedback,20,col,.5)
	var charged := duel.charge >= 100.
	_seal("cast",Vector2(94,407+pad),"大招" if touch else "大招  X",GOLD,duel.charge*.01,charged)
	draw_rect(Rect2(36,468+pad,116,26),Color(INK,.75))
	_text(94,486+pad,"灵力  %d%%" % int(duel.charge),15,GOLD,.5)
	_seal("tap",Vector2(866,411+pad),"击拍" if touch else "击拍  Z",CYAN,1.-fmod(t,1.),t-duel.strike_at<.32)

func _project(p: Vector2) -> Vector2:
	return logical(camera.unproject_position(duel.position_at(duel.beat,p)))

func _guide(p: Vector2, color: Color, radius: float) -> void:
	var gap := _project(p)
	for j in 4:
		var theta := duel.beat*.33+j*PI*.5
		draw_arc(gap,radius,theta,theta+1.23,18,Color(INK,.8),4.,true)
		draw_arc(gap,radius,theta,theta+1.23,18,color,2.,true)
		draw_arc(gap,radius+4.,theta,theta+.54,12,Color(color,.7),1.,true)

func _altimeter() -> void:
	var r := duel.route
	var nameplate: String = Route.NAMES[track]
	if duel.beat>=Route.SPLIT:
		nameplate += " · "+Route.FORKS[track][int(duel.take_right)]
	var pos := duel.position_at(duel.beat,duel.player)
	var h := r.clearance(pos)
	draw_rect(Rect2(766,129,169,61),Color(INK,.78))
	_text(920,152,nameplate,16,PAPER,1.)
	var low := r.low_pass(pos)
	var label := "低飞加成" if low else "穿环 %02d"%duel.rings
	_text(920,178,"%s    %.1f m"%[label,h],15,GOLD if low or duel.beat-duel.ring_at<.6 else CYAN,1.)

func _seal(id: String, p: Vector2, label: String, color: Color, amount: float, lit: bool) -> void:
	zones[id] = Rect2(p-Vector2(62,62),Vector2(124,124))
	draw_circle(p,55.,Color(INK,.84))
	draw_circle(p,45.,Color(color,.85 if lit else (.24 if zones[id].has_point(hover) else .11)))
	draw_arc(p,46.,0.,TAU,64,color,1.3,true)
	draw_arc(p,51.,-PI*.5,TAU*amount-PI*.5,64,color,3.,true)
	for i in 4:
		_diamond(p+Vector2.from_angle(PI*.5*i)*46.,4.,PAPER)
	_text(p.x,p.y+6.,label,19,INK if lit else PAPER,.5)

func _lane(t: float, pad: float) -> void:
	var p := TARGET+Vector2(0,pad)
	draw_rect(Rect2(p-Vector2(277,34),Vector2(554,68)),Color(INK,.91))
	draw_line(p-Vector2(116,0),p+Vector2(253,0),Color(GOLD,.66),1.6)
	var until := 1.-fmod(t,1.)
	for i in 3:
		var x := p.x + (until+i) * 84.
		draw_line(Vector2(x,p.y-7),Vector2(x,p.y+7),Color(PAPER,.52),1.5)
	draw_arc(p,20.,0.,TAU,48,PAPER,2.,true)
	draw_arc(p,23.+until*5.,0.,TAU,48,Color(GOLD,1.-until*.8),1.6,true)
	for j in range(duel.next_note,duel.chart.notes.size()):
		var beats := duel.chart.notes[j] - t
		if beats > 3.: break
		var note := p+Vector2(beats*84.,0)
		draw_circle(note,13.,Color(GOLD,.22))
		_diamond(note,11.,GOLD)
		_diamond(note,5.,PAPER)
	if t-duel.strike_at < .48:
		var age := (t-duel.strike_at)/.48
		draw_arc(p,20.+age*26.,0.,TAU,48,Color(CYAN,1.-age),3.,true)
	_text(223,p.y+6,"击拍",16,PAPER)
	_text(283,p.y+6,"%d BPM"%duel.chart.song.bpm,14,MUTED)

func _banner(label: String, color: Color) -> void:
	draw_rect(Rect2(660,76,275,44),Color(INK,.9))
	draw_rect(Rect2(932,76,3,44),color)
	_text(917,106,label,21,color,1.)

func _summary() -> void:
	var paused := page == Page.PAUSE
	var title := "演奏暂停" if paused else ("结界突破" if duel.cleared() else ("体力耗尽" if duel.hp<=0 else "结界未破"))
	draw_rect(Rect2(-1200,-1300,3400,3400),Color(INK,.56))
	draw_rect(Rect2(256,48,448,444),Color(INK,.96))
	draw_rect(Rect2(262,54,436,432),Color(GOLD,.44),false,1.)
	_text(480,98,"%s    /    %s"%[duel.chart.song.name,Chart.LEVELS[level]],19,MUTED,.5)
	_text(480,153,title,36,GOLD,.5)
	_text(480,203,"%07d"%duel.score,40,PAPER,.5)
	_text(480,243,"PERFECT %d    GOOD %d    MISS %d    EARLY %d"%[duel.perfect,duel.good,duel.missed,duel.early],15,GOLD,.5)
	_text(480,282,"准确率   %.1f%%     最高连击   %d"%[duel.accuracy(),duel.best_combo],18,PAPER,.5)
	_text(480,317,"穿环 %d    擦弹 %d    剩余结界 %d%%"%[duel.rings,duel.grazes,ceili(duel.barrier*100./duel.maximum)],16,CYAN,.5)
	_button("resume" if paused else "start",Rect2(296,350,368,52),"继续演奏" if paused else "再来一次",true,20)
	_button("select",Rect2(296,414,179,46),"重新选曲",false,17)
	_button("close",Rect2(485,414,179,46),"返回巡游",false,17)
