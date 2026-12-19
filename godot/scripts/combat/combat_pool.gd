extends Node3D
## Three fixed-size draw batches. Active entries are contiguous; removal swaps the last entry.
const SPRITE := preload("res://shaders/combat/pool_sprite.gdshader")
const FLARE_SPRITE := preload("res://shaders/combat/pool_flare.gdshader")
# 5 × 7.5 Hz × 2.15 s exceeds the old 80 slots even at 60 Hz.
const SHOT_CAPACITY := 112
const STAR := preload("res://shaders/combat/rainbow_rush.gdshader")
const Gem := preload("res://scripts/combat/star_geometry.gd")
const SHOT_COLORS := [Color("#ffd654"), Color("#6ff6a1"), Color("#69b7ff"), Color("#ff85a9"), Color("#be89ff")]
const PICKUP_CAPACITY := 128
const MOTE_CAPACITY := 192
const FLARE_CAPACITY := 640
enum Flare { HIT, PLAYER_HIT, CANCEL, BREAK, POINT }
const MAGNET_RADIUS := 12.0
const SHOT_SPEED := 102.0
const SHOT_LIFE := 2.15
const DROP_LIFE := 72.0

class Batch:
	var positions := PackedVector3Array()
	var velocities := PackedVector3Array()
	var ages := PackedFloat32Array()
	var lifetimes := PackedFloat32Array()
	var seeds := PackedFloat32Array()
	var ground := PackedFloat32Array()
	var kinds := PackedByteArray()
	var count := 0
	var mesh: MultiMesh

	func _init(owner_node: Node3D, title: String, family: int, capacity: int, shader: Shader, custom_mesh: Mesh = null) -> void:
		positions.resize(capacity)
		velocities.resize(capacity)
		ages.resize(capacity)
		lifetimes.resize(capacity)
		seeds.resize(capacity)
		ground.resize(capacity)
		kinds.resize(capacity)
		var material := ShaderMaterial.new()
		material.shader = shader
		if shader != STAR: material.set_shader_parameter("family", family)
		var draw_mesh: Mesh = custom_mesh
		if draw_mesh == null:
			var quad := QuadMesh.new()
			quad.size = Vector2(2.0, 2.0)
			draw_mesh = quad
		else:
			draw_mesh = draw_mesh.duplicate()
		if draw_mesh is PrimitiveMesh:
			draw_mesh.material = material
		else:
			draw_mesh.surface_set_material(0, material)
		mesh = MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_custom_data = true
		mesh.use_colors = shader == STAR
		mesh.mesh = draw_mesh
		mesh.instance_count = capacity
		mesh.visible_instance_count = 0
		var batch := MultiMeshInstance3D.new()
		batch.name = title
		batch.multimesh = mesh
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		owner_node.add_child(batch)

	func add(at: Vector3, velocity: Vector3, kind: int, lifetime: float, seed_value: float) -> int:
		if count >= positions.size():
			return -1
		var idx := count
		count += 1
		positions[idx] = at
		velocities[idx] = velocity
		kinds[idx] = kind
		ages[idx] = 0.0
		lifetimes[idx] = lifetime
		seeds[idx] = seed_value
		ground[idx] = -INF
		return idx

	func remove(idx: int) -> void:
		count -= 1
		if idx == count:
			return
		positions[idx] = positions[count]
		velocities[idx] = velocities[count]
		kinds[idx] = kinds[count]
		ages[idx] = ages[count]
		lifetimes[idx] = lifetimes[count]
		seeds[idx] = seeds[count]
		ground[idx] = ground[count]

	func publish_bounds() -> void:
		# The renderer would otherwise measure every inactive, preallocated origin.
		if count > 0:
			var bounds := AABB(positions[0], Vector3.ZERO)
			for i in range(1, count):
				bounds = bounds.expand(positions[i])
			mesh.custom_aabb = bounds.grow(1.5)
		mesh.visible_instance_count = count

var _shots: Batch
var _items: Batch
var _motes: Batch
var _flares: Batch
var _sizes := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()
var shots_fired := 0
var shot_impacts := 0
var pickups_spawned := 0
var pickups_collected := 0
var _last_player := Vector3.ZERO
var _has_player_sample := false

var shot_count: int:
	get: return _shots.count if _shots != null else 0
var pickup_count: int:
	get: return _items.count if _items != null else 0
var mote_count: int:
	get: return _motes.count if _motes != null else 0
var flare_count: int:
	get: return _flares.count if _flares != null else 0

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_shots = Batch.new(self, "Danmaku", 0, SHOT_CAPACITY, STAR, Gem.create())
	$Danmaku.layers = 1 << 9
	_items = Batch.new(self, "RedPowerItems", 1, PICKUP_CAPACITY, SPRITE)
	_motes = Batch.new(self, "ImpactGlints", 2, MOTE_CAPACITY, SPRITE)
	_flares = Batch.new(self, "HitFlares", 3, FLARE_CAPACITY, FLARE_SPRITE)
	_sizes.resize(FLARE_CAPACITY)

