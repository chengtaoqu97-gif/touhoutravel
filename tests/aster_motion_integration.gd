extends SceneTree
## Verifies the integrated `addons/aster_motion` core modules, AsterActor bridge,
## Marisa breathing/digits/foot-support/gaze upgrades, Boss idle/gaze/digit bindings,
## and 54-role SkeletonContract + MotionRetarget on real shipped character skeletons.

const AsterActor = preload("res://scripts/player/aster_actor.gd")
const MotionRetarget = preload("res://addons/aster_motion/motion_retarget.gd")
const MotionScore = preload("res://addons/aster_motion/motion_score.gd")
const MotionText = preload("res://addons/aster_motion/motion_text.gd")
const MarisaFace = preload("res://scripts/player/marisa_face.gd")
const AyaPose = preload("res://scripts/boss/aya_pose.gd")
const CirnoPose = preload("res://scripts/boss/cirno_pose.gd")
const CirnoPatterns = preload("res://scripts/boss/ice_patterns.gd")
const IceField = preload("res://scripts/boss/ice_field.gd")
const RumiaPose = preload("res://scripts/boss/rumia_pose.gd")

var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		push_error("FAIL " + label)

func _run() -> void:
	_test_motion_text_and_score()
	_test_marisa_aster()
	_test_cirno_contract_and_pose()
	_test_aya_digits_and_eyes()
	_test_rumia_lakeside_idle()
	await process_frame
	print("ASTER MOTION INTEGRATION ", checks - failures, "/", checks, " passed")
	quit(1 if failures > 0 else 0)

func _test_motion_text_and_score() -> void:
	var parser := MotionText.new()
	var parsed: Dictionary = parser.parse("看向镜头，挥两次手，鞠躬")
	check(parsed.get("ok", false) and not parsed.get("steps", []).is_empty(),
		"MotionText parses Chinese choreography prompt")
	var score := MotionScore.new()
	check(score.build(parsed.get("steps", [])) and score.duration > 1.0,
		"MotionScore builds executable timeline from parsed prompt")

func _test_marisa_aster() -> void:
	var rider: Node = load("res://rider/marisa_rider.tscn").instantiate()
	root.add_child(rider)
	var face := MarisaFace.new()
	face.bind(rider)

	# Idle breathing & RestPerformance activation
	var rest_freq := 0.0
	var idle_head_drift := 0.0
	var head_id: int = rider._body_bones[4]
	var prev_head_rot := Quaternion.IDENTITY
	var skel: Skeleton3D = rider._skeleton
	for i in 180:
		rider.pose_ground(1.0 / 60.0, 0.0, 0.0, false, false, 0.0)
		face.tick(1.0 / 60.0, 0.0, 0.0, 0.0, false)
		var q: Quaternion = skel.get_bone_pose_rotation(head_id)
		if i > 10:
			idle_head_drift = maxf(idle_head_drift, q.angle_to(prev_head_rot))
		prev_head_rot = q
	rest_freq = rider._aster.breath.frequency
	check(rider._idle_weight > 0.95 and rider.breath_air() > 0.0,
		"Marisa activates RestPerformance and BreathCycle while standing idle")
	check(idle_head_drift > 0.0001 and idle_head_drift < 0.05,
		"Marisa idle head motion is alive and smooth without popping")

	# Progressive relaxed finger cascade on ground (pinky curls more than index)
	var idx_bone: int = skel.find_bone("DEF-f_index.02.L")
	var pnk_bone: int = skel.find_bone("DEF-f_pinky.02.L")
	var idx_delta: float = skel.get_bone_pose_rotation(idx_bone).angle_to(
		skel.get_bone_rest(idx_bone).basis.get_rotation_quaternion())
	var pnk_delta: float = skel.get_bone_pose_rotation(pnk_bone).angle_to(
		skel.get_bone_rest(pnk_bone).basis.get_rotation_quaternion())
	check(pnk_delta > idx_delta and idx_delta > 0.05,
		"Marisa relaxed ground fingers follow anatomical index-to-pinky curl cascade")

	# Exertion raises breath frequency and drops idle weight during sprint + landing triggers FootSupport strain
	var peak_strain := 0.0
	for i in 120:
		rider.pose_ground(1.0 / 60.0, 3.65, 3.65, true, false, 0.0)
	var sprint_freq: float = rider._aster.breath.frequency
	for i in 15:
		rider.pose_ground(1.0 / 60.0, 2.5, 2.5, true, true, -3.5)
	for i in 20:
		rider.pose_ground(1.0 / 60.0, 0.4, 0.0, false, false, 0.0)
		peak_strain = maxf(peak_strain, rider._foot_support.strain.z + rider._foot_support.strain.w)
	check(sprint_freq > rest_freq + 0.02,
		"Marisa BreathCycle frequency increases under running exertion")
	check(peak_strain > 0.02,
		"Marisa FootSupport registers landing and braking strain")

	rider.queue_free()

