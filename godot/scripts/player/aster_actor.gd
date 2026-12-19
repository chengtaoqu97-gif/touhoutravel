extends RefCounted
## Lightweight runtime bridge between `addons/aster_motion` and TouhouTravel's
## character skeletons (Marisa Rigify, Cirno PMX, Rumia MMD, Aya Blender,
## Meiling PMX, and future humanoid rigs).
## All modules are pure GDScript RefCounted math with zero Vulkan / SceneTree
## requirements, safe for Godot 4.6.3 GL Compatibility (Desktop, WebGL 2, Android).

const BreathCycle = preload("res://addons/aster_motion/breath_cycle.gd")
const RestPerformance = preload("res://addons/aster_motion/rest_performance.gd")
const ExpressiveGaze = preload("res://addons/aster_motion/expressive_gaze.gd")
const MotionDigits = preload("res://addons/aster_motion/motion_digits.gd")
const FootSupport = preload("res://addons/aster_motion/foot_support.gd")
const PoseTransition = preload("res://addons/aster_motion/pose_transition.gd")
const SkeletonContract = preload("res://addons/aster_motion/skeleton_contract.gd")
const MotionRetarget = preload("res://addons/aster_motion/motion_retarget.gd")

const CIRNO_CONTRACT := {
	"root": "全ての親",
	"hips": "腰",
	"spine": "上半身",
	"chest": "上半身3",
	"neck": "首",
	"head": "頭",
	"left_shoulder": "左肩",
	"left_upper_arm": "左腕",
	"left_arm_roll": "左腕捩1",
	"left_forearm": "左ひじ",
	"left_forearm_roll": "左手捩1",
	"left_hand": "左手首",
	"left_thumb_1": "左親指０",
	"left_thumb_2": "左親指１",
	"left_thumb_3": "左親指２",
	"left_index_1": "左人指１",
	"left_index_2": "左人指２",
	"left_index_3": "左人指３",
	"left_middle_1": "左中指１",
	"left_middle_2": "左中指２",
	"left_middle_3": "左中指３",
	"left_ring_1": "左薬指１",
	"left_ring_2": "左薬指２",
	"left_ring_3": "左薬指３",
	"left_little_1": "左小指１",
	"left_little_2": "左小指２",
	"left_little_3": "左小指３",
	"right_shoulder": "右肩",
	"right_upper_arm": "右腕",
	"right_arm_roll": "右腕捩1",
	"right_forearm": "右ひじ",
	"right_forearm_roll": "右手捩1",
	"right_hand": "右手首",
	"right_thumb_1": "右親指０",
	"right_thumb_2": "右親指１",
	"right_thumb_3": "右親指２",
	"right_index_1": "右人指１",
	"right_index_2": "右人指２",
	"right_index_3": "右人指３",
	"right_middle_1": "右中指１",
	"right_middle_2": "右中指２",
	"right_middle_3": "右中指３",
	"right_ring_1": "右薬指１",
	"right_ring_2": "右薬指２",
	"right_ring_3": "右薬指３",
	"right_little_1": "右小指１",
	"right_little_2": "右小指２",
	"right_little_3": "右小指３",
	"left_thigh": "左足D",
	"left_shin": "左ひざD",
	"left_foot": "左足首D",
	"right_thigh": "右足D",
	"right_shin": "右ひざD",
	"right_foot": "右足首D",
}

const AYA_LEFT_DIGITS := [
	["thumb.001.L", "thumb.002.L", "thumb.003.L"],
	["finger_index.001.L", "finger_index.002.L", "finger_index.003.L"],
	["finger_middle.001.L", "finger_middle.002.L", "finger_middle.003.L"],
	["finger_ring.001.L", "finger_ring.002.L", "finger_ring.003.L"],
	["finger_pinky.001.L", "finger_pinky.002.L", "finger_pinky.003.L"],
]

const AYA_RIGHT_DIGITS := [
	["thumb.001.R", "thumb.002.R", "thumb.003.R"],
	["finger_index.001.R", "finger_index.002.R", "finger_index.003.R"],
	["finger_middle.001.R", "finger_middle.002.R", "finger_middle.003.R"],
	["finger_ring.001.R", "finger_ring.002.R", "finger_ring.003.R"],
	["finger_pinky.001.R", "finger_pinky.002.R", "finger_pinky.003.R"],
]

const CIRNO_LEFT_DIGITS := [
	["左親指０", "左親指１", "左親指２"],
	["左人指１", "左人指２", "左人指３"],
	["左中指１", "左中指２", "左中指３"],
	["左薬指１", "左薬指２", "左薬指３"],
	["左小指１", "左小指２", "左小指３"],
]

