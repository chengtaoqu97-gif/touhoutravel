extends RefCounted
## A 600-second clock shared by the sky, water, and directional lights.
## X is elapsed seconds. The angles follow Godot's +X east, -X west, +Z south.
const SECONDS := 600.0
const INITIAL_TIME := 151.0
const PHASE_ENDS := [60., 360., 450., SECONDS]
const PREVIEW_TIMES := [191., 396., 514., 33.]
const PREVIEW_BLEND := .95
const SUN_TRACK := [
	Vector3(0., 0., -8.), Vector3(35., 5., -1.4), Vector3(60., 12., 8.),
	Vector3(206., 86., 67.), Vector3(360., 167., 15.),
	Vector3(403., 182., .15), Vector3(450., 198., -11.),
	Vector3(511., 247., -49.), Vector3(557., 307., -28.), Vector3(600., 360., -8.),
]
const MOON_TRACK := [
	Vector3(0., 167., 19.), Vector3(60., 201., -8.), Vector3(147., 245., -49.),
	Vector3(282., 305., -41.), Vector3(394., 351., -6.), Vector3(450., 374., 26.),
	Vector3(505., 423., 59.), Vector3(552., 476., 43.), Vector3(600., 527., 19.),
]
# X=time, Y=day brightness, Z=dawn tint, W=evening tint. Endpoints match.
const PALETTE := [
	Vector4(0., .07, .36, 0.), Vector4(18., .33, .95, 0.),
	Vector4(45., .73, .80, 0.), Vector4(60., .94, .25, 0.),
	Vector4(100., 1., 0., 0.), Vector4(330., 1., 0., 0.),
	Vector4(360., .94, 0., .40), Vector4(394., .67, 0., .99),
	Vector4(425., .30, 0., .91), Vector4(450., .06, 0., .16),
	Vector4(481., 0., 0., 0.), Vector4(570., 0., 0., 0.),
	Vector4(600., .07, .36, 0.),
]

var solar := Vector3.RIGHT
var lunar := Vector3.UP
var tones := Vector3.ONE # daylight, dawn and dusk
var phase := 1
var time := INITIAL_TIME
var _mode := -2
var _blend_left := 0.0
var _from_sun := Vector3.RIGHT
var _from_moon := Vector3.UP
var _from_tones := Vector3.ZERO

func update(world_time:float, preview:int, dt:float) -> void:
	time=fposmod(world_time,SECONDS) if preview<0 else PREVIEW_TIMES[preview]
	phase=phase_at(time)
	if _mode!=preview:
		if _mode!=-2:
			_from_sun=solar
			_from_moon=lunar
			_from_tones=tones
			_blend_left=PREVIEW_BLEND
		_mode=preview
	var next_sun:=_direction(_curve(SUN_TRACK,time))
	var next_moon:=_direction(_curve(MOON_TRACK,time))
	var next_tones:=_tones_at(time)
	if _blend_left>0.0:
		_blend_left=maxf(0.0,_blend_left-dt)
		var amount:=smoothstep(0.0,1.0,1.0-_blend_left/PREVIEW_BLEND)
		solar=_from_sun.slerp(next_sun,amount).normalized()
		lunar=_from_moon.slerp(next_moon,amount).normalized()
		tones=_from_tones.lerp(next_tones,amount)
	else:
		solar=next_sun
		lunar=next_moon
		tones=next_tones

static func phase_at(t:float) -> int:
	var time_in_cycle:=fposmod(t,SECONDS)
	for i in PHASE_ENDS.size():
		if time_in_cycle<PHASE_ENDS[i]:
			return i
	return 0

static func _direction(angles:Vector2) -> Vector3:
	var azimuth:=deg_to_rad(angles.x)
	var elevation:=deg_to_rad(angles.y)
	var horizon:=cos(elevation)
	return Vector3(cos(azimuth)*horizon,sin(elevation),sin(azimuth)*horizon)

static func _curve(keys:Array, t:float) -> Vector2:
	var end:=keys.size()-1
	for i in end:
		var a:Vector3=keys[i]
		var b:Vector3=keys[i+1]
		if t>b.x:
			continue
		var before:Vector3=keys[i-1] if i>0 else keys[end-1]-Vector3(SECONDS,360.0,0.0)
		var after:Vector3=keys[i+2] if i+1<end else keys[1]+Vector3(SECONDS,360.0,0.0)
		var h:=b.x-a.x
		var u:=clampf((t-a.x)/h,0.0,1.0)
		var u2:=u*u
		var u3:=u2*u
		var left:=Vector2(a.y,a.z)
		var right:=Vector2(b.y,b.z)
		var slope:=(right-left)/h
		var left_slope:=(left-Vector2(before.y,before.z))/(a.x-before.x)
		var right_slope:=(Vector2(after.y,after.z)-right)/(after.x-b.x)
		var exit:=Vector2(_tangent(left_slope.x,slope.x),_tangent(left_slope.y,slope.y))
		var entry:=Vector2(_tangent(slope.x,right_slope.x),_tangent(slope.y,right_slope.y))
		return (2.*u3-3.*u2+1.)*left + (u3-2.*u2+u)*h*exit + (-2.*u3+3.*u2)*right + (u3-u2)*h*entry
	return Vector2(keys[end].y,keys[end].z)

static func _tangent(left:float, right:float) -> float:
	# Monotone cubic slopes keep the sun rising up to noon without overshoot.
	if left*right<=0.0:
		return 0.0
	return 2.*left*right/(left+right)

static func _tones_at(t:float) -> Vector3:
	for i in PALETTE.size()-1:
		var a:Vector4=PALETTE[i]
		var b:Vector4=PALETTE[i+1]
		if t<=b.x:
			return Vector3(a.y,a.z,a.w).lerp(Vector3(b.y,b.z,b.w),smoothstep(a.x,b.x,t))
	return Vector3(PALETTE[0].y,PALETTE[0].z,PALETTE[0].w)
