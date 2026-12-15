extends Node3D
## 华彩乱战. Stable slots per salvo; damage and visuals share the same flight.
## A full burst retires before the next cooldown. No per-shot nodes or lights.
const Trace = preload("res://scripts/combat/combat_trace.gd")
const Field = preload("res://scripts/boss/ice_field.gd")
const COOLDOWN := 4.5
const DURATION := 0.9
const WAVES := 14
const LANES := 9
const STEP := DURATION / WAVES
const CAPACITY := WAVES * LANES
const RANGE := 108.0
const TRIS_PER_SHOT := 90
const COLORS := [Color("#ff2a4e"), Color("#ff8522"), Color("#ffda17"),
	Color("#36ef6f"), Color("#00dee9"), Color("#526bff"), Color("#ce44ff")]

class Track:
	var actor: Node3D
	var boss: bool
	var radius: float
	var previous: Vector3
	var at: Vector3
	var reach_sq: float
	var hits := 0

var combat: Node
var cooldown := 0.0
var count := 0
var casting := false
var elapsed := 0.0
var batch := MultiMesh.new()
var _audio := AudioStreamPlayer.new()
var _rng := RandomNumberGenerator.new()
var _wave := 0
var _origins := PackedVector3Array()
var _speeds := PackedVector3Array()
var _expires := PackedFloat32Array()
var _axes: Array[Basis] = []
var _tracked := {}
var _near: Array[Track] = []

func _ready() -> void:
	_origins.resize(CAPACITY)
	_speeds.resize(CAPACITY)
	_expires.resize(CAPACITY)
	_axes.resize(CAPACITY)
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.mesh = _rainbow_mesh()
	batch.instance_count = CAPACITY
	batch.visible_instance_count = 0
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/combat/rainbow_rush.gdshader")
	var renderer := MultiMeshInstance3D.new()
	renderer.multimesh = batch
	renderer.layers = Field.PROJECTILE_LAYER
	renderer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	renderer.material_override = material
	add_child(renderer)
	_audio.stream = _synthesize()
	add_child(_audio)

# Both bodies use the same watertight topology. Orb normals are smooth; the
# five-point star's alternate shoulders and face normals are stored separately.
# UV.x is the gem's XY morph amount, UV2 stores its octahedral facet normal.
static func _body_ring(i: int, tier: int) -> Vector3:
	if tier == 0: return Vector3.FORWARD
	if tier == 4: return Vector3.BACK
	var z := (tier - 2) * 0.55
	var angle := TAU * i / 10.0
	var radius := sqrt(1.0 - z * z)
	return Vector3(sin(angle) * radius, cos(angle) * radius, z)

static func _star_radius(i: int, p: Vector3) -> float:
	var notch := 1.0 if i % 2 == 0 else 0.46
	return notch * (1.0 - absf(p.z) * 0.28)

static func _body_face(mesh: SurfaceTool, points: PackedVector3Array, weights: Vector3) -> void:
	# SurfaceTool uses Godot's clockwise outside winding.
	var a := points[0] * Vector3(weights.x, weights.x, 0.57)
	var b := points[1] * Vector3(weights.y, weights.y, 0.57)
	var c := points[2] * Vector3(weights.z, weights.z, 0.57)
	var facet := (c - a).cross(b - a).normalized().octahedron_encode()
	for j in 3:
		mesh.set_normal(points[j])
		mesh.set_uv(Vector2(weights[j], 0.0))
		mesh.set_uv2(facet)
		mesh.add_vertex(points[j])

static func _tail_ring(i: int, ring: int) -> Vector3:
	if ring == 3: return Vector3.BACK
	var f := [0.0, 0.32, 0.67]
	var width := [1.0, 0.57, 0.23]
	var angle := TAU * i / 6.0 + ring * 0.17
	var radius: float = width[ring]
	return Vector3(radius * sin(angle), radius * cos(angle), f[ring])