func clear() -> void:
	for batch: Batch in [_shots, _items, _motes, _flares]:
		batch.count = 0
		batch.mesh.visible_instance_count = 0
	_has_player_sample = false

func fire(origin: Vector3, dir: Vector3, kind: int) -> void:
	if dir.is_zero_approx():
		return
	var idx := _shots.add(origin, dir.normalized() * SHOT_SPEED, clampi(kind, 0, SHOT_COLORS.size() - 1), SHOT_LIFE, _rng.randf())
	if idx >= 0:
		shots_fired += 1

func drops(at: Vector3, count: int) -> void:
	var offset := _rng.randf_range(0.0, TAU)
	for i in count:
		var theta := offset + TAU * (float(i) + _rng.randf_range(-0.16, 0.16)) / count
		var velocity := Vector3(cos(theta), 0.0, sin(theta)) * _rng.randf_range(2.0, 3.6)
		velocity.y = _rng.randf_range(2.8, 4.7)
		var idx := _items.add(at, velocity, 0, DROP_LIFE, _rng.randf())
		if idx >= 0:
			pickups_spawned += 1

func burst(at: Vector3, water: bool, strong: bool = false) -> void:
	var amount := (18 if strong else 9) if water else (15 if strong else 7)
	for i in amount:
		var mist := water and i % 3 == 0
		var theta := _rng.randf_range(0.0, TAU)
		var speed := _rng.randf_range(1.2, 4.4) * (1.45 if strong else 1.0)
		var velocity := Vector3(cos(theta) * speed, _rng.randf_range(0.9, 5.2), sin(theta) * speed)
		if mist:
			velocity *= 0.55
			velocity.y += 0.90
		var kind := 2 if mist else (1 if water else 0)
		var lifetime := _rng.randf_range(0.50, 0.78) if mist else _rng.randf_range(0.18, 0.48)
		if _motes.add(at, velocity, kind, lifetime, _rng.randf()) < 0:
			break

## Hit feedback sprites. Size is the world-space radius of the quad.
func flare(at: Vector3, kind: int, size: float, lifetime: float) -> void:
	var idx := _flares.add(at, Vector3.ZERO, kind, lifetime, _rng.randf())
	if idx >= 0:
		_sizes[idx] = size

## Turns cancelled enemy bullets into points that drift out, then home in on Marisa.
func cancel_points(spots: PackedVector3Array) -> void:
	for at in spots:
		var spread := Vector3(_rng.randf_range(-1.,1.),_rng.randf_range(.4,1.6),_rng.randf_range(-1.,1.)) * 2.4
		var idx := _flares.add(at, spread, Flare.POINT, 1.6, _rng.randf())
		if idx < 0:
			break
		_sizes[idx] = 0.22

func advance(dt: float, player_pos: Vector3, trace: Callable, on_hit: Callable,
		on_pickup: Callable, ground_height: Callable) -> void:
	if dt <= 0.0:
		return
	var player_velocity := (player_pos - _last_player) / dt if _has_player_sample else Vector3.ZERO
	_last_player = player_pos
	_has_player_sample = true
	_step_shots(dt, trace, on_hit)
	_step_items(dt, player_pos, player_velocity, on_pickup, ground_height)
	_step_motes(dt)
	_step_flares(dt, player_pos)

func _step_shots(dt: float, trace: Callable, on_hit: Callable) -> void:
	for i in range(_shots.count - 1, -1, -1):
		var previous := _shots.positions[i]
		var step := minf(dt, _shots.lifetimes[i] - _shots.ages[i])
		var next := previous + _shots.velocities[i] * step
		var hit: Dictionary = trace.call(previous, next)
		if not hit.is_empty():
			shot_impacts += 1
			burst(hit.position, hit.water)
			flare(hit.position, Flare.HIT, 1.15 if _shots.kinds[i] == 0 else 0.85, 0.22)
			on_hit.call(hit, 7 if _shots.kinds[i] == 0 else 3)
			_shots.remove(i)
			continue
		_shots.ages[i] += dt
		if _shots.ages[i] >= _shots.lifetimes[i]:
			_shots.remove(i)
			continue
		_shots.positions[i] = next
	for i in _shots.count:
		var dir := _shots.velocities[i].normalized()
		var up := Vector3.RIGHT if absf(dir.y) > 0.99 else Vector3.UP
		# The real star flies along -Z; +Z is the tapered, faceted tail.
		var size := .72 if _shots.kinds[i] == 0 else .55
		var basis := Basis.looking_at(dir, up).scaled(Vector3.ONE * size)
		_shots.mesh.set_instance_transform(i, Transform3D(basis, _shots.positions[i]))
		_shots.mesh.set_instance_color(i, SHOT_COLORS[_shots.kinds[i]])
		var age := _shots.ages[i]
		_shots.mesh.set_instance_custom_data(i, Color(1., fposmod(_shots.seeds[i]+age*2.2,1.),
			minf(2.65,age*SHOT_SPEED), smoothstep(0.,.055,SHOT_LIFE-age)))
	_shots.publish_bounds()

