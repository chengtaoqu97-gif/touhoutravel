extends Node3D
## Positions stay in world space. Batch removal swaps the complete per-shot record.
const Batch = preload("res://scripts/combat/combat_pool.gd").Batch
const HIT_RADIUS := .22
const GRAZE_RADIUS := 2.05
const NEAR_RADIUS := 3.6
const ICE := preload("res://boss/ice.gdshader")
enum Kind { LANCE, FLAKE, ORB, FROZEN, HAIL, PLAYER, RED, BLUE, GREEN, GOLD, PURPLE, PEARL, INDIGO, GUIDED, MOON }
var boundary_frozen := false
var nearby_fire := false
var enemy: Batch
var friendly: Batch
var distant: MultiMesh
var threat_weights := PackedFloat32Array()
# Lake reflections use their own camera. Never draw a second copy of the
# camera-culled combat field into that half-resolution viewport.
const PROJECTILE_LAYER := 1 << 9
var rng := RandomNumberGenerator.new()
var _cancel_at := Vector3.ZERO
var _cancel_radius := -1.0
var cancel_sink: Callable

static func radius_of(kind: int) -> float:
	match kind:
		Kind.GUIDED: return .78
		Kind.ORB, Kind.FROZEN: return .48
		Kind.MOON: return .42
		Kind.LANCE, Kind.HAIL: return .28
		Kind.PLAYER: return .22
		_: return .36

func _ready() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 12
	sphere.rings = 7
	enemy = Batch.new(self,"EnemyIce",0,1024,ICE,sphere)
	threat_weights.resize(1024)
	threat_weights.fill(0.0)
	friendly = Batch.new(self,"PlayerIce",0,48,ICE,sphere)

	# Keep the original silhouette near the camera. A second, lighter
	# instance stream shares the shader and has no simulation of its own.
	var far_shape := sphere.duplicate() as SphereMesh
	far_shape.radial_segments = 8
	far_shape.rings = 4
	far_shape.material = enemy.mesh.mesh.material
	distant = MultiMesh.new()
	distant.transform_format = MultiMesh.TRANSFORM_3D
	distant.use_custom_data = true
	distant.mesh = far_shape
	distant.instance_count = enemy.mesh.instance_count
	distant.visible_instance_count = 0
	var renderer := MultiMeshInstance3D.new()
	renderer.multimesh = distant
	renderer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(renderer)
	for stream in [renderer, $EnemyIce, $PlayerIce]:
		stream.layers = PROJECTILE_LAYER

func clear_enemy() -> void:
	distant.visible_instance_count = 0
	nearby_fire = false
	boundary_frozen = false
	enemy.count = 0
	enemy.publish_bounds()

func _remove_enemy(i: int) -> void:
	var last := enemy.count - 1
	enemy.remove(i)
	if i < last and last < threat_weights.size():
		threat_weights[i] = threat_weights[last]

## Clears bullets around a point once the current step has finished iterating.
func request_cancel(at: Vector3, radius: float) -> void:
	_cancel_at = at
	_cancel_radius = maxf(_cancel_radius, radius)

func _apply_cancel() -> void:
	var spots := PackedVector3Array()
	var r2 := _cancel_radius * _cancel_radius
	for i in range(enemy.count-1,-1,-1):
		if enemy.positions[i].distance_squared_to(_cancel_at) <= r2:
			if spots.size() < 260: spots.append(enemy.positions[i])
			_remove_enemy(i)
	_cancel_radius = -1.0
	if cancel_sink.is_valid() and not spots.is_empty(): cancel_sink.call(spots)

func emit(at: Vector3, direction: Vector3, speed: float, kind: int, curve: float = 0.) -> void:
	var i := enemy.add(at,direction.normalized()*clampf(speed,8.,28.),kind,9.2,rng.randf())
	if i >= 0:
		enemy.ground[i] = curve # Signed turn rate; grazed state lives in seed's integer part.
		if i < threat_weights.size():
			threat_weights[i] = 0.0