static func _tail_face(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	# Cross section stays hexagonal; store the facet's outward unit vector.
	var normal := (c - a).cross(b - a)
	normal.z = 0.0
	normal = normal.normalized()
	for p: Vector3 in [a, b, c]:
		mesh.set_normal(normal)
		mesh.set_uv(Vector2(p.z, 1.0))
		mesh.set_uv2(Vector2.ZERO)
		mesh.add_vertex(p)

static func _rainbow_mesh() -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Tail first so the opaque centre of each shell covers its join.
	for i in 6:
		for ring in 3:
			var a := _tail_ring(i, ring)
			var b := _tail_ring(i + 1, ring)
			var c := _tail_ring(i, ring + 1)
			var d := _tail_ring(i + 1, ring + 1)
			_tail_face(mesh, a, b, c)
			if ring != 2: _tail_face(mesh, b, d, c)
	for i in 10:
		for tier in 4:
			var a := _body_ring(i, tier)
			var b := _body_ring(i + 1, tier)
			var c := _body_ring(i, tier + 1)
			var d := _body_ring(i + 1, tier + 1)
			var w := Vector4(_star_radius(i, a), _star_radius(i + 1, b),
				_star_radius(i, c), _star_radius(i + 1, d))
			if tier != 0: _body_face(mesh, PackedVector3Array([a, b, c]), Vector3(w.x,w.y,w.z))
			if tier != 3: _body_face(mesh, PackedVector3Array([b, d, c]), Vector3(w.y,w.w,w.z))
	return mesh.commit()

func configure(owner_combat: Node) -> void:
	combat = owner_combat
	cancel()
	cooldown = 0.0

func cancel() -> void:
	_audio.stop()
	casting = false
	_wave = 0
	elapsed = 0.0
	count = 0
	_near.clear()
	_tracked.clear()
	batch.visible_instance_count = 0

func ready_to_cast() -> bool:
	var pack: RefCounted = combat.stage.pack
	return cooldown <= 0.000001 and pack.rainbow_unlocked and pack.is_skill_equipped("rainbow")

func cast() -> void:
	if not ready_to_cast(): return
	cancel()
	cooldown = COOLDOWN
	casting = true
	if combat.stage.audio_enabled: _audio.play()
	_track(0.0)
	_launch()

# The same motion drives the casting hand, the Hakkero and the moving fan.
func sweep() -> float:
	return 0.32 * sin(elapsed * TAU * 1.5 / DURATION)

func _launch() -> void:
	var frame: Transform3D = combat.muzzle
	var phase := float(_wave) * TAU * 1.5 / WAVES
	for lane in LANES:
		var slot := _wave * LANES + lane
		var side := (lane - 4) * 0.135
		var yaw := side + 0.078 * sin(phase) + _rng.randf_range(-0.017, 0.017)
		var pitch := 0.094 * sin(phase + side * 7.0) + _rng.randf_range(-0.028, 0.028)
		if lane == 4: # The middle thread stays on the aimed point.
			yaw = _rng.randf_range(-0.004, 0.004)
			pitch = _rng.randf_range(-0.004, 0.004)
		var axes := frame.basis * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
		var speed := 102.0 if lane == 4 else _rng.randf_range(92.0, 116.0)
		_origins[slot] = frame.origin
		_axes[slot] = axes
		_speeds[slot] = -axes.z * speed
		# A straight path needs only one static scenery query, not one per frame.
		var block: Dictionary = combat.terrain.solid_hit(frame.origin, frame.origin - axes.z * RANGE, true)
		var reach: float = RANGE if block.is_empty() else frame.origin.distance_to(block.position)
		_expires[slot] = reach / speed
	_wave += 1
	combat.pulse = 1.0
	combat.peaceful = 0.0

# Capture movement once per target per frame, not per bullet. A bit per wave
# caps point-blank damage without preventing a salvo from clearing a group.
func _track(dt: float) -> void:
	_near.clear()
	var boss: Node = combat.current_boss()
	for actor: Node3D in combat.ice_targets():
		var at: Vector3 = combat.target_point(actor)
		if at.distance_squared_to(combat.muzzle.origin) > 190.0 * 190.0: continue
		var id := actor.get_instance_id()
		var item: Track = _tracked.get(id)
		if item == null:
			item = Track.new()
			item.actor = actor
			item.boss = boss.active and actor == boss.actor
			item.radius = 0.62
			if item.boss:
				item.radius = combat.boss_hit_radius(boss)
			elif actor.get("hit_radius") != null:
				item.radius = float(actor.hit_radius) + 0.14
			elif actor.get("chest_id") != null:
				item.radius = 0.68 if actor.get("orbit_radius") != null else 0.72
			item.at = at
			_tracked[id] = item
		item.previous = item.at
		item.at = at
		var reach := item.radius + 116.0 * dt + at.distance_to(item.previous)
		item.reach_sq = reach * reach
		_near.append(item)

func _strike(a: Vector3, b: Vector3, start: float, end: float, wave: int) -> bool:
	var nearest: Track = null
	var best := 1.000001
	for item in _near:
		if a.distance_squared_to(item.previous) > item.reach_sq: continue
		var motion := item.at - item.previous
		var fraction := Trace.ellipsoid_fraction(a, b - a - motion * (end - start),
			item.previous + motion * start, Vector3.ONE / item.radius)
		if fraction < best:
			best = fraction
			nearest = item
	if not nearest: return false
	var mask := 1 << wave
	if not (nearest.hits & mask) and is_instance_valid(nearest.actor):
		nearest.hits |= mask
		if nearest.boss:
			var boss: Node = combat.current_boss()
			if boss.active and boss.actor == nearest.actor:
				combat._hit({"boss": true, "position": a.lerp(b, best)}, 6)
		else:
			combat._damage_node_directly(nearest.actor, 18)
	return true

func advance(dt: float) -> void:
	cooldown = maxf(0.0, cooldown - dt)
	if _audio.playing and not combat.stage.audio_enabled: _audio.stop()
	if dt <= 0.0 or (not casting and count == 0): return
	var previous := elapsed
	elapsed += dt
	while casting and _wave < WAVES and _wave * STEP <= elapsed:
		_launch()
	if elapsed >= DURATION - 0.000001: casting = false
	_track(dt)
	var bounds := AABB()
	var used := 0
	var trail := 1.4 if combat.stage.mobile or combat.stage.low else 2.25
	for slot in _wave * LANES:
		var limit := _expires[slot]
		if limit <= 0.0: continue
		@warning_ignore("integer_division")
		var wave := slot / LANES
		var age := elapsed - wave * STEP
		var t0 := maxf(0.0, previous - wave * STEP)
		var t1 := minf(age, limit)
		var a := _origins[slot] + _speeds[slot] * t0
		var b := _origins[slot] + _speeds[slot] * t1
		if _strike(a, b, 1.0 - (age - t0) / dt, 1.0 - (age - t1) / dt, wave):
			# Defeating a boss may synchronously enter dialogue and cancel us.
			if _wave == 0: return
			_expires[slot] = 0.0
			continue
		if age >= limit:
			_expires[slot] = 0.0
			continue
		if used == 0: bounds.position = b
		else: bounds = bounds.expand(b)
		batch.set_instance_transform(used, Transform3D(_axes[slot], b))
		batch.set_instance_color(used, COLORS[(slot + wave) % 7])
		batch.set_instance_custom_data(used, Color(float(slot % 2), fposmod(1.5 * age + slot * 0.31, 1.0),
			minf(trail, age * 92.0), smoothstep(0.0, 0.055, limit - age)))
		used += 1
	if used > 0: batch.custom_aabb = bounds.grow(2.65)
	count = used
	batch.visible_instance_count = count
	if not casting and count == 0:
		_near.clear()
		_tracked.clear()

# One short original PCM clip, synthesized once. A bright sliding attack and
# alternating glass harmonics tick in sync with all fourteen salvos.
static func _synthesize() -> AudioStreamWAV:
	const RATE := 22050
	const NOTES := [880.0, 1108.73, 1318.51, 1479.98, 1760.0, 1479.98, 1318.51]
	var pcm := PackedByteArray()
	var samples := ceili((DURATION + 0.09) * RATE)
	pcm.resize(2 * samples)
	for i in samples:
		var t := float(i) / RATE
		var j := mini(WAVES - 1, floori(t / STEP))
		var x := t - STEP * j
		var hz: float = NOTES[j % 7]
		var env := smoothstep(0.0, 0.0015, x) * exp(-x * 57.0)
		if j < WAVES - 1: env *= 1.0 - smoothstep(STEP - 0.005, STEP, x)
		var tone := TAU * hz * x
		var ping := sin(tone + 4.5 * (1.0 - exp(-180.0 * x))) + 0.24 * sin(2.01 * tone)
		pcm.encode_s16(2 * i, roundi(7500.0 * env * ping))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.data = pcm
	return clip
