extends Node3D
## Positions stay in world space. Batch removal swaps the complete per-shot record.
const Batch = preload("res://scripts/combat/combat_pool.gd").Batch
const HIT_RADIUS := .24
const GRAZE_RADIUS := 2.15
const NEAR_RADIUS := 3.6
const ICE := preload("res://boss/ice.gdshader")
enum Kind { LANCE, FLAKE, ORB, FROZEN, HAIL, PLAYER, RED, BLUE, GREEN, GOLD, PURPLE, PEARL, INDIGO, GUIDED, MOON }
var boundary_frozen := false
var nearby_fire := false
var enemy: Batch
var friendly: Batch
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
	friendly = Batch.new(self,"PlayerIce",0,48,ICE,sphere)

func clear_enemy() -> void:
	nearby_fire = false
	boundary_frozen = false
	enemy.count = 0
	enemy.publish_bounds()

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
			enemy.remove(i)
	_cancel_radius = -1.0
	if cancel_sink.is_valid() and not spots.is_empty(): cancel_sink.call(spots)

func emit(at: Vector3, direction: Vector3, speed: float, kind: int, curve: float = 0.) -> void:
	var i := enemy.add(at,direction.normalized()*clampf(speed,8.,28.),kind,9.2,rng.randf())
	if i >= 0:
		enemy.ground[i] = curve # Signed turn rate; grazed state lives in seed's integer part.

func freeze_orbs() -> void:
	for i in enemy.count:
		if enemy.kinds[i] == Kind.ORB:
			enemy.kinds[i] = Kind.FROZEN
			enemy.velocities[i] = Vector3.ZERO

func thaw_orbs() -> void:
	for i in enemy.count:
		if enemy.kinds[i] == Kind.FROZEN:
			var y := rng.randf_range(-.52,.52)
			var angle := rng.randf()*TAU
			var planar := sqrt(1.-y*y)
			enemy.kinds[i] = Kind.ORB
			enemy.velocities[i] = Vector3(planar*cos(angle),y,planar*sin(angle))*13.2

func step_enemy(dt: float, last: Vector3, player: Vector3, encounter: Node) -> void:
	var torso_offset := Vector3(0.0, 0.34, 0.0)
	for i in range(enemy.count-1,-1,-1):
		var start := enemy.positions[i]
		var velocity := enemy.velocities[i].rotated(Vector3.UP,enemy.ground[i]*dt)
		var kind := int(enemy.kinds[i])
		if boundary_frozen:
			velocity=enemy.velocities[i]
		elif kind==Kind.GUIDED and enemy.ages[i]<1.8:
			velocity=velocity.normalized().slerp(start.direction_to(player),1.-exp(-1.15*dt))*velocity.length()
		var end := start if boundary_frozen else start+velocity*dt
		var from := start-last
		var delta := end-player-from
		var t := clampf(-from.dot(delta)/maxf(.000001,delta.length_squared()),0.,1.)
		var waist_d2 := (from+delta*t).length_squared()
		# Also check upper torso center so 3D bullets hitting Marisa's chest register cleanly.
		var from_up := start-(last+torso_offset)
		var delta_up := end-(player+torso_offset)-from_up
		var t_up := clampf(-from_up.dot(delta_up)/maxf(.000001,delta_up.length_squared()),0.,1.)
		var distance := minf(waist_d2, (from_up+delta_up*t_up).length_squared())
		var bullet_r := radius_of(kind)
		var hit_r := HIT_RADIUS + bullet_r * .80
		var graze_r := GRAZE_RADIUS + bullet_r * .65
		var near_r := NEAR_RADIUS + bullet_r
		nearby_fire = nearby_fire or distance <= near_r * near_r
		if distance <= hit_r * hit_r:
			enemy.remove(i)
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
			enemy.remove(i)
	if _cancel_radius > 0.: _apply_cancel()
	draw_batch(enemy)

func moonshot(origin: Vector3, direction: Vector3) -> bool:
	return friendly.add(origin,direction*35.,Kind.MOON,3.8,rng.randf())>=0

func volley(origin: Vector3, direction: Vector3, up: Vector3) -> void:
	for i in range(-2,3):
		friendly.add(origin,direction.rotated(up,i*.093)*48.,Kind.PLAYER,3.2,rng.randf())

func step_friendly(dt: float, combat: Node) -> void:
	for i in range(friendly.count-1,-1,-1):
		var start := friendly.positions[i]
		var velocity := friendly.velocities[i]
		var closest := .90
		var steer := velocity.normalized()
		for target in combat.ice_targets():
			var offset: Vector3 = target.global_position-start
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
	for i in batch.count:
		var dir := batch.velocities[i].normalized()
		var basis := Basis.IDENTITY if dir.is_zero_approx() else Basis.looking_at(dir,Vector3.RIGHT if absf(dir.y)>.98 else Vector3.UP)
		batch.mesh.set_instance_transform(i,Transform3D(basis,batch.positions[i]))
		batch.mesh.set_instance_custom_data(i,Color(batch.kinds[i]/15.,fposmod(batch.seeds[i],1.),0.,1.))
	batch.publish_bounds()
