extends RefCounted
## Applies the authored facial shapes and eye joints after the locomotion pose.

const ExpressiveGaze = preload("res://addons/aster_motion/expressive_gaze.gd")

const BLINK_PERIOD := 5.0
const BLINK_LEAD := .083
const CLOSE_TIME := .076
const HOLD_UNTIL := .105
const OPEN_UNTIL := .242

var combat_strength := 0.0
var _focus := 0.0
var _face: MeshInstance3D
var _rig: Skeleton3D
var _rider: Node
var _gaze_solver := ExpressiveGaze.new()
var _blink := -1
var _smile := -1
var _brows := -1
var _smile_eyes := -1
var _wink := -1
var _determined := -1
var _brows_down := -1
var _head := -1
var _head_rest_inverse := Basis.IDENTITY
var _eyes := PackedInt32Array()
var _eye_parents := PackedInt32Array()
var _eyes_in_head: Array[Transform3D] = []
var _elapsed := 0.0
var _mood := 0.0
var _confidence := 0.0
var _gaze := Vector2.ZERO

func bind(avatar: Node3D) -> void:
	combat_strength = 0.0
	_focus = 0.0
	_face = null
	_rig = null
	_rider = avatar
	_gaze_solver.reset()
	_head = -1
	_eyes.clear()
	_eye_parents.clear()
	_eyes_in_head.clear()
	_elapsed = 0.0
	_mood = 0.0
	_confidence = 0.0
	_gaze = Vector2.ZERO
	for node in avatar.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.find_blend_shape_by_name(&"まばたき") >= 0:
			_face = mesh
			break
	if is_instance_valid(_face):
		_blink = _face.find_blend_shape_by_name(&"まばたき")
		_smile = _face.find_blend_shape_by_name(&"口角上げ")
		_brows = _face.find_blend_shape_by_name(&"にこり")
		_smile_eyes = _face.find_blend_shape_by_name(&"笑う")
		_wink = _face.find_blend_shape_by_name(&"ウィンク")
		_determined = _face.find_blend_shape_by_name(&"キリッ")
		_brows_down = _face.find_blend_shape_by_name(&"下")
	var skeletons := avatar.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		_rig = skeletons[0] as Skeleton3D
		_head = _rig.find_bone(&"DEF-spine.005")
		if _head < 0:
			return
		var head_rest := _rig.get_bone_global_rest(_head)
		_head_rest_inverse = head_rest.basis.inverse()
		var head_transform_inverse := head_rest.affine_inverse()
		for name in [&"DEF-eye.L", &"DEF-eye.R"]:
			var eye := _rig.find_bone(name)
			if eye < 0:
				continue
			_eyes.append(eye)
			_eye_parents.append(_rig.get_bone_parent(eye))
			_eyes_in_head.append(head_transform_inverse * _rig.get_bone_global_rest(eye))
	tick(0.0, 0.0, 0.0, 0.0, false)