const CIRNO_RIGHT_DIGITS := [
	["右親指０", "右親指１", "右親指２"],
	["右人指１", "右人指２", "右人指３"],
	["右中指１", "右中指２", "右中指３"],
	["右薬指１", "右薬指２", "右薬指３"],
	["右小指１", "右小指２", "右小指３"],
]

var breath := BreathCycle.new()
var rest := RestPerformance.new()
var gaze := ExpressiveGaze.new()
var left_digits := MotionDigits.new()
var right_digits := MotionDigits.new()

var _clock := 0.0
var _seed := 0.0
var _rig: Skeleton3D
var _head_id := -1
var _head_rest_inv := Basis.IDENTITY
var _eye_ids := PackedInt32Array()
var _eye_parents := PackedInt32Array()
var _eyes_in_head: Array[Transform3D] = []
var _left_digits_bound := false
var _right_digits_bound := false

# Cached per-frame outputs ready to blend into any character pose controller.
var chest_euler := Vector3.ZERO
var neck_euler := Vector3.ZERO
var head_euler := Vector3.ZERO
var hip_euler := Vector3.ZERO
var hip_shift := Vector3.ZERO
var eye_angles := Vector2.ZERO
var breath_air := 0.0
var breath_follow := 0.0
var idle_blend := 0.0

func reset(seed_offset: float = 0.0) -> void:
	_clock = 0.0
	_seed = fposmod(seed_offset, TAU) if is_finite(seed_offset) else 0.0
	breath.reset(_seed)
	gaze.reset()
	chest_euler = Vector3.ZERO
	neck_euler = Vector3.ZERO
	head_euler = Vector3.ZERO
	hip_euler = Vector3.ZERO
	hip_shift = Vector3.ZERO
	eye_angles = Vector2.ZERO
	breath_air = 0.0
	breath_follow = 0.0
	idle_blend = 0.0

## Build a palm frame with +Y pointing from wrist to middle knuckle and +Z
## pointing inward toward palmar flexion, matching MotionDigits.bind().
static func palm_frame(rig: Skeleton3D, wrist: int, middle_knuckle: int,
		index_knuckle: int, pinky_knuckle: int, sign_x: float) -> Basis:
	if not is_instance_valid(rig) or mini(wrist, mini(middle_knuckle, mini(index_knuckle, pinky_knuckle))) < 0:
		return Basis.IDENTITY
	var w := MotionDigits.joint_frame(rig, wrist).origin
	var m := MotionDigits.joint_frame(rig, middle_knuckle).origin
	var idx := MotionDigits.joint_frame(rig, index_knuckle).origin
	var pnk := MotionDigits.joint_frame(rig, pinky_knuckle).origin
	var along := (m - w)
	if along.length_squared() < 1.0e-8:
		return Basis.IDENTITY
	var y_axis := along.normalized()
	var across := (pnk - idx) if sign_x > 0.0 else (idx - pnk)
	var x_axis := across.slide(y_axis)
	if x_axis.length_squared() < 1.0e-8:
		return Basis.IDENTITY
	x_axis = x_axis.normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	return Basis(x_axis, y_axis, z_axis).orthonormalized()

## Bind a 5-finger articulated MotionDigits solver on one hand (+1 left, -1 right).
func bind_hand(rig: Skeleton3D, sign_x: float, wrist_name: String, chains: Array) -> bool:
	if not is_instance_valid(rig) or chains.size() != 5:
		return false
	var wrist := rig.find_bone(wrist_name)
	var mid := rig.find_bone(chains[2][0])
	var idx := rig.find_bone(chains[1][0])
	var pnk := rig.find_bone(chains[4][0])
	if mini(wrist, mini(mid, mini(idx, pnk))) < 0:
		return false
	var frame := palm_frame(rig, wrist, mid, idx, pnk, sign_x)
	var digits: MotionDigits = left_digits if sign_x > 0.0 else right_digits
	var ok := digits.bind(rig, wrist, frame, chains)
	if sign_x > 0.0:
		_left_digits_bound = ok
	else:
		_right_digits_bound = ok
	return ok

func has_left_digits() -> bool:
	return _left_digits_bound

func has_right_digits() -> bool:
	return _right_digits_bound

