extends RefCounted
## Metres. Z points south. The 06 village gate faces the northwest, the 08 gate faces south.
const SUN := Vector2(-1590.,3680.)
const SUN_Y := 250.
const SUN_MAP:Image = preload("res://architecture/sun/slope.res")
const SUN_PATH := [0,0,-2,-6,-9,-6,0,6,6,3,0,-1,-1,-3,-7,-7,-4,4,8,8,8,9,10,7,0,-7,-10,-9,-8,-8,-7,-3,3,7,6,3,0,0,0,-3,-6,-4,0,0,0]
const TEMPLE := Vector2(-2295., -1410.)
const ESTATE := Vector2(-145., 2386.)
const BAMBOO := Vector2(-350.31,2100.39)
const ROTATION := -150.*PI/180.
const TERRACE := 30.
const GARDEN := 156.
const RELIEF:Image = preload("res://architecture/moon/slope.res")
const INNER := [Vector2(11,27),Vector2(6,38),Vector2(-4,51),Vector2(-7,62),Vector2(-4,75),Vector2(1,92),Vector2(-9,110),Vector2(-14,124)]

static func local(p:Vector2) -> Vector2:
	var a:=p-ESTATE
	return Vector2(-.866025404*a.x+.5*a.y,-.5*a.x-.866025404*a.y)

static func outside(p:Vector2) -> Vector2:
	return ESTATE+Vector2(-.866025404*p.x-.5*p.y,.5*p.x-.866025404*p.y)

static func grove(p:Vector2) -> float:
	return ((local(p)-Vector2(35.,350.))/Vector2(525.,745.)).length_squared()

static func forest_x(z:float) -> float:
	if z>1095.:
		var t:=clampf((z-1095.)/707.,0.,1.)
		return lerpf(5.315,-305.,t)+29.*sin(2.*PI*t)
	if z>=124.:
		return -14.+42.*sin((z-124.)*.014)+22.*sin((z-124.)*.025)
	for i in range(1,INNER.size()):
		if z<=INNER[i].y: return remap(z,INNER[i-1].y,INNER[i].y,INNER[i-1].x,INNER[i].x)
	return -14.

static func temple_x(z:float) -> float:
	var t:=clampf((-z-1004.)/330.,0.,1.)
	return -2498.+203.*smoothstep(0.,1.,t)-22.*sin(t*TAU)

static func on_path(p:Vector2, pad:float) -> bool:
	if p.y< -995. and p.y> -1340. and absf(p.x+2400.)<170.:
		return absf(p.x-temple_x(p.y))<pad+3.
	if p.x< -1550. or p.x>750. or p.y<500.: return false
	var q:=local(p)
	return q.y>=26. and q.y<=1804. and absf(q.x-forest_x(q.y))<pad+2.15

static func clear(p:Vector2,r:float) -> bool:
	if p.y>3400. and sun_edge(p)<r:return true
	var t:=(p-TEMPLE).abs()
	if t.x<56.+r and t.y<80.+r:return true
	if p.y>850. and p.x> -1390. and p.x<1000. and grove(p)<1.02:return true
	return on_path(p,minf(6.,r))

static func in_court(q:Vector2) -> bool:
	return absf(q.x)<25. and q.y> -26. and q.y<35.

static func area(p:Vector2) -> String:
	if p.y>3460. and sun_edge(p)<0.:return "sun"
	if p.distance_squared_to(TEMPLE)<106.*106.:return "myouren"
	if p.y>850. and p.x> -1390. and p.x<1000. and grove(p)<1.02:
		if in_court(local(p)):return "eientei"
		return "bamboo"
	return ""

static func sun_edge(p:Vector2) -> float:
	var v:=(p-SUN+Vector2(0,12)).abs()-Vector2(204,168)
	return maxf(v.x,v.y)

static func height(p:Vector2,base:float) -> float:
	if p.y>3200.:
		var rim:=sun_edge(p)
		if rim>=270.:return base
		if rim>=0.:
			var shoulder:=SUN_Y+17.-.065*(p.y-SUN.y+12.)
			return lerpf(shoulder,base,smoothstep(12.,270.,rim))
		var uv:=p-SUN+Vector2(204,180)
		var cell:=Vector2i(uv).clamp(Vector2i.ZERO,Vector2i(407,335))
		var top:=lerpf(SUN_MAP.get_pixelv(cell).r,SUN_MAP.get_pixelv(cell+Vector2i.RIGHT).r,uv.x-cell.x)
		var bottom:=lerpf(SUN_MAP.get_pixelv(cell+Vector2i.DOWN).r,SUN_MAP.get_pixelv(cell+Vector2i.ONE).r,uv.x-cell.x)
		return SUN_Y+lerpf(top,bottom,uv.y-cell.y)
	if absf(p.x-TEMPLE.x)<148. and absf(p.y-TEMPLE.y)<171.:
		var d:=(p-TEMPLE).abs()-Vector2(57.,80.)
		return lerpf(TERRACE-.073,base,smoothstep(0.,90.,maxf(d.x,d.y)))
	if absf(p.x-ESTATE.x)>370. or absf(p.y-ESTATE.y)>385.: return base
	var q:=local(p)
	var edge:=maxf(absf(q.x)-90.,absf(q.y-27.)-97.)
	if edge>=0.:return lerpf(GARDEN,base,smoothstep(12.,148.,edge))
	var f:=(q+Vector2(90.,70.))*2.
	var x:=clampi(int(f.x),0,359)
	var z:=clampi(int(f.y),0,387)
	var a:=lerpf(RELIEF.get_pixel(x,z).r,RELIEF.get_pixel(x+1,z).r,f.x-x)
	var b:=lerpf(RELIEF.get_pixel(x,z+1).r,RELIEF.get_pixel(x+1,z+1).r,f.x-x)
	var level:=lerpf(a,b,f.y-z)
	if in_court(q):level=maxf(-.43,level)
	if edge> -2.:level=maxf(level,-8.*smoothstep(1.,13.,-edge))
	return GARDEN+level