func _step_items(dt: float, player: Vector3, player_velocity: Vector3, on_pickup: Callable,
		ground_height: Callable) -> void:
	for i in range(_items.count - 1, -1, -1):
		var age := _items.ages[i] + dt
		_items.ages[i] = age
		var pos := _items.positions[i]
		var offset := player - pos
		var distance := offset.length()
		if age >= 0.13 and distance <= MAGNET_RADIUS:
			_items.kinds[i] = 1
		if _items.kinds[i] == 1:
			# Carry the player's motion into the pursuit so an accelerating broom can collect it.
			var closing_speed := 13.0 + 2.7 * distance
			if distance < 0.43 + dt * closing_speed:
				pickups_collected += 1
				_items.remove(i)
				on_pickup.call()
				continue
			var desired := offset / distance * closing_speed + player_velocity.limit_length(180.0)
			_items.velocities[i] = _items.velocities[i].lerp(desired, 1.0 - exp(-13.0 * dt))
			_items.positions[i] = pos + _items.velocities[i] * dt
		elif age >= _items.lifetimes[i]:
			_items.remove(i)
		else:
			# Only rolling items sample terrain, on a staggered 5 Hz schedule.
			if not is_finite(_items.ground[i]) or (age < 2.0 and floori((age + _items.seeds[i])*5.0) != floori((age - dt + _items.seeds[i])*5.0)):
				_items.ground[i] = float(ground_height.call(pos)) + 0.44
			var velocity := _items.velocities[i]
			velocity.y -= 8.2 * dt
			pos += velocity * dt
			if pos.y <= _items.ground[i]:
				pos.y = _items.ground[i]
				velocity.y = -velocity.y * 0.24 if velocity.y < -1.25 else 0.0
				velocity.x *= exp(-8.0*dt)
				velocity.z *= exp(-8.0*dt)
			_items.velocities[i] = velocity
			_items.positions[i] = pos
	for i in _items.count:
		var age := _items.ages[i]
		var pos := _items.positions[i]
		pos.y += 0.053 * sin(age * 3.1 + _items.seeds[i] * TAU)
		var size := 0.215 * (0.65 + 0.35 * smoothstep(0.0, 0.16, age))
		var opacity := 1.0 if _items.kinds[i] == 1 else clampf(_items.lifetimes[i] - age, 0.0, 1.0)
		_items.mesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), pos))
		_items.mesh.set_instance_custom_data(i, Color(0.0, _items.seeds[i], 0.0, opacity))
	_items.publish_bounds()

func _step_motes(dt: float) -> void:
	for i in range(_motes.count - 1, -1, -1):
		_motes.ages[i] += dt
		if _motes.ages[i] >= _motes.lifetimes[i]:
			_motes.remove(i)
			continue
		var mist := _motes.kinds[i] == 2
		var velocity := _motes.velocities[i]
		velocity.y -= (0.19 if mist else 6.2) * dt
		_motes.velocities[i] = velocity
		_motes.positions[i] += velocity * dt
	for i in _motes.count:
		var t := _motes.ages[i] / _motes.lifetimes[i]
		var size := (0.055 + 0.075 * _motes.seeds[i]) * (1.0 - t * 0.48)
		if _motes.kinds[i] == 2:
			size = 0.13 + (0.18 + 0.25 * _motes.seeds[i]) * t
		_motes.mesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), _motes.positions[i]))
		_motes.mesh.set_instance_custom_data(i, Color(float(_motes.kinds[i]) * 0.5, _motes.seeds[i], t, 1.0))
	_motes.publish_bounds()


func _step_flares(dt: float, player: Vector3) -> void:
	if _flares.count == 0: return
	var attraction := 1.0 - exp(-7.0 * dt)
	var drag := exp(-4.0 * dt)
	for i in range(_flares.count - 1, -1, -1):
		var age := _flares.ages[i] + dt
		_flares.ages[i] = age
		if _flares.kinds[i] == Flare.POINT:
			var pos := _flares.positions[i]
			var velocity := _flares.velocities[i]
			if age > 0.22:
				var offset := player - pos
				var distance := offset.length()
				if distance < 0.6:
					_remove_flare(i)
					continue
				velocity = velocity.lerp(offset / maxf(distance, 0.001) * (16.0 + distance * 2.2), attraction)
			else:
				velocity *= drag
			_flares.velocities[i] = velocity
			_flares.positions[i] = pos + velocity * dt
		if age >= _flares.lifetimes[i]:
			_remove_flare(i)
	for i in _flares.count:
		var t := _flares.ages[i] / _flares.lifetimes[i]
		_flares.mesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * _sizes[i]), _flares.positions[i]))
		_flares.mesh.set_instance_custom_data(i, Color(float(_flares.kinds[i]) * 0.25, _flares.seeds[i], t, 1.0))
	_flares.publish_bounds()

func _remove_flare(i: int) -> void:
	_flares.remove(i)
	if i < _flares.count:
		_sizes[i] = _sizes[_flares.count]
