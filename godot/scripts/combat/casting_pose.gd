extends RefCounted
## Additive pose in the imported +Z-facing model frame. Only the casting arm
## follows the reticle. The existing feet, support arm and secondary animation
## are still solved by locomotion after the spine offset.

var strength := 0.0
var brace := 0.0
var _target_strength := 0.0
var _target_brace := 0.0
var _world_aim := Vector3.FORWARD
var _yaw := 0.0
var _pitch := 0.0

func request(world_direction: Vector3, amount: float, bracing: float) -> void:
	if world_direction.is_finite() and world_direction.length_squared() > 0.0001:
		_world_aim = world_direction.normalized()
	_target_strength = clampf(amount, 0.0, 1.0)
	_target_brace = clampf(bracing, 0.0, 1.0)

func advance(dt: float, rig_frame: Basis) -> void:
	strength = move_toward(strength, _target_strength, dt * (8.0 if strength < _target_strength else 4.8))
	brace = move_toward(brace, _target_brace, dt * 5.8)
	if strength <= 0.0:
		_yaw = 0.0
		_pitch = 0.0
		return
	var aim := (rig_frame.inverse() * _world_aim).normalized()
	var yaw := atan2(aim.x, aim.z)
	if aim.z < -0.8:
		yaw = -1.73
	elif absf(aim.x) + absf(aim.z) < 0.002:
		yaw = _yaw
	# Beyond shoulder reach the muzzle can still turn toward the reticle
	# while the arm stays beside the body. Bound the sweep even on camera cuts.
	_yaw = move_toward(_yaw, clampf(yaw, -1.73, 0.67), dt * 7.8)
	_pitch = move_toward(_pitch, clampf(asin(clampf(aim.y, -1.0, 1.0)), -0.89, 1.05), dt * 6.6)

func brace_torso(rider: Node3D) -> void:
	if strength <= 0.0:
		return
	var chest: int = rider._body_bones[2]
	var head: int = rider._body_bones[4]
	var turn := (0.13 + _yaw * 0.32) * strength
	var lean := (0.035 + 0.16 * brace) * strength
	rider._twist(rider._body_bones[0], Vector3.RIGHT, lean * 0.58)
	rider._twist(chest, Vector3.RIGHT, lean * 0.42)
	rider._twist(chest, Vector3.UP, turn)
	rider._twist(head, Vector3.UP, _yaw * 0.39 * strength - turn * 0.42)
	rider._twist(head, Vector3.RIGHT, -_pitch * 0.30 * strength - lean * 0.5)

func aim_hand(rider: Node3D) -> void:
	if strength <= 0.0:
		return
	var arm: PackedInt32Array = rider._arms[1]
	var shoulder: Transform3D = rider._bone_world(arm[0])
	var wrist: Transform3D = rider._bone_world(arm[2])
	var hand_rest: Transform3D = rider._rest_world[arm[2]]
	var palm_axis: Vector3 = (rider._rest_world[arm[5]].origin - hand_rest.origin).normalized()
	var palm_span: Vector3 = (rider._rest_world[arm[4]].origin - rider._rest_world[arm[6]].origin).normalized()
	var cast_direction := Vector3(sin(_yaw)*cos(_pitch), sin(_pitch), cos(_yaw)*cos(_pitch))
	var across := Vector3(cos(_yaw), 0.0, -sin(_yaw))
	var rest_palm: Basis = rider._hand_frame(palm_axis, palm_span)
	var cast_palm: Basis = rider._hand_frame(cast_direction, across)
	var hand_basis := (cast_palm * rest_palm.inverse() * hand_rest.basis).orthonormalized()
	var desired := shoulder.origin + cast_direction * lerpf(0.376, 0.355, brace)
	# Keep the palm clear of the bonnet and bodice during steep and cross-body shots.
	desired.x = minf(desired.x, -0.075 - maxf(_pitch, 0.0) * 0.045)
	desired.y -= 0.04
	var target := wrist.origin.lerp(desired, strength)
	rider._solve(arm[0], arm[1], arm[2], target, Vector3(-0.56, -0.85, -0.26))
	var locked: Transform3D = rider._bone_world(arm[2])
	locked.basis = wrist.basis.orthonormalized().slerp(hand_basis, strength)
	rider._set_global(arm[2], locked)
	rider._match(arm[3], arm[2])