## Bind head-relative eye bones for natural saccadic gaze tracking.
func bind_eyes(rig: Skeleton3D, head_name: String, eye_names: Array[String]) -> bool:
	_rig = rig
	_head_id = -1
	_eye_ids.clear()
	_eye_parents.clear()
	_eyes_in_head.clear()
	if not is_instance_valid(rig):
		return false
	_head_id = rig.find_bone(head_name)
	if _head_id < 0:
		return false
	var head_rest := rig.get_bone_global_rest(_head_id)
	_head_rest_inv = head_rest.basis.inverse()
	var head_inv := head_rest.affine_inverse()
	for eye_name in eye_names:
		var eye_id := rig.find_bone(eye_name)
		if eye_id < 0:
			continue
		_eye_ids.append(eye_id)
		_eye_parents.append(rig.get_bone_parent(eye_id))
		_eyes_in_head.append(head_inv * rig.get_bone_global_rest(eye_id))
	return not _eye_ids.is_empty()

## Advance BreathCycle, RestPerformance (scaled by idle_weight), and ExpressiveGaze.
## Safe across arbitrary dt spikes by subdividing into <= 0.05 s slices.
func advance(dt: float, effort: float = 0.0, idle_weight: float = 0.0,
		look_target: Vector2 = Vector2.ZERO, head_angles: Vector2 = Vector2.ZERO,
		tension: float = 0.0, alert: float = 0.0, amusement: float = 0.25,
		blink: float = 0.0, micro: float = 1.0) -> void:
	if not is_finite(dt) or dt < 0.0:
		return
	var clamped_dt := minf(dt, 0.5)
	if clamped_dt > 0.0:
		var steps := maxi(1, ceili(clamped_dt / 0.05))
		var h := clamped_dt / float(steps)
		for _i in steps:
			breath.advance(h, effort, -1.0, tension)
		_clock += clamped_dt
	idle_blend = clampf(idle_weight, 0.0, 1.0)
	breath_air = breath.air
	breath_follow = breath.follow
	var rest_ok := idle_blend > 0.001 and rest.sample(_clock + _seed * 5.0, idle_blend)
	if rest_ok:
		chest_euler = rest.chest + Vector3(breath.extension * 1.45, 0.0, 0.0)
		neck_euler = Vector3(-breath.extension * 0.55, 0.0, 0.0)
		head_euler = rest.head
		hip_euler = rest.hip
		hip_shift = rest.shift + Vector3(0.0, breath.chest.y * 0.45, 0.0)
	else:
		chest_euler = Vector3(breath.extension * 1.45, 0.0, 0.0)
		neck_euler = Vector3(-breath.extension * 0.55, 0.0, 0.0)
		head_euler = Vector3.ZERO
		hip_euler = Vector3.ZERO
		hip_shift = Vector3(0.0, breath.chest.y * 0.45, 0.0)
	var target := look_target
	if rest_ok:
		target += rest.face.gaze
	gaze.sample(_clock + _seed, target, head_angles, tension, alert, amusement, blink, micro)
	eye_angles = gaze.gaze * (1.0 - clampf(blink, 0.0, 1.0))

## Apply relaxed finger curl cascade to bound hierarchical hands.
func apply_relaxed_digits(rig: Skeleton3D, left_amount: float = 1.0,
		right_amount: float = 1.0, hold: float = 0.0) -> void:
	if not is_instance_valid(rig):
		return
	if _left_digits_bound and left_amount > 0.001:
		left_digits.relax(rig, 1.0, left_amount, hold, breath.balance.x, breath.follow)
	if _right_digits_bound and right_amount > 0.001:
		right_digits.relax(rig, -1.0, right_amount, hold, -breath.balance.x, breath.follow)

## Apply head-relative eye rotation after the head bone has been posed.
func apply_eyes(angles: Vector2 = eye_angles) -> void:
	if not is_instance_valid(_rig) or _head_id < 0 or _eye_ids.is_empty():
		return
	var head_pose := _rig.get_bone_global_pose(_head_id)
	var head_motion := head_pose.basis * _head_rest_inv
	var aim := Basis((head_motion * Vector3.UP).normalized(), angles.x)
	aim *= Basis((head_motion * Vector3.RIGHT).normalized(), -angles.y)
	for i in _eye_ids.size():
		var pose := head_pose * _eyes_in_head[i]
		pose.basis = aim * pose.basis
		if _eye_parents[i] >= 0:
			pose = _rig.get_bone_global_pose(_eye_parents[i]).affine_inverse() * pose
		_rig.set_bone_pose(_eye_ids[i], pose)

## Bind a full 54-role semantic SkeletonContract for cross-character retargeting.
static func bind_contract(rig: Skeleton3D, kind: String) -> SkeletonContract:
	var contract := SkeletonContract.new()
	match kind:
		"cirno":
			contract.bind(rig, CIRNO_CONTRACT)
		_:
			contract.bind(rig, {})
	return contract