func tick(delta: float, speed: float, bank: float, lift: float, mounted: bool,
		boost: float = 0.0, summoning: float = 0.0) -> void:
	_elapsed += delta
	var blink := _blink_weight()
	var activity := smoothstep(.4, 16.0 if mounted else 3.5, absf(speed))
	_mood = lerpf(_mood, activity, 1.0 - exp(-delta * 3.7))
	_confidence = lerpf(_confidence,smoothstep(.15,.94,boost),1.0-exp(-delta*5.5))
	_focus = move_toward(_focus, clampf(combat_strength, 0.0, 1.0), delta * 4.8)
	var breath := sin(_elapsed * 1.74)
	var idle_gaze := Vector2.ZERO
	if is_instance_valid(_rider):
		if _rider.has_method("breath_air"):
			breath = (_rider.breath_air() - 0.5) * 2.0
		if not mounted and _rider.has_method("idle_gaze_offset"):
			idle_gaze = _rider.idle_gaze_offset()
	var ahead := Vector2(
		clampf(bank, -.36, .36) * -.29 + idle_gaze.x * 0.65,
		clampf(lift, -1.0, 1.0) * .039 + idle_gaze.y * 0.65
	)
	ahead = ahead.lerp(Vector2(-.023, -.018), _focus * .77)
	var alert := clampf(summoning * 0.7 + _confidence * 0.35, 0.0, 1.0)
	var amusement := clampf(0.32 + 0.24 * _mood + 0.32 * summoning, 0.0, 1.0)
	_gaze_solver.sample(_elapsed, ahead, Vector2.ZERO, _focus, alert, amusement, blink, 1.0)
	if is_instance_valid(_face):
		_apply_shape(_blink, blink)
		_apply_shape(_smile, lerpf(.39+.09*_mood+.036*breath+.05*_gaze_solver.corner+.31*summoning,.15,maxf(_confidence, _focus * 0.72)))
		_apply_shape(_brows, (.20+.065*_mood+.028*sin(_elapsed*1.89)+.24*summoning)*(1.0-_confidence))
		_apply_shape(_smile_eyes, (.055+.067*_mood+.04*_gaze_solver.cheek+.14*summoning)*(1.0-blink)*(1.0-_confidence))
		_apply_shape(_wink, _confidence*(1.0-blink))
		_apply_shape(_determined, maxf(.33*_confidence, .72*_focus)*(1.0-blink))
		_apply_shape(_brows_down, maxf(.19*_confidence, .38*_focus + .06 * maxf(0.0, _gaze_solver.brow)))
	_gaze = _gaze.lerp(_gaze_solver.gaze, 1.0 - exp(-delta * 9.0))
	_pose_eyes(_gaze * (1.0 - blink))

func _blink_weight() -> float:
	# Full closure includes the 5-second boundary. Closing is faster than
	# reopening, and the short hold preserves the blink at mobile frame rates.
	if _elapsed < BLINK_PERIOD - BLINK_LEAD:
		return 0.0
	var phase := fposmod(_elapsed + BLINK_LEAD, BLINK_PERIOD)
	return smoothstep(0.0, CLOSE_TIME, phase) * (1.0 - smoothstep(HOLD_UNTIL, OPEN_UNTIL, phase))

func _apply_shape(index: int, value: float) -> void:
	if index >= 0:
		_face.set_blend_shape_value(index, value)

func _pose_eyes(angles: Vector2) -> void:
	if not is_instance_valid(_rig) or _head < 0 or _eyes.is_empty():
		return
	var head_pose := _rig.get_bone_global_pose(_head)
	var head_motion := head_pose.basis * _head_rest_inverse
	var aim := Basis((head_motion * Vector3.UP).normalized(), angles.x)
	aim *= Basis((head_motion * Vector3.RIGHT).normalized(), -angles.y)
	for i in _eyes.size():
		var pose := head_pose * _eyes_in_head[i]
		pose.basis = aim * pose.basis
		if _eye_parents[i] >= 0:
			pose = _rig.get_bone_global_pose(_eye_parents[i]).affine_inverse() * pose
		_rig.set_bone_pose(_eyes[i], pose)

func pose_photo(expression: int) -> void:
	if not is_instance_valid(_face): return
	_apply_shape(_blink,0.)
	_apply_shape(_determined,0.)
	_apply_shape(_wink,1. if expression==1 else 0.)
	_apply_shape(_smile,.88)
	_apply_shape(_brows,.48 if expression!=2 else 0.)
	_apply_shape(_smile_eyes,1. if expression==2 else .08)
	_apply_shape(_brows_down,.62 if expression==2 else 0.)
	_apply_shape(_face.find_blend_shape_by_name(&"あ"),.59 if expression==2 else .12)
	_apply_shape(_face.find_blend_shape_by_name(&"困る"),.74 if expression==2 else 0.)
	_pose_eyes(Vector2.ZERO)

func end_photo() -> void:
	if is_instance_valid(_face):
		_apply_shape(_face.find_blend_shape_by_name(&"あ"),0.)
		_apply_shape(_face.find_blend_shape_by_name(&"困る"),0.)
	tick(0.,0.,0.,0.,false)
