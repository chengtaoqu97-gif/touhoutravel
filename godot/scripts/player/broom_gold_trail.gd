extends MeshInstance3D
## Samples in world space keep the ribbon behind the bristles during a turn.
const TRAIL_SHADER := preload("res://shaders/broom_gold_trail.gdshader")
const CAPACITY := 48
const LIFETIME := 0.79
const SAMPLE_INTERVAL := 1.0 / 48.0
const MAX_LENGTH := 42.0

var _mesh := ImmediateMesh.new()
var _points := PackedVector3Array()
var _times := PackedFloat64Array()
var _powers := PackedFloat32Array()
var _strokes := PackedInt32Array()
var _next := 0
var _count := 0
var _stroke := 0
var _elapsed := 0.0
var _energy := 0.0
var _previous_tip := Vector3.ZERO
var _was_emitting := false

func _ready() -> void:
	_points.resize(CAPACITY)
	_times.resize(CAPACITY)
	_powers.resize(CAPACITY)
	_strokes.resize(CAPACITY)
	mesh = _mesh
	var material := ShaderMaterial.new()
	material.shader = TRAIL_SHADER
	material.render_priority = 3
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func clear() -> void:
	_mesh.clear_surfaces()
	_count = 0
	_next = 0
	_energy = 0.0
	_was_emitting = false

func update_trail(delta: float, tip_world: Vector3, active: bool, speed: float, eye: Vector3) -> void:
	if not is_inside_tree() or delta <= 0.0:
		return
	_elapsed += delta
	var max_step := maxf(6.0, speed * minf(delta, .20) * 1.8 + 2.0)
	if _was_emitting and tip_world.distance_squared_to(_previous_tip) > max_step * max_step:
		clear()
	while _count > 0 and _elapsed - _times[_index(0)] > LIFETIME:
		_count -= 1
	var emitting := active and speed > .8
	_energy = lerpf(_energy,smoothstep(.8,10.0,speed) if emitting else 0.0,1.0-exp(-delta*9.0))
	if emitting:
		if not _was_emitting or _count == 0:
			_stroke += 1
			_record(tip_world)
		else:
			var last := _index(_count - 1)
			if _elapsed - _times[last] >= SAMPLE_INTERVAL and _points[last].distance_squared_to(tip_world) > .0025:
				_record(tip_world)
	_previous_tip = tip_world
	_was_emitting = emitting
	if _count > 0 or _mesh.get_surface_count() > 0:
		_redraw(tip_world, eye, emitting)

func _index(offset: int) -> int:
	return posmod(_next - _count + offset, CAPACITY)

func _record(point: Vector3) -> void:
	_points[_next] = point
	_times[_next] = _elapsed
	_powers[_next] = _energy
	_strokes[_next] = _stroke
	_next = (_next + 1) % CAPACITY
	_count = mini(_count + 1, CAPACITY)

func _redraw(tip: Vector3, eye: Vector3, emitting: bool) -> void:
	_mesh.clear_surfaces()
	var to_local_space := global_transform.affine_inverse()
	var start := 0
	while start < _count:
		var end := start
		while end + 1 < _count and _strokes[_index(end + 1)] == _strokes[_index(start)]:
			end += 1
		var head := _points[_index(end)]
		var live := emitting and end == _count - 1
		if live:
			head = tip
		# Clip by travelled arc length, so a circle never reconnects to its start.
		var cursor := end
		var arc := head.distance_to(_points[_index(end)])
		while cursor > start and arc < MAX_LENGTH:
			arc += _points[_index(cursor)].distance_to(_points[_index(cursor-1)])
			cursor -= 1
		if end > cursor or head.distance_squared_to(_points[_index(end)]) > .00001:
			_draw_stroke(cursor, end, head, live, eye, to_local_space)
		start = end + 1
	_draw_stardust(eye, to_local_space)

