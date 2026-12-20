extends SceneTree
## Offline, tileable material data. Run from the repository root with
## godot --headless --path godot --script ../tools/bake_surface_marks.gd
## R grass strokes, G gravel height, B leaf height, A canopy openings.
const SIZE := 512
var rng := RandomNumberGenerator.new()
var marks := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)

func _initialize() -> void:
	rng.seed = 360
	marks.fill(Color(.46, .5, .5, .84))
	for i in 7000:
		var center := _point()
		var angle := rng.randf_range(-.9, .9)
		var length := rng.randf_range(3., 14.)
		var tint := rng.randf_range(.04, .93)
		for blade in 3:
			_stamp(center + Vector2(blade * 2., 0.), angle + blade * .36, length * rng.randf_range(.52, 1.), rng.randf_range(.95, 2.4), 0, tint)
	for i in 118:
		var center := _point()
		for j in rng.randi_range(4, 15):
			var radius := rng.randf_range(1.2, 6.) * (1.4 if j == 0 else .78)
			var p := center + Vector2(rng.randfn(0., 12.), rng.randfn(0., 9.))
			_stamp(p, rng.randf() * TAU, radius, radius * rng.randf_range(.45, .91), 1, rng.randf_range(.45, 1.))
	for i in 42:
		var center := _point()
		for j in rng.randi_range(1, 4):
			var p := center + Vector2(rng.randfn(0., 16.), rng.randfn(0., 14.))
			var length := rng.randf_range(6., 13.)
			_stamp(p, rng.randf() * TAU, length, length * rng.randf_range(.28, .55), 2, rng.randf_range(.6, .98))
	# Soft interlocking silhouettes for projected light on forest paths.
	for i in 72:
		var center := _point()
		var direction := rng.randf() * TAU
		for j in 24:
			var p := center + Vector2(rng.randfn(0., 22.), rng.randfn(0., 10.)).rotated(direction)
			_stamp(p, direction + rng.randf_range(-1.1, 1.1), rng.randf_range(8., 18.), rng.randf_range(4., 10.), 3, rng.randf_range(.13, .53))
	quit(marks.save_png("res://surface_marks.png"))

func _point() -> Vector2:
	return Vector2(rng.randf(), rng.randf()) * SIZE

func _stamp(center: Vector2, angle: float, a: float, b: float, channel: int, strength: float) -> void:
	var axis := Vector2.from_angle(angle)
	var across := axis.orthogonal()
	var bound := ceili(maxf(a, b)) + 2
	for y in range(int(center.y) - bound, int(center.y) + bound + 1):
		for x in range(int(center.x) - bound, int(center.x) + bound + 1):
			var d := Vector2(x, y) - center
			var u := d.dot(axis) / a
			var v := d.dot(across) / b
			if channel == 2:
				v += .19 * (1. - u*u)
			var r := u*u + v*v
			if channel == 0 or channel == 2:
				r += absf(u*v) * .90
			if r >= 1.35: continue
			var px := x & (SIZE - 1)
			var py := y & (SIZE - 1)
			var value := marks.get_pixel(px, py)
			match channel:
				0: value.r = lerpf(value.r, strength, 1. - smoothstep(.32, 1., r))
				1:
					var lift := .29 + .16*u - .12*v
					value.g = lerpf(value.g, .5 + strength * lerpf(lift, -.36, smoothstep(.48, .96, r)), 1. - smoothstep(.97, 1.35, r))
				2:
					var blade := strength - .11*v - .17*(1. - smoothstep(.0, .23, absf(v)))
					value.b = lerpf(value.b, lerpf(blade, .23, smoothstep(.68, 1., r)), 1. - smoothstep(1., 1.35, r))
				3: value.a = minf(value.a, lerpf(strength, .84, smoothstep(.23, 1.3, r)))
			marks.set_pixel(px, py, value)