func freeze_orbs() -> void:
	for i in enemy.count:
		if enemy.kinds[i] == Kind.ORB:
			enemy.kinds[i] = Kind.FROZEN
			enemy.velocities[i] = Vector3.ZERO

func thaw_orbs() -> void:
	# Release frozen Perfect Freeze orbs at readable Touhou speed with planar-biased scatter
	# (keeping 3D sky spectacle while forming clean weaveable lanes at player altitude).
	var k := 0
	for i in enemy.count:
		if enemy.kinds[i] == Kind.FROZEN:
			var angle := fposmod(float(k) * 2.399963 + rng.randf_range(-0.18, 0.18), TAU)
			# 65% gentle planar lanes, 35% elevated/lower spectacle arcs
			var y := rng.randf_range(-0.14, 0.14) if (k % 3 != 0) else rng.randf_range(-0.46, 0.46)
			var planar := sqrt(maxf(0.05, 1.0 - y * y))
			enemy.kinds[i] = Kind.ORB
			enemy.velocities[i] = Vector3(planar * cos(angle), y, planar * sin(angle)) * 9.2
			k += 1

func step_enemy(dt: float, last: Vector3, player: Vector3, encounter: Node) -> void:
	# The broad phase bounds the *entire* relative sweep, including a fast
	# broom pass. Only close bullets require the exact time of closest approach.
	var reach := NEAR_RADIUS + .78 + last.distance_to(player) + 28.0 * dt
	var reach_squared := reach * reach
	var guidance := 1.0 - exp(-1.15 * dt)
	for i in range(enemy.count-1,-1,-1):
		var start := enemy.positions[i]
		var velocity := enemy.velocities[i]
		var kind := int(enemy.kinds[i])
		if not boundary_frozen:
			if enemy.ground[i] != 0.0:
				velocity = velocity.rotated(Vector3.UP, enemy.ground[i] * dt)
			if kind == Kind.GUIDED and enemy.ages[i] < 1.25:
				velocity = velocity.normalized().slerp(start.direction_to(player), guidance) * velocity.length()
		var end := start if boundary_frozen else start + velocity * dt
		var from := start - last
		if from.length_squared() <= reach_squared:
			var delta := end - player - from
			var t := clampf(-from.dot(delta) / maxf(.000001, delta.length_squared()), 0., 1.)
			var distance := (from + delta * t).length_squared()
			var bullet_r := radius_of(kind)
			# Authentic Touhou white-core lethal hitbox (~48% of visual radius); colored rim is grazeable!
			var hit_r := HIT_RADIUS + bullet_r * .48
			var graze_r := GRAZE_RADIUS + bullet_r * .62
			var near_r := NEAR_RADIUS + bullet_r
			nearby_fire = nearby_fire or distance <= near_r * near_r
			if distance <= hit_r * hit_r:
				_remove_enemy(i)
				encounter.strike()
				if not encounter.active: break
				continue
			if distance <= graze_r * graze_r and enemy.seeds[i] < 1.:
				enemy.seeds[i] += 1.
				encounter.graze()
		enemy.positions[i] = end
		enemy.velocities[i] = velocity
		enemy.ages[i] += dt
		if enemy.ages[i] > enemy.lifetimes[i] or end.y < -.8:
			_remove_enemy(i)
	if _cancel_radius > 0.: _apply_cancel()
	draw_batch(enemy)

func moonshot(origin: Vector3, direction: Vector3) -> bool:
	return friendly.add(origin,direction*35.,Kind.MOON,3.8,rng.randf())>=0

func volley(origin: Vector3, direction: Vector3, up: Vector3) -> bool:
	# Atomic reservation: don't charge for a partial or missing volley.
	if friendly.positions.size() - friendly.count < 5: return false
	for i in range(-2,3):
		friendly.add(origin,direction.rotated(up,i*.093)*48.,Kind.PLAYER,3.2,rng.randf())
	return true

