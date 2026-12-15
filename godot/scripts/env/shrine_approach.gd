extends RefCounted
## Just the stone-to-earth transition outside the original Hakurei staircase.
## Same local coordinates as shrine.gd. No new road or new stair geometry.
const START := 53.82
const END := 70.8
const HALF_FIT := 5.1
const TEXTURE_RECT := Rect2(-147.,50.,250.,239.)
const MASK := preload("res://architecture/hakurei/hakurei_approach_mask.png")

static func stone_height(z: float) -> float:
	var t := maxf(0.,z-55.)
	return -9.49+t*.015+t*t*.014

static func affects(q: Vector2) -> bool:
	return absf(q.x)<HALF_FIT and q.y>START and q.y<END

static func height(q: Vector2, shrine_floor: float, previous: float) -> float:
	if not affects(q):
		return previous
	var center := -2.65*smoothstep(60.,70.8,q.y)
	var width := (1.-smoothstep(2.4,4.9,absf(q.x-center)))*(1.-smoothstep(3.55,HALF_FIT,absf(q.x)))
	var join := smoothstep(START,54.4,q.y)*(1.-smoothstep(64.,END,q.y))
	return lerpf(previous,shrine_floor+stone_height(q.y)-.045,width*join)
