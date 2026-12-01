extends MultiMeshInstance3D
## A bounded CPU pool of water droplets. One mesh, no particle textures or
## collision bodies. The wake itself is drawn by the water shaders.

const WATER_LAYER := 2
const MOBILE_LIMIT := 24
const DESKTOP_LIMIT := 48
const PAIR_LIMIT := 4
const BASE_LIFETIME := .52
const GRAVITY := 14.0

var _points := PackedVector3Array()
var _velocities := PackedVector3Array()
var _remaining := PackedFloat32Array()
var _lifetimes := PackedFloat32Array()
var _sizes := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()
var _next_slot := 0
var _spawn_budget := 0.0
var _previous_origin := Vector3.ZERO
var _was_spraying := false

func configure(compact: bool) -> void:
	var capacity := MOBILE_LIMIT if compact else DESKTOP_LIMIT
	var drop := SphereMesh.new()
	drop.radial_segments = 5
	drop.rings = 2
	var toon := StandardMaterial3D.new()
	toon.vertex_color_use_as_albedo = true
	toon.vertex_color_is_srgb = true
	toon.albedo_color = Color(0.86, 0.96, 1.0)
	toon.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	toon.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	toon.roughness = .59
	drop.material = toon
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = drop
	batch.instance_count = capacity
	batch.visible_instance_count = 0
	multimesh = batch
	layers = WATER_LAYER
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The active pool updates its own tight culling bounds.
	_points.resize(capacity)
	_velocities.resize(capacity)
	_remaining.resize(capacity)
	_lifetimes.resize(capacity)
	_sizes.resize(capacity)
	_rng.seed = 655761
	clear_spray()

func clear_spray() -> void:
	_remaining.fill(0.0)
	_next_slot = 0
	_spawn_budget = 0.0
	_was_spraying = false
	if multimesh:
		multimesh.visible_instance_count = 0

func update_spray(dt: float, rider: Vector3, velocity: Vector3, contact: float) -> void:
	if not multimesh:
		return
	var step := minf(dt, .09)
	var planar := Vector3(velocity.x, 0.0, velocity.z)
	var speed := planar.length()
	var power := contact * smoothstep(4.0, 12.0, speed)
	if power > .06 and step > .0:
		var budget_rate := lerpf(12.0, 48.0, smoothstep(6.0, 126.0, speed)) * power
		_spawn_budget = minf(float(PAIR_LIMIT) + .99, _spawn_budget + step * budget_rate)
		var pairs := mini(PAIR_LIMIT, floori(_spawn_budget))
		_spawn_budget -= float(pairs)
		if pairs > 0:
			var previous := _previous_origin if _was_spraying else rider
			if rider.distance_squared_to(previous) > (speed * step + 9.0) ** 2.0:
				clear_spray()
				previous = rider
			var forward := planar / speed
			for pair in pairs:
				var origin := previous.lerp(rider, (float(pair) + .62) / float(pairs))
				_emit_pair(origin, forward, power, speed)
	else:
		_spawn_budget = 0.0
	_previous_origin = rider
	_was_spraying = power > .06
	_advance_pool(step)

func _emit_pair(rider: Vector3, forward: Vector3, power: float, speed: float) -> void:
	var lateral := Vector3(-forward.z, 0.0, forward.x)
	var jet := smoothstep(5.0, 150.0, speed)
	for side: float in [-1.0, 1.0]:
		var index := _next_slot
		_next_slot = (index + 1) % _points.size()
		var origin := Vector3(rider.x, .038, rider.z) - forward * _rng.randf_range(.55, 1.8)
		_points[index] = origin + lateral * side * _rng.randf_range(.40, .95)
		_velocities[index] = lateral * side * _rng.randf_range(2.0, 5.9) * lerpf(.7, 1.35, jet) +			+ Vector3.UP * _rng.randf_range(1.85, 4.25) * lerpf(.64, 1.0, power) +			- forward * _rng.randf_range(.45, 4.8) * lerpf(.6, 1.4, jet)
		_lifetimes[index] = _rng.randf_range(.66, 1.35) * BASE_LIFETIME
		_remaining[index] = _lifetimes[index]
		_sizes[index] = _rng.randf_range(.035, .125) * lerpf(.58, 1.0, power)

func _advance_pool(step: float) -> void:
	var visible_count := 0
	var bounds := AABB()
	var resistance := exp(-step * 3.6)
	var local_origin := global_position
	for index in _remaining.size():
		var remaining := _remaining[index] - step
		_remaining[index] = remaining
		if remaining <= 0.0:
			continue
		var movement := _velocities[index]
		movement.x *= resistance
		movement.z *= resistance
		movement.y -= GRAVITY * step
		var point := _points[index] + movement * step
		if point.y < .025:
			_remaining[index] = 0.0
			continue
		_velocities[index] = movement
		_points[index] = point

		var drop_size := _sizes[index] * smoothstep(.0, .37, remaining / _lifetimes[index])
		var stretch := 1.33 + absf(movement.y) * .27
		var shape := Basis.from_scale(Vector3(drop_size, drop_size * stretch, drop_size))
		var local_point := point - local_origin
		multimesh.set_instance_transform(visible_count, Transform3D(shape, local_point))
		var sheen := float(index % 7) / 6.0
		multimesh.set_instance_color(visible_count, Color(.61 + sheen * .26, .78 + sheen * .19, .98))
		bounds = bounds.expand(local_point) if visible_count > 0 else AABB(local_point, Vector3.ZERO)
		visible_count += 1
	if visible_count > 0:
		multimesh.custom_aabb = bounds.grow(.22)
	multimesh.visible_instance_count = visible_count