func step_friendly(dt: float, combat: Node) -> void:
	for i in range(friendly.count-1,-1,-1):
		var start := friendly.positions[i]
		var velocity := friendly.velocities[i]
		var closest := .90
		var steer := velocity.normalized()
		for target in combat.ice_targets():
			var offset: Vector3 = combat.target_point(target)-start
			if offset.length_squared() > 55.*55.: continue
			var alignment := velocity.normalized().dot(offset.normalized())
			if alignment > closest:
				closest = alignment
				steer = offset.normalized()
		var moon := friendly.kinds[i]==Kind.MOON
		velocity = velocity.normalized().slerp(steer,1.-exp(-(3.3 if moon else 1.7)*dt))*(35. if moon else 48.)
		var end := start+velocity*dt
		var hit: Dictionary = combat.trace_shot(start,end)
		if not hit.is_empty():
			combat._hit(hit,32 if moon else 14)
			combat.pool.burst(hit.position,true,true)
			combat.pool.flare(hit.position, combat.pool.Flare.HIT, 1.65 if moon else 1.2, 0.26)
			combat._sound("shatter")
			friendly.remove(i)
			continue
		friendly.ages[i] += dt
		if friendly.ages[i] >= friendly.lifetimes[i]:
			friendly.remove(i)
			continue
		friendly.positions[i] = end
		friendly.velocities[i] = velocity
	draw_batch(friendly)

func draw_batch(batch: Batch) -> void:
	var split := batch == enemy
	var camera := get_viewport().get_camera_3d()
	var cull := split and batch.count >= 32 and camera != null and camera.projection == Camera3D.PROJECTION_PERSPECTIVE
	var view := Transform3D.IDENTITY
	var slope := Vector2.ZERO
	var padding := Vector2.ZERO
	var lod_depth := INF
	if cull:
		view = camera.get_camera_transform().affine_inverse()
		var projection := camera.get_camera_projection()
		slope = Vector2(1.0 / projection.x.x, 1.0 / projection.y.y)
		# Account for projected radius, recoil and the FOV kick applied after simulation.
		padding = Vector2(sqrt(1.0 + slope.x * slope.x), sqrt(1.0 + slope.y * slope.y)) * 1.6
		slope *= 1.18
		lod_depth = get_viewport().get_visible_rect().size.y * projection.y.y / 60.0
	var near_count := 0
	var far_count := 0
	var bounds := AABB()
	for i in batch.count:
		var pos := batch.positions[i]
		var far_lod := false
		if cull:
			var eye := view * pos
			var depth := -eye.z
			if depth < -1.6 or absf(eye.x) > depth * slope.x + padding.x or absf(eye.y) > depth * slope.y + padding.y:
				continue
			far_lod = depth > lod_depth
		var kind := int(batch.kinds[i])
		var basis := Basis.IDENTITY
		if kind <= Kind.FLAKE or kind == Kind.HAIL or kind == Kind.PLAYER or kind == Kind.MOON:
			var dir := batch.velocities[i].normalized()
			if not dir.is_zero_approx():
				basis = Basis.looking_at(dir, Vector3.RIGHT if absf(dir.y) > .98 else Vector3.UP)
		if near_count + far_count == 0:
			bounds.position = pos
		else:
			bounds = bounds.expand(pos)
		var stream := distant if far_lod else batch.mesh
		var index := far_count if far_lod else near_count
		var spawn_t := clampf(batch.ages[i] / 0.18, 0.0, 1.0)
		var threat := threat_weights[i] if (split and i < threat_weights.size()) else 1.0
		stream.set_instance_transform(index, Transform3D(basis, pos))
		stream.set_instance_custom_data(index, Color(kind / 15., fposmod(batch.seeds[i], 1.), spawn_t, threat))
		if far_lod:
			far_count += 1
		else:
			near_count += 1
	if near_count > 0: batch.mesh.custom_aabb = bounds.grow(1.5)
	batch.mesh.visible_instance_count = near_count
	if split:
		if far_count > 0: distant.custom_aabb = bounds.grow(1.5)
		distant.visible_instance_count = far_count