func _test_cirno_contract_and_pose() -> void:
	var field := IceField.new()
	var pattern := CirnoPatterns.new()
	var actor := CirnoPose.new()
	root.add_child(field)
	root.add_child(actor)
	pattern.field = field
	pattern.reset()

	# 54-role SkeletonContract + MotionRetarget on real Cirno PMX skeleton
	var contract := AsterActor.bind_contract(actor.rig, "cirno")
	check(contract.valid() and contract.leg > 0.5,
		"Cirno PMX binds all 54 semantic roles in SkeletonContract")
	var retarget := MotionRetarget.new()
	check(retarget.bind(contract), "MotionRetarget binds Cirno contract")
	var sample := retarget.capture()
	check(not sample.is_empty() and retarget.apply(sample),
		"MotionRetarget captures and reapplies lossless Cirno pose sample")

	# Live neutral patrol pose with relaxed digits and eye tracking
	check(actor.aster.has_left_digits() and actor.aster.has_right_digits(),
		"Cirno binds bilateral 5-finger MotionDigits")
	var eye_id := actor.rig.find_bone("左目")
	var eye_rest := actor.rig.get_bone_rest(eye_id).basis.get_rotation_quaternion()
	for i in 90:
		actor.animate(1.0 / 60.0, Vector3.ZERO, Vector3.ZERO, Vector3(3.0, 1.5, 8.0), 0, 0.0, pattern)
	var eye_delta := actor.rig.get_bone_pose_rotation(eye_id).angle_to(eye_rest)
	check(eye_delta > 0.005, "Cirno ExpressiveGaze drives eye bones toward player")

	field.queue_free()
	actor.queue_free()

func _test_aya_digits_and_eyes() -> void:
	var aya := AyaPose.new()
	root.add_child(aya)
	check(aya.aster.has_left_digits() and aya.aster.has_right_digits(),
		"Aya binds bilateral 5-finger MotionDigits")
	var finger_id := aya.rig.find_bone("finger_pinky.002.L")
	var eye_id := aya.rig.find_bone("eye.L")
	var finger_rest := aya.rig.get_bone_rest(finger_id).basis.get_rotation_quaternion()
	var eye_rest := aya.rig.get_bone_rest(eye_id).basis.get_rotation_quaternion()
	for i in 90:
		aya.animate(1.0 / 60.0, Vector3.ZERO, Vector3.ZERO, Vector3(4.0, 1.0, 10.0), 0.0, 0.0, 0.0, false)
	var finger_delta := aya.rig.get_bone_pose_rotation(finger_id).angle_to(finger_rest)
	var eye_delta := aya.rig.get_bone_pose_rotation(eye_id).angle_to(eye_rest)
	check(finger_delta > 0.08, "Aya free left hand relaxes via MotionDigits.relax()")
	check(eye_delta > 0.005, "Aya ExpressiveGaze drives eye.L/eye.R bones")
	check(aya.aster.idle_blend > 0.9, "Aya activates RestPerformance when hovering idle")
	aya.queue_free()

func _test_rumia_lakeside_idle() -> void:
	var rumia := RumiaPose.new()
	root.add_child(rumia)
	for i in 90:
		rumia.animate(1.0 / 60.0, Vector3.ZERO, Vector3.ZERO, Vector3(2.0, 0.5, 6.0), 0.0, 0.0, 0.0, true, false)
	check(rumia.aster.idle_blend > 0.9 and rumia.aster.breath_air > 0.0,
		"Rumia lakeside idle activates RestPerformance and BreathCycle")
	rumia.queue_free()