func _draw_stroke(start: int, end: int, head: Vector3, live: bool, eye: Vector3, space: Transform3D) -> void:
	var last_side := Vector3.ZERO
	var tail_time := _times[_index(start)]
	var head_time := _elapsed if live else _times[_index(end)]
	var append_head := head.distance_squared_to(_points[_index(end)]) > .00001
	var last_pair := end if append_head else end - 1
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for offset in range(start, last_pair + 1):
		var i := _index(offset)
		var j := _index(mini(offset + 1,end))
		var a := _points[i]
		var b := head if offset == end else _points[j]
		var before := _points[_index(offset - 1)] if offset > start else 2.0*a-b
		var after := _points[_index(offset + 2)] if offset + 2 <= end else (head if offset + 1 == end and append_head else 2.0*b-a)
		var b_time := head_time if offset == end else _times[j]
		var b_power := _energy if offset == end else _powers[j]
		# One Hermite midpoint per span softens mobile-rate sampling on turns.
		for subdivision in (3 if offset == last_pair else 2):
			var t := float(subdivision) * .5
			var point := a.cubic_interpolate(b,before,after,t)
			var tangent := (a.cubic_interpolate(b,before,after,t+.015) - a.cubic_interpolate(b,before,after,t-.015)).normalized()
			var side := tangent.cross((eye-point).normalized())
			if side.length_squared() < .0004:
				side = last_side if last_side.length_squared() > .1 else tangent.cross(Vector3.UP)
			if side.length_squared() < .0004:
				side = Vector3.RIGHT
			side = side.normalized()
			if side.dot(last_side) < 0.0:
				side = -side
			last_side = side
			var born := lerpf(_times[i], b_time,t)
			var length_fraction := clampf((born-tail_time)/maxf(.001,head_time-tail_time),0.,1.)
			var life := clampf(1.0-(_elapsed-born)/LIFETIME,0.,1.)
			var strength := lerpf(_powers[i],b_power,t) * life
			var half_width := .081 * pow(length_fraction,.69) * (.72+.28*strength)
			var opacity := smoothstep(0.,.16,length_fraction) * sqrt(strength) * smoothstep(.38,.9,eye.distance_to(point))
			for edge in 2:
				var offset_side := (float(edge)*2.0-1.0)*half_width
				_mesh.surface_set_uv(Vector2(float(edge),length_fraction))
				_mesh.surface_set_color(Color(1,1,1,opacity))
				_mesh.surface_add_vertex(space*(point+side*offset_side))
	_mesh.surface_end()

# Reuse a subset of the ribbon samples. Each star stays at its own world
# position as the broom banks. There are at most six tiny camera-facing quads.
func _draw_stardust(eye: Vector3, space: Transform3D) -> void:
	var drawing := false
	for offset in _count:
		var i := _index(offset)
		if i % 8 != 0: continue
		var age := _elapsed - _times[i]
		var fade := smoothstep(.025,.16,age)*(1.-smoothstep(.33,LIFETIME,age))*_powers[i]
		if fade < .012: continue
		if not drawing:
			_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			drawing = true
		var seed := fposmod(_times[i]*17.31,TAU)
		var drift := Vector3(sin(seed),.42+cos(seed)*.37,cos(seed))
		var point := _points[i] + drift*(.09+.57*age)
		var facing := (eye-point).normalized()
		var side := facing.cross(Vector3.UP)
		side = side.normalized() if side.length_squared()>.001 else Vector3.RIGHT
		var lift := side.cross(facing).normalized()
		var radius := (.024+.018*absf(sin(seed)))*sqrt(fade)
		for corner: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,-1),Vector2(1,1),Vector2(-1,1)]:
			_mesh.surface_set_uv(Vector2(.5+.5*corner.x,2.5+.5*corner.y))
			_mesh.surface_set_color(Color(1,1,1,fade))
			_mesh.surface_add_vertex(space*(point+(side*corner.x+lift*corner.y)*radius))
	if drawing:
		_mesh.surface_end()
