extends Node3D
## Pooled yokai drops: STG [P] and [点] tiles plus five keepsake materials. Everything is
## drawn through MultiMesh batches; glow comes from bright unshaded colour and Bloom.
const Models = preload("res://scripts/wild/wild_models.gd")
const Batch = preload("res://scripts/wild/wild_batch.gd")
enum Kind { SMALL_P, BIG_P, POINT, DEW, COIN, FLUFF, NECTAR, ECTOPLASM }
const ITEM_OF := {Kind.DEW: 12, Kind.COIN: 13, Kind.FLUFF: 14, Kind.NECTAR: 15, Kind.ECTOPLASM: 16}
const CAPACITY := 128
const TILE_MAGNET := 12.0
const KEEPSAKE_MAGNET := 7.0
const TILE_LIFE := 72.0
const KEEPSAKE_LIFE := 150.0

var positions := PackedVector3Array()
var velocities := PackedVector3Array()
var kinds := PackedByteArray()
var ages := PackedFloat32Array()
var seeds := PackedFloat32Array()
var ground := PackedFloat32Array()
var holds := PackedFloat32Array()
var homing := PackedByteArray()
var count := 0
var collected := 0
var _rng := RandomNumberGenerator.new()
var _batches: Array = []
var _pillars: Batch

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	# Packed arrays are values, so each one is sized by name.
	positions.resize(CAPACITY)
	velocities.resize(CAPACITY)
	ages.resize(CAPACITY)
	seeds.resize(CAPACITY)
	ground.resize(CAPACITY)
	holds.resize(CAPACITY)
	kinds.resize(CAPACITY)
	homing.resize(CAPACITY)
	_rng.randomize()
	_batches.append(Batch.new(self, "WildTiles", Models.tile(), 72))
	for kind in range(Kind.DEW, Kind.ECTOPLASM + 1):
		_batches.append(Batch.new(self, "WildDrop%d" % kind, Models.drop(kind), 16))
	_pillars = Batch.new(self, "DropPillars", Models.pillar(), 40, 2.5)

func clear() -> void:
	count = 0
	_draw()

func keepsake(kind: int) -> bool:
	return kind >= Kind.DEW

func spawn(at: Vector3, kind: int) -> void:
	if count >= CAPACITY:
		return
	var i := count
	count += 1
	var theta := _rng.randf_range(0.0, TAU)
	var out := Vector3(cos(theta), 0.0, sin(theta)) * _rng.randf_range(1.6, 3.4)
	positions[i] = at
	velocities[i] = out + Vector3.UP * _rng.randf_range(3.0, 4.6)
	kinds[i] = kind
	ages[i] = 0.0
	seeds[i] = _rng.randf()
	ground[i] = -INF
	holds[i] = 0.0
	homing[i] = 0

func _remove(i: int) -> void:
	count -= 1
	if i == count:
		return
	positions[i] = positions[count]
	velocities[i] = velocities[count]
	kinds[i] = kinds[count]
	ages[i] = ages[count]
	seeds[i] = seeds[count]
	ground[i] = ground[count]
	holds[i] = holds[count]
	homing[i] = homing[count]

## `collect(kind) -> bool` stores the item; false leaves it waiting (for a full bag).
func advance(dt: float, player: Vector3, player_velocity: Vector3, surface: Callable, collect: Callable) -> void:
	for i in range(count - 1, -1, -1):
		var kind := int(kinds[i])
		var age := ages[i] + dt
		ages[i] = age
		var pos := positions[i]
		var offset := player - pos
		var distance := offset.length()
		holds[i] = maxf(0.0, holds[i] - dt)
		var reach := KEEPSAKE_MAGNET if keepsake(kind) else TILE_MAGNET
		if homing[i] == 0 and age >= .35 and holds[i] <= 0.0 and distance <= reach:
			homing[i] = 1
		if homing[i] == 1:
			var closing := 12.0 + 2.6 * distance
			if distance < .5 + dt * closing:
				if collect.call(kind):
					collected += 1
					_remove(i)
					continue
				homing[i] = 0
				holds[i] = 4.0
				velocities[i] = -offset.normalized() * 2.5 + Vector3.UP * 2.0
				continue
			var desired := offset / maxf(distance, .001) * closing + player_velocity.limit_length(180.0)
			velocities[i] = velocities[i].lerp(desired, 1.0 - exp(-12.0 * dt))
			positions[i] = pos + velocities[i] * dt
			continue
		if age >= (KEEPSAKE_LIFE if keepsake(kind) else TILE_LIFE):
			_remove(i)
			continue
		if not is_finite(ground[i]) or floori(age * 4.0) != floori((age - dt) * 4.0):
			ground[i] = maxf(float(surface.call(pos)), 0.0) + (1.05 if keepsake(kind) else .44)
		var velocity := velocities[i]
		if keepsake(kind):
			# Keepsakes pop up, then float in place under their light column.
			velocity.y -= 7.0 * dt
			if pos.y + velocity.y * dt <= ground[i]:
				velocity.y = maxf(velocity.y, 0.0) * .3
				pos.y = lerpf(pos.y, ground[i], 1.0 - exp(-6.0 * dt))
			velocity.x *= exp(-3.0 * dt)
			velocity.z *= exp(-3.0 * dt)
		else:
			velocity.y -= 8.2 * dt
			if pos.y + velocity.y * dt <= ground[i]:
				pos.y = ground[i]
				velocity.y = -velocity.y * .24 if velocity.y < -1.25 else 0.0
				velocity.x *= exp(-8.0 * dt)
				velocity.z *= exp(-8.0 * dt)
		velocities[i] = velocity
		positions[i] = pos + velocity * dt
	_draw()

func _draw() -> void:
	for batch: Batch in _batches:
		batch.begin()
	_pillars.begin()
	for i in count:
		var kind := int(kinds[i])
		var age := ages[i]
		var seed_i := seeds[i]
		var pos := positions[i] + Vector3.UP * .06 * sin(age * 2.6 + seed_i * TAU)
		var grow := .6 + .4 * smoothstep(0.0, .2, age)
		var life := KEEPSAKE_LIFE if keepsake(kind) else TILE_LIFE
		var fade := 1.0 if homing[i] == 1 else clampf(life - age, 0.0, 1.0)
		var spin := Basis(Vector3.UP, age * 2.2 + seed_i * TAU)
		if kind <= Kind.POINT:
			var size := .44 if kind == Kind.BIG_P else (.27 if kind == Kind.SMALL_P else .25)
			_batches[0].push(Transform3D(spin.scaled(Vector3.ONE * size * grow * fade), pos), Color(kind, seed_i, 1, 0))
		else:
			var tilt := spin * Basis(Vector3.RIGHT, .25 * sin(age * 1.7 + seed_i * 5.0))
			_batches[kind - Kind.DEW + 1].push(Transform3D(tilt.scaled(Vector3.ONE * 1.4 * grow * fade), pos), Color(kind, seed_i, 1, 0))
			if homing[i] == 0:
				# The column rises from the ground through the floating keepsake.
				var foot := positions[i] - Vector3.UP * 1.05
				if is_finite(ground[i]):
					foot.y = ground[i] - 1.05
				_pillars.push(Transform3D(Basis.from_scale(Vector3(.55, 3.2, .55)), foot), Color(kind, seed_i, fade * smoothstep(.2, .8, age), 0))
	for batch: Batch in _batches:
		batch.finish()
	_pillars.finish()
