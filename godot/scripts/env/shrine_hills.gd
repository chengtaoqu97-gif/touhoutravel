extends RefCounted
## Small additive field, deliberately separate from the saved-world base atlas.
## R/G store height bytes decoded before bilinear interpolation; B is canopy.
const CENTER := Vector2(2040.,630.)
const ENVELOPE := Rect2(-810.,-1050.,1680.,1414.)
const SAMPLES := Vector2i(513,513)
const MAX_DELTA := 320.0
const HEIGHT_STEP := MAX_DELTA/65535.0
const ATLAS := preload("res://architecture/hakurei/hakurei_relief.png")
var pixels: PackedByteArray

func _init() -> void:
	var image: Image = ATLAS.get_image()
	if image.get_format()!=Image.FORMAT_RGB8:
		image.convert(Image.FORMAT_RGB8)
	pixels = image.get_data()

func _sample_grid(p: Vector2) -> Vector2:
	return (p-CENTER-ENVELOPE.position)/ENVELOPE.size*Vector2(SAMPLES-Vector2i.ONE)

func _decode(i: int) -> float:
	return float((int(pixels[i])<<8)+int(pixels[i+1]))*HEIGHT_STEP

func height(p: Vector2) -> float:
	if not ENVELOPE.has_point(p-CENTER):
		return 0.
	var q := _sample_grid(p)
	var ix := mini(int(q.x),SAMPLES.x-2)
	var iz := mini(int(q.y),SAMPLES.y-2)
	var i := (iz*SAMPLES.x+ix)*3
	var row := i+3*SAMPLES.x
	return lerpf(
		lerpf(_decode(i),_decode(i+3),q.x-float(ix)),
		lerpf(_decode(row),_decode(row+3),q.x-float(ix)),
		q.y-float(iz))

func woodland(p:Vector2) -> float:
	if not ENVELOPE.has_point(p-CENTER):
		return 0.
	var q := _sample_grid(p)
	var ix := mini(int(q.x),SAMPLES.x-2)
	var iz := mini(int(q.y),SAMPLES.y-2)
	var i := (iz*SAMPLES.x+ix)*3+2
	var row := i+3*SAMPLES.x
	return lerpf(lerpf(pixels[i],pixels[i+3],q.x-float(ix)),
		lerpf(pixels[row],pixels[row+3],q.x-float(ix)),q.y-float(iz))/255.
