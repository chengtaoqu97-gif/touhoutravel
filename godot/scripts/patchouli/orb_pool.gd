extends Node3D
## A bounded, packed active prefix. Flight, render orientation, and hit tests all
## use the same 3D segment. Reuse the project's closed star/orb mesh and material.
const Shapes = preload("res://scripts/combat/rainbow_rush.gd")
const GRAZE := 0.80
const WAIST := 0.16

class Shot:
	var p: Vector3
	var v: Vector3
	var tint: Color
	var radius: float
	var turn: float
	var gravity: float
	var remaining: float
	var age: float
	var star: bool
	var grazed: bool
	var damage: int
	var serial: int

var shots: Array[Shot] = []
var batch := MultiMesh.new()
var count := 0
var peak := 0
var lost := 0
var sequence := 0
var hit := false
var grazes := 0
var enabled := true

func init_pool(capacity: int) -> void:
	for i in capacity: shots.append(Shot.new())
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.mesh = Shapes._rainbow_mesh()
	batch.instance_count = capacity
	batch.visible_instance_count = 0
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/patchouli/voile_ink.gdshader")
	var draw := MultiMeshInstance3D.new()
	draw.multimesh = batch
	draw.material_override = material
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(draw)

func clear() -> void:
	count = 0
	batch.visible_instance_count = 0

func launch(p: Vector3, v: Vector3, tint: Color, lifetime: float, radius: float,
		star := false, turn := 0.0, gravity := 0.0, damage := 0) -> void:
	if count >= shots.size():
		lost += 1
		return
	var s := shots[count]
	s.p = p
	s.v = v
	s.tint = tint
	s.radius = radius
	s.turn = turn
	s.gravity = gravity
	s.remaining = lifetime
	s.age = 0.0
	s.star = star
	s.grazed = false
	s.damage = damage
	s.serial = sequence
	sequence += 1
	count += 1
	peak = maxi(peak, count)

func _remove(i: int) -> void:
	var item := shots[i]
	count -= 1
	shots[i] = shots[count]
	shots[count] = item

func cancel(around: Vector3, radius: float) -> void:
	for i in range(count - 1, -1, -1):
		if shots[i].p.distance_squared_to(around) <= radius * radius: _remove(i)
	flush()

static func _near_sq(a: Vector3, b: Vector3) -> float:
	var v := b - a
	var t := clampf(-a.dot(v) / maxf(v.length_squared(), 0.000001), 0.0, 1.0)
	return (a + t * v).length_squared()

func advance(delta: float, old_core: Vector3, new_core: Vector3, impact := Callable()) -> void:
	hit = false
	grazes = 0
	var friendly := impact.is_valid()
	for i in range(count - 1, -1, -1):
		var s := shots[i]
		var dt := minf(delta, s.remaining)
		var start := s.p
		if s.turn != 0: s.v = s.v.rotated(Vector3.UP, s.turn * dt)
		s.v.y -= s.gravity * dt
		s.p += s.v * dt
		s.age += dt
		s.remaining -= dt
		if friendly:
			var stop: bool = impact.call(start, s.p, s.radius, s.damage)
			# A terminal hit may have cleared this pool synchronously.
			if i >= count: return
			if stop:
				_remove(i)
				continue
		else:
			var proximity := _near_sq(start - old_core, s.p - new_core)
			var r := s.radius * 0.74 + WAIST
			if proximity <= r * r:
				hit = true
				_remove(i)
				continue
			if not s.grazed and proximity < (s.radius + GRAZE) * (s.radius + GRAZE):
				grazes += 1
				s.grazed = true
		if s.remaining <= 0.0 or (not friendly and s.p.y < -0.3):
			_remove(i)
	flush()

func flush() -> void:
	if not enabled: return
	var bounds := AABB()
	for i in count:
		var s := shots[i]
		var forward := s.v.normalized()
		var up := Vector3.UP if absf(forward.y) < 0.997 else Vector3.RIGHT
		var pulse := 1.0 + (0.10 if s.star else 0.06) * sin(7.5 * s.age + 1.3 * s.serial)
		var k := (s.radius / (0.375 if s.star else 0.285)) * pulse
		var basis := Basis.looking_at(forward, up).scaled(Vector3.ONE * k)
		batch.set_instance_transform(i, Transform3D(basis, s.p))
		batch.set_instance_color(i, s.tint)
		var trail := minf(2.4 if s.damage == 0 else 3.4, s.age * s.v.length() / maxf(k, 0.01))
		batch.set_instance_custom_data(i, Color(float(s.star), fposmod(0.92 * s.age + 0.37 * s.serial, 1.0), trail, 1.0))
		if i == 0: bounds.position = s.p
		else: bounds = bounds.expand(s.p)
	if count > 0: batch.custom_aabb = bounds.grow(5.0)
	batch.visible_instance_count = count
