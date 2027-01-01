extends Node3D
## Poses the imported skin and its soft attachments. The broom, hand targets,
## and seat share this node, so grip placement is independent of camera motion.

const CastingPose = preload("res://scripts/combat/casting_pose.gd")
const AsterActor = preload("res://scripts/player/aster_actor.gd")
const Gait = preload("res://scripts/player/ground_gait.gd")
const DEFAULT_WALK: Gait = preload("res://rider/gaits/walk.tres")
const DEFAULT_RUN: Gait = preload("res://rider/gaits/run.tres")
const GRIP_NEAR := Vector3(-.006, .024, -.30)
const GRIP_FAR := Vector3(.009, .027, -.435)
const ANKLE_HEIGHT := -.305
const SEAT_MODEL_OFFSET := Vector3(0, -.682, .032)
const STANDING_MODEL_OFFSET := Vector3(0, .003, 0)
const MODE_BLEND_TIME := .20
const HAT_CONTACT := Vector3(.199,1.425,.135)

var spark_gust := 0.0
var side_weight := 0.0
var _casting := CastingPose.new()
var _aster := AsterActor.new()
var _foot_support := AsterActor.FootSupport.new()
var _idle_weight := 1.0
var _finger_cascades: Array[Vector4] = []
const LOCAL_GAITS := "res://rider/local_assets/gaits/"

var walk: Gait = DEFAULT_WALK
var run_gait: Gait = DEFAULT_RUN
var _skeleton: Skeleton3D
@onready var _model: Node3D = $OriginalModel
var _rest: Array[Transform3D] = []
var _rest_world: Array[Transform3D] = []
var _parents := PackedInt32Array()
var _pose: Dictionary = {}
var _body_bones: PackedInt32Array
var _arms: Array[PackedInt32Array] = []
var _legs: Array[PackedInt32Array] = []
var _face_bones: PackedInt32Array
var _chest_bones: PackedInt32Array
var _skirts: Array[PackedInt32Array] = []
var _hems: Array[PackedInt32Array] = []
var _dynamics := preload("res://scripts/player/marisa_dynamics.gd").new()
var _hat_bones := PackedInt32Array()
var _hat_root := -1
var _hat_contact := HAT_CONTACT
var _secondary := Vector3.ZERO
var _secondary_velocity := Vector3.ZERO
var _flutter_phase := 0.0
var _grip_frames: Array[Basis] = []
var _grip_offsets: Array[Vector3] = []
var _finger_curls: Array[Vector4] = []
var _ready_to_pose := false
var _view_down := 0.0
var _elapsed := 0.0
var _bank := 0.0
var _lift := 0.0
var _wind := 0.0
var _boost := 0.0
var _mounted := true
var _phase := 0.08
var _gait := PackedVector3Array()
var _run_sample := PackedVector3Array()
var _gait_weight := 0.0
var _run_weight := 0.0
var _last_heading := 0.
var _lean_turn := 0.
var _stride_load := 0.
var _air_weight := 0.0
var _jump_raise := 0.0
var _has_landed := false
var _was_airborne := false
var _impact_speed := 0.0
var _landing_age := 1.0
var _previous_pose: Dictionary = {}
var _shown_pose: Dictionary = {}
var _blend_age := MODE_BLEND_TIME

func idle_gaze_offset() -> Vector2:
	return _aster.rest.face.gaze * _idle_weight

func breath_air() -> float:
	return _aster.breath_air

func standing_knee_height() -> float:
	if _legs.is_empty() or _legs[0][1] < 0: return .40
	var shin := _rest_world[_legs[0][1]].origin
	var local := (_model.global_transform.affine_inverse()*_skeleton.global_transform)*shin
	return absf((_model.basis*local).y)+STANDING_MODEL_OFFSET.y

func _enter_tree() -> void:
	var model_path := "res://rider/local_assets/marisa.glb"
	if not ResourceLoader.exists(model_path):
		return
	var source := load(model_path) as PackedScene
	var preview := get_node_or_null("OriginalModel/PreviewPalm")
	if source == null or preview == null:
		return
	var model := source.instantiate() as Node3D
	var marker := get_node("OriginalModel") as Node3D
	model.transform = marker.transform
	remove_child(marker)
	marker.free()
	model.name = "OriginalModel"
	add_child(model)
	move_child(model, 0)

func _ready() -> void:
	var rigs := find_children("*", "Skeleton3D", true, false)
	if rigs.is_empty():
		set_mounted(false)
		return
	if ResourceLoader.exists(LOCAL_GAITS + "walk.tres"):
		var custom_walk := load(LOCAL_GAITS + "walk.tres") as Gait
		if custom_walk != null and not custom_walk.samples.is_empty():
			walk = custom_walk
	if ResourceLoader.exists(LOCAL_GAITS + "run.tres"):
		var custom_run := load(LOCAL_GAITS + "run.tres") as Gait
		if custom_run != null and not custom_run.samples.is_empty():
			run_gait = custom_run
	_skeleton = rigs[0] as Skeleton3D
	_skeleton.reset_bone_poses()
	for i in _skeleton.get_bone_count():
		_rest.append(_skeleton.get_bone_rest(i))
		_rest_world.append(_skeleton.get_bone_global_rest(i))
		_parents.append(_skeleton.get_bone_parent(i))
	_body_bones = _indices(["DEF-spine.001","DEF-spine.002","DEF-spine.003",
		"DEF-spine.004","DEF-spine.005","DEF-spine"])
	_face_bones = _indices(["DEF-eye.L", "DEF-eye.R"])
	_chest_bones = _indices(["DEF-breast.L", "DEF-breast.R"])
	_hat_bones = _indices(["HatC0","HatC1","Hat.Fr","Hat.Bk","Hat.R","Hat.L"])
	_hat_root = _skeleton.find_bone("HatHandle")
	var use_swing_skirt := _skeleton.find_bone("Swing_Skirt_00_1") >= 0
	_hat_contact = Vector3(.230, 1.472, .122) if use_swing_skirt else HAT_CONTACT
	for s_idx in 2:
		var side := "L" if s_idx == 0 else "R"
		_arms.append(_indices(["DEF-upper_arm." + side, "DEF-forearm." + side,
			"DEF-hand." + side, "ORG-hand." + side, "DEF-f_index.01." + side,
			"DEF-f_middle.01." + side, "DEF-f_pinky.01." + side,
			"DEF-shoulder." + side]))
		_legs.append(_indices(["DEF-thigh." + side, "DEF-shin." + side,
			"DEF-foot." + side, "DEF-toe." + side]))
		var sections := PackedInt32Array()
		var hems := PackedInt32Array()
		if use_swing_skirt:
			var panel_ids := [1, 2, 3, 4, 5] if s_idx == 0 else [11, 10, 9, 8, 7]
			for p_id in panel_ids:
				sections.append(_skeleton.find_bone("Swing_Skirt_%02d_1" % p_id))
				hems.append(_skeleton.find_bone("Swing_Skirt_%02d_3" % p_id))
		else:
			for i in range(1, 11):
				sections.append(_skeleton.find_bone("Skirt%02d.%s" % [i, side]))
				hems.append(_skeleton.find_bone("Skirt%02d.005.%s" % [i, side]))
		_skirts.append(sections)
		_hems.append(hems)
		_prepare_hand(side)
	_dynamics.bind(_skeleton)
	_gait.resize(Gait.Track.COUNT)
	_run_sample.resize(Gait.Track.COUNT)
	_aster.reset(0.0)
	_foot_support.reset()
	_ready_to_pose = true
	set_mounted(false)
	pose_ground(0.0, 0.0, 0.0, false, false, 0.0)

func _indices(labels: Array[String]) -> PackedInt32Array:
	var output := PackedInt32Array()
	for label in labels:
		output.append(_skeleton.find_bone(label))
	return output

func _prepare_hand(side: String) -> void:
	var arm: PackedInt32Array = _arms.back()
	var wrist := arm[2]
	if wrist == -1 or arm[4] == -1 or arm[5] == -1 or arm[6] == -1:
		_grip_frames.append(Basis.IDENTITY)
		_grip_offsets.append(Vector3.ZERO)
		return
	var origin := _rest_world[wrist].origin
	var knuckle := _rest_world[arm[5]].origin
	var along := (knuckle - origin).normalized()
	var across := (_rest_world[arm[4]].origin - _rest_world[arm[6]].origin).normalized()
	var sign_x := -1.0 if side == "L" else 1.0
	var gripping := Vector3(sign_x * .79, -.56, .25).normalized()
	var hand_basis := _hand_frame(gripping, Vector3.BACK) * _hand_frame(along, across).inverse()
	_grip_frames.append((hand_basis * _rest_world[wrist].basis).orthonormalized())
	_grip_offsets.append(_rest_world[wrist].affine_inverse() * origin.lerp(knuckle, .77))
	var digit_order := ["thumb", "f_index", "f_middle", "f_ring", "f_pinky"]
	for digit_idx in digit_order.size():
		var finger: String = digit_order[digit_idx]
		var loose_arc: Vector3 = AsterActor.MotionDigits.LOOSE[digit_idx]
		for joint in range(1, 4):
			var id := _skeleton.find_bone("DEF-%s.%02d.%s" % [finger, joint, side])
			if id == -1:
				continue
			var strength := [.28, .67, .52][joint - 1] as float
			if finger == "thumb":
				strength *= .43
			_finger_curls.append(Vector4(id, _arms.size() - 1, strength, 1.0 if joint == 1 else 0.0))
			var relaxed := loose_arc[joint - 1] * (0.28 if finger == "thumb" else 0.56)
			_finger_cascades.append(Vector4(id, _arms.size() - 1, relaxed, 1.0 if joint == 1 else 0.0))

func _hand_frame(along: Vector3, across: Vector3) -> Basis:
	var orthogonal := (across - along * across.dot(along)).normalized()
	return Basis(along, orthogonal, along.cross(orthogonal))

func set_mounted(mounted: bool) -> void:
	if _mounted == mounted:
		return
	_mounted = mounted
	if not mounted:
		side_weight = 0.
		for hem in _hems:
			for id in hem:
				if id >= 0: _skeleton.set_bone_pose(id,_rest[id])
	_previous_pose = _shown_pose.duplicate()
	_blend_age = 0.0 if not _previous_pose.is_empty() else MODE_BLEND_TIME
	_model.position = SEAT_MODEL_OFFSET if mounted else STANDING_MODEL_OFFSET
	_foot_support.reset()
	_idle_weight = 0.0
	if not mounted:
		_phase = .08
		_lean_turn = 0.
		_stride_load = 0.
		_gait_weight = 0.0
		_run_weight = 0.0
		_air_weight = 0.0
		_jump_raise = 0.0
		_was_airborne = false
		_has_landed = false
		_landing_age = 1.0
		_boost = 0.0


func set_combat_pose(world_direction: Vector3, strength: float, brace: float) -> void:
	_casting.request(world_direction, strength, brace)

func combat_palm() -> Vector3:
	if not _ready_to_pose:
		return $OriginalModel/PreviewPalm.global_position
	var hand := _skeleton.get_bone_global_pose(_arms[1][2])
	return _skeleton.to_global(hand * _grip_offsets[1])

func waist_position() -> Vector3:
	var waist := _body_bones[0] if _ready_to_pose else -1
	if waist >= 0:
		return _skeleton.to_global(_skeleton.get_bone_global_pose(waist).origin)
	return to_global(Vector3(0.0, .82 if not _mounted else .18, 0.0))

func set_view_down(weight: float) -> void:
	_view_down=clampf(weight,0.0,1.0)

func pose_ground(delta: float, speed: float, speed_target: float, run: bool, airborne: bool,
		vertical_velocity: float, present: bool = true) -> void:
	if not _ready_to_pose:
		return
	if _mounted:
		set_mounted(false)
	_elapsed += delta
	var dt := maxf(delta, 0.0)
	_casting.advance(dt, _skeleton.global_basis)
	var motion := clampf(speed / .8, 0.0, 1.0)
	_gait_weight = lerpf(_gait_weight, motion, 1.0 - exp(-dt * 13.5))
	# The torso leads a start, settles back when braking and banks into a
	# change of heading. Never bank on a stationary camera orbit or a snap.
	var heading := get_parent_node_3d().rotation.y if get_parent_node_3d() else 0.
	var yaw_rate := angle_difference(_last_heading,heading)/maxf(.001,dt)
	_last_heading = heading
	var curve := clampf(yaw_rate*.21,-1.,1.) if not airborne and dt>0. else 0.
	_lean_turn = lerpf(_lean_turn,curve*motion,1.-exp(-dt*8.5))
	var load := clampf((speed_target-speed)*.57,-1.,1.) if not airborne else 0.
	_stride_load = lerpf(_stride_load,load,1.-exp(-dt*9.))
	var running := smoothstep(1.72, 3.22, speed + minf(.18, speed_target * .05)) if run else 0.0
	_run_weight = lerpf(_run_weight, running, 1.0 - exp(-dt * 9.0))
	_air_weight = lerpf(_air_weight, 1.0 if airborne else 0.0, 1.0 - exp(-dt * (14.0 if airborne else 21.0)))
	if airborne:
		if not _was_airborne:
			_impact_speed = 0.0
		_impact_speed = maxf(_impact_speed, -vertical_velocity)
		_jump_raise = lerpf(_jump_raise, clampf(vertical_velocity / 3.6, -1.0, 1.0), 1.0 - exp(-dt * 12.0))
	elif _was_airborne:
		_landing_age = 0.0
		_has_landed = true
	else:
		_landing_age += dt
	_was_airborne = airborne

	# Integrating distance, rather than time, keeps the sole planted throughout
	# stance when the player accelerates, coasts to a halt, or changes gait.
	var cycle_distance := lerpf(walk.cycle_distance, run_gait.cycle_distance, _run_weight)
	var stance := lerpf(walk.support_fraction, run_gait.support_fraction, _run_weight)
	if not airborne:
		_phase = fposmod(_phase + speed * dt / cycle_distance, 1.0)
	walk.sample(_phase, _gait)
	run_gait.sample(_phase, _run_sample)
	for track in Gait.Track.COUNT:
		_gait[track] = _gait[track].lerp(_run_sample[track], _run_weight)
	var action := _gait_weight * (1.0 - _air_weight)
	var beat := TAU * _phase
	var swing := sin(beat) * _gait_weight * (1.0 - _air_weight)
	var weight_transfer := sin(beat+.26)*action
	var footfall := sin(2.*beat-.34)*action
	var turn := _lean_turn*lerpf(.066,.16,_run_weight)*action
	var shoulder_arc := cos(beat-.21)*action
	var compression := 0.0
	if _has_landed:
		var settle := clampf(_landing_age / .29, 0.0, 1.0)
		compression = sin(settle * PI) * clampf(.036 + _impact_speed * .014, .036, .107)
	var right_contact := lerpf(walk.right_contact, run_gait.right_contact, _run_weight)
	var effort := clampf(_run_weight * 0.65 + (0.28 if airborne else 0.0) + _casting.strength * 0.45 + clampf(speed / 6.0, 0.0, 0.35), 0.0, 1.0)
	var idle_target := (1.0 - _gait_weight) * (1.0 - _air_weight) * (1.0 - _casting.strength)
	var idle_rate := 4.5 if idle_target > _idle_weight else 12.0
	_idle_weight = lerpf(_idle_weight, idle_target, 1.0 - exp(-dt * idle_rate))
	_aster.advance(dt, effort, _idle_weight, Vector2.ZERO, Vector2.ZERO, _casting.strength, 0.0, 0.25, 0.0, 1.0)
	var left_phase := _phase
	var right_phase := fposmod(_phase - right_contact, 1.0)
	var feet_contact := Vector2.ZERO if airborne else Vector2(1.0 if left_phase <= stance else 0.0, 1.0 if right_phase <= stance else 0.0)
	if not airborne and _gait_weight < 0.05:
		feet_contact = Vector2.ONE
	var left_share := clampf(0.5 + 0.25 * _aster.rest.support, 0.15, 0.85) if _gait_weight < 0.15 else -1.0
	_foot_support.advance(dt, feet_contact, left_share, vertical_velocity, speed, compression * 4.0)
	var breath := (_aster.breath.chest.y - 0.0017) * (0.45 + 0.55 * (1.0 - _gait_weight))
	var foot_cushion := (_foot_support.strain.z + _foot_support.strain.w) * 0.011 * (1.0 - _air_weight)
	var ankle_targets := PackedVector3Array()
	var ankle_rolls := PackedFloat32Array()
	for i in 2:
		var foot := _ground_step(i, fposmod(_phase - right_contact * i, 1.0), cycle_distance, stance)
		ankle_targets.append(Vector3(foot.x, foot.y, foot.z))
		ankle_rolls.append(foot.w)

	# Reserve enough vertical travel for both knees. The plant positions above
	# therefore remain attainable without stretching the imported deform rig.
	var hip_shift := _gait[Gait.Track.SHIFT] * action
	var idle_shift := Vector3(_aster.hip_shift.x * 0.55, clampf(_aster.hip_shift.y * 0.45, -0.004, 0.004), _aster.hip_shift.z * 0.45) * _idle_weight
	var support_bias := (_foot_support.support.x - _foot_support.support.y) * 0.006 * _idle_weight
	# Keep the centre of mass over the loaded foot, with a softer knee
	# on impact and a distinct push off into the running suspension phase.
	hip_shift += Vector3(.011*weight_transfer + support_bias + .11*turn,
		-.013 - .008*action - compression - foot_cushion + breath - .009*footfall,
		.014*_run_weight*action + .009*_stride_load) + idle_shift
	var angles := _gait[Gait.Track.PELVIS] * action + _aster.hip_euler * 0.42
	angles.y -= .04*shoulder_arc
	angles.z += .024*weight_transfer - turn*.31
	var hip_basis := Basis.from_euler(angles)
	var root_bone := _body_bones[5]
	for i in 2:
		var leg := _legs[i]
		var rest_hip := _rest_world[leg[0]].origin
		var shifted_hip := _rest_world[root_bone].origin + hip_basis * (rest_hip - _rest_world[root_bone].origin) + hip_shift
		var horizontal := Vector2(shifted_hip.x - ankle_targets[i].x, shifted_hip.z - ankle_targets[i].z).length_squared()
		var reach := _rest_world[leg[0]].origin.distance_to(_rest_world[leg[1]].origin) + _rest_world[leg[1]].origin.distance_to(_rest_world[leg[2]].origin) - .008
		var available := sqrt(maxf(.005, reach * reach - horizontal))
		hip_shift.y = minf(hip_shift.y, hip_shift.y + ankle_targets[i].y + available - shifted_hip.y)

	_pose.clear()
	var pelvis := _rest_world[root_bone]
	pelvis.basis = hip_basis * pelvis.basis
	pelvis.origin += hip_shift
	_set_global(root_bone, pelvis)
	# Distribute the recorded upper-body turn along the deform spine. Keep
	# the head steady enough that the first-person view reads naturally.
	var spine := _gait[Gait.Track.SPINE] * action
	# Oppose the pelvis, with a small delay between chest, elbow and cuff.
	spine.x += .09*_stride_load + .018*footfall - .032*action
	spine.y += .108*shoulder_arc + .038*swing + .42*turn
	spine.z -= .047*weight_transfer + .69*turn
	var breath_ext := _aster.breath.extension * 1.35
	var lean := spine.x + compression*1.88 + foot_cushion*2.2 + .11*_air_weight + .15*_view_down + breath_ext + _aster.rest.chest.x * 0.55
	_twist(_body_bones[0], Vector3.RIGHT, lean*.49)
	_twist(_body_bones[1], Vector3.RIGHT, lean*.31)
	_twist(_body_bones[2], Vector3.RIGHT, lean*.20)
	_twist(_body_bones[2], Vector3.UP, spine.y + _aster.rest.chest.y * 0.50)
	_twist(_body_bones[2], Vector3.BACK, spine.z + _aster.rest.chest.z * 0.45)
	var head := _gait[Gait.Track.HEAD] * action
	var idle_head := _aster.head_euler * (0.42 * (1.0 - _view_down))
	var neck_counter := -breath_ext * 0.55
	_twist(_body_bones[3], Vector3.RIGHT, .45*(head.x-lean*.79-angles.x*.5) + neck_counter)
	_twist(_body_bones[4], Vector3.RIGHT, .55*(head.x-lean*.79-angles.x*.5)+.025*_air_weight + idle_head.x)
	_twist(_body_bones[4], Vector3.UP, head.y + idle_head.y - .066*shoulder_arc - .03*swing + .27*turn)
	_twist(_body_bones[4], Vector3.BACK, head.z + idle_head.z + .58*turn - .018*weight_transfer)
	_casting.brace_torso(self)
	for id in _face_bones:
		_match(id, _body_bones[4])
	for id in _chest_bones:
		_match(id, _body_bones[2])

	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var leg := _legs[i]
		_match(leg[0], root_bone)
		_solve(leg[0], leg[1], leg[2], ankle_targets[i], Vector3(side * .11, -.019, 1.0))
		var planted := _bone_world(leg[2])
		planted.basis = Basis(Vector3.RIGHT, ankle_rolls[i]) * _rest_world[leg[2]].basis
		_set_global(leg[2], planted)
		_pose_ground_arm(i, compression)
		_pose_ground_skirt(i, _bone_world(leg[1]).origin)
	_casting.aim_hand(self)
	_pose_fingers(.24 + .32 * _run_weight + .17 * _air_weight + .06*footfall)
	_spring(dt, Vector3(.34 * _gait_weight + .34 * _run_weight + .20 * _air_weight, -.38*swing - turn*2.2, footfall*(.16+.17*_run_weight)))
	_pose_wind()
	if present:
		_present_pose(dt)


# Continuous sculling at rest. A pull, recovery and alternating flutter kick
# replace the walking gait, with the eyes kept near the swimming camera pivot.
func pose_swim(dt: float, phase: float, effort: float, vertical: float, underwater: bool) -> void:
	if not _ready_to_pose: return
	if _mounted: set_mounted(false)
	_elapsed += dt
	_casting.advance(dt,_skeleton.global_basis)
	_pose.clear()
	var tilt := .19 + effort*.70 + (.13 if underwater else 0.) - clampf(vertical*.20,-.24,.24)
	var pivot := _body_bones[5]
	var root := _rest_world[pivot]
	var roll := .11*sin(phase)*effort
	var stroke_basis := Basis.from_euler(Vector3(tilt,0.,roll))
	root.basis = stroke_basis * root.basis
	root.origin += Vector3(.02*sin(phase), .51*(1.-cos(tilt))+.022*sin(2.*phase), -.31*sin(tilt))
	_set_global(pivot,root)
	_twist(_body_bones[1],Vector3.UP,.16*cos(phase)*effort)
	_twist(_body_bones[3],Vector3.RIGHT,-.39*tilt)
	_twist(_body_bones[4],Vector3.RIGHT,-.37*tilt)
	for id in _face_bones: _match(id,_body_bones[4])
	for id in _chest_bones: _match(id,_body_bones[2])
	for i in 2:
		var side := 1. if i==0 else -1.
		var kick := sin(phase*2.)*side
		var leg := _legs[i]
		_match(leg[0],pivot)
		var hip := _bone_world(leg[0]).origin
		var ankle := hip+stroke_basis*Vector3(side*.054,-.60+.055*kick, kick*.15-.09)
		_solve(leg[0],leg[1],leg[2],ankle,stroke_basis*Vector3(side*.11,0.,1.))
		_twist(leg[2],Vector3.RIGHT,.55+.18*kick)
		_pose_ground_skirt(i,_bone_world(leg[1]).origin)
		var arm := _arms[i]
		_match(arm[7],_body_bones[2])
		_match(arm[0],arm[7])
		var shoulder := _bone_world(arm[0]).origin
		var beat := phase + i*PI
		var reach := Vector3(side*(.25-.14*cos(beat)), -.14-.14*sin(beat), .09+.34*cos(beat))
		var scull := Vector3(side*(.25+.10*sin(phase)), -.23, .15+.075*cos(phase))
		_solve(arm[0],arm[1],arm[2],shoulder+scull.lerp(reach,effort),Vector3(side,-.28,-.35))
		_match(arm[2],arm[1])
		_match(arm[3],arm[2])
	_casting.aim_hand(self)
	_pose_fingers(.25)
	_spring(dt,Vector3(.42+.31*effort,roll,.22*sin(phase)))
	_pose_wind()
	_present_pose(dt)


func _ground_step(i: int, phase: float, cycle: float, stance: float) -> Vector4:
	var rest := _rest_world[_legs[i][2]].origin
	var side := 1.0 if i == 0 else -1.0
	var front := cycle * stance * .5
	var foot_track := Gait.Track.LEFT_ANKLE if i == 0 else Gait.Track.RIGHT_ANKLE
	var offset := _gait[foot_track]
	var pitch := clampf(_gait[foot_track + 1].x, -.52, 1.08) * _gait_weight
	var travel := front - phase * cycle
	var lift := 0.0
	var lateral := -side * lerpf(.032, .029, _run_weight)
	if phase > stance:
		var u := (phase - stance) / (1.0 - stance)
		# Match the stance velocity at the joins, then follow the VMD's
		# independently timed forward reach and recovery in mid-swing.
		var tangent := -cycle * (1.0 - stance)
		travel = lerpf(-front, front, smoothstep(0.,1.,u)) + tangent*u*(1.-u)*(1.-2.*u)
		var inside := smoothstep(0.,.20,u) * (1.-smoothstep(.79,1.,u))
		travel = lerpf(travel, offset.z, inside)
		lateral = lerpf(lateral,offset.x + side*.018*sin(PI*u),inside)
		lift = maxf(0.,offset.y) * smoothstep(0.,.10,u) * (1.-smoothstep(.95,1.,u))
		# Heel folds back on recovery, toes level out before the next plant.
		var fold := sin(PI*u)*sin(PI*u)*(1.-smoothstep(.42,.93,u))
		lift += fold*lerpf(.025,.083,_run_weight)
		travel -= fold*lerpf(.022,.075,_run_weight)
		pitch = clampf(pitch + .19*fold*_run_weight*_gait_weight,-.52,1.14)
	var ankle := rest + Vector3(lateral + side*.010, 0., travel) * _gait_weight
	var pivot := Vector3(0, -rest.y, -.061 if pitch < 0.0 else .132)
	var roll_offset := pivot - Basis(Vector3.RIGHT, pitch) * pivot
	ankle.z += roll_offset.z
	ankle.y += maxf(lift * _gait_weight, roll_offset.y)
	if _air_weight > .001:
		var jumping := Vector3(rest.x + side * .038,
			rest.y + lerpf(.053, .172, smoothstep(-.92, .44, _jump_raise)) + side * .018,
			lerpf(.015, -.173, smoothstep(-.25, .88, _jump_raise)) + side * .089)
		ankle = ankle.lerp(jumping, _air_weight)
		pitch = lerpf(pitch, lerpf(-.19, .13, smoothstep(-.58, .35, _jump_raise)), _air_weight)
	return Vector4(ankle.x, ankle.y, ankle.z, pitch)


func _pose_ground_arm(i: int, landing: float) -> void:
	var arm := _arms[i]
	var side := 1.0 if i == 0 else -1.0
	_match(arm[7], _body_bones[2])
	if arm[7] >= 0:
		_twist(arm[7], Vector3.BACK, side * _aster.breath.collar.y * 8.0)
	_match(arm[0], arm[7])
	var shoulder := _bone_world(arm[0]).origin
	var action := _gait_weight * (1.0 - _air_weight)
	var track := Gait.Track.LEFT_ARM if i == 0 else Gait.Track.RIGHT_ARM
	var tuck := Basis(Vector3.BACK, -side*lerpf(.06,.05,_run_weight))
	var upper := (tuck*_gait[track]).normalized()
	var lower := (tuck*_gait[track + 1]).normalized()
	var beat := _phase*TAU + PI*i
	var reach := cos(beat-.18)
	var follow := cos(beat-.49)
	var load := lerpf(.07,.14,_run_weight)
	upper = upper.rotated(Vector3.RIGHT,load*reach + .05*_stride_load)
	lower = lower.rotated(Vector3.RIGHT,lerpf(.17,.33,_run_weight)*follow - .09*_run_weight)
	# Open the elbow on the back swing, bring the wrist inward on recovery.
	upper.x += side*(.047+.014*_run_weight)*reach
	lower.x += side*(.067*follow-.036)*_run_weight
	upper = upper.normalized()
	lower = lower.normalized()
	var upper_length := _rest_world[arm[0]].origin.distance_to(_rest_world[arm[1]].origin)
	var lower_length := _rest_world[arm[1]].origin.distance_to(_rest_world[arm[2]].origin)
	var arm_len := upper_length + lower_length
	var relaxed := Vector3(side * (0.148 + arm_len * 0.065), shoulder.y - arm_len * 0.905, shoulder.z + .048)
	var wrist := relaxed.lerp(shoulder + upper*upper_length + lower*lower_length, action)
	wrist.x += side*(.012+.012*sin(beat-.4))*action
	wrist.y -= .016*follow*action
	wrist.z -= .026*_stride_load*action
	wrist += Vector3(side*.031,.041,.217)*_view_down
	var reserve := Vector3(side * .267, shoulder.y - .22 + .085 * _jump_raise, shoulder.z + .123 + .064 * side)
	wrist = wrist.lerp(reserve, _air_weight)
	wrist.z += landing * .47
	var pole := Vector3(side*.31,-.47,-.91).lerp(upper,action)
	_solve(arm[0], arm[1], arm[2], wrist, pole)

	# Set relaxed hand rotation from its actual rest palm axis. Keep the
	# finger chain attached even where the Blender controller was stripped.
	var hand := _bone_world(arm[2])
	var forearm := _bone_world(arm[1]).origin
	var hand_poise := Vector3(side * .08, -.82, .52).lerp(Vector3(-side * .12, -.34, .92), _run_weight).normalized()
	var desired := (hand.origin - forearm).normalized().lerp(hand_poise, lerpf(.32, .22, _run_weight)).normalized()
	var palm_axis := (_rest_world[arm[5]].origin - _rest_world[arm[2]].origin).normalized()
	var across := (_rest_world[arm[4]].origin - _rest_world[arm[6]].origin).normalized()
	desired = desired.rotated(Vector3.RIGHT,.125*sin(beat-.43)*action)
	var hand_frame := _hand_frame(desired, Vector3.BACK)
	hand.basis = (hand_frame * _hand_frame(palm_axis, across).inverse() * _rest_world[arm[2]].basis).orthonormalized()
	_set_global(arm[2], hand)
	_match(arm[3], arm[2])


func _pose_ground_skirt(i: int, knee: Vector3) -> void:
	var side := 1.0 if i == 0 else -1.0
	var lift := smoothstep(.45, .64, knee.y)
	var flare := smoothstep(.115, .32, knee.z) * (.52 + .52 * lift)
	var panel_max := maxf(1.0, float(_skirts[i].size() - 1))
	for section in _skirts[i].size():
		var id: int = _skirts[i][section]
		if id < 0:
			continue
		var front := pow(1.0 - float(section) / panel_max, .68)
		var f := sin(_flutter_phase - section * .38 + i * 1.6)
		var lag := sin(_phase*TAU-.4-section*.14)*side*_gait_weight
		f += .78*lag + .62*side*_lean_turn
		_twist(id, Vector3.BACK, side * (.042 + .075 * _run_weight + .078 * flare + .046 * _air_weight + .026 * f * _gait_weight))
		_twist(id, Vector3.RIGHT, lerpf(.082 * _run_weight, -(.58 + .16 * _air_weight) * flare, front)
			+ .038 * f * _gait_weight + .06 * _air_weight * (1.0 - front) + spark_gust*(.15*f-.17*(1.-front)))


func pose_summon(delta: float, phase: float, broom: Transform3D, raised: float) -> void:
	if not _ready_to_pose:
		return
	var crossing := smoothstep(.37,.96,phase)
	var rise := sin(crossing * PI)
	_model.position = (STANDING_MODEL_OFFSET-Vector3.UP*raised).lerp(SEAT_MODEL_OFFSET,crossing)
	_model.position += Vector3(-.045 * rise,.115 * rise,.025 * rise)
	pose_ground(delta,0.0,0.0,false,false,0.0,false)
	var standing := _pose.duplicate()
	if crossing > .001:
		_build_flight_pose(broom, rise, crossing)
		for id: int in _pose:
			var a: Transform3D = standing.get(id,_rest[id])
			var b: Transform3D = _pose[id]
			_pose[id] = a.interpolate_with(b,crossing)
	var reach := smoothstep(.014,.16,phase)
	_reach_summon_hand(1,broom,reach)
	if crossing > .001:
		_reach_summon_hand(0,broom,smoothstep(.59,.93,phase))
	_present_pose(delta)

func _reach_summon_hand(i: int, broom: Transform3D, weight: float) -> void:
	if weight <= .001:
		return
	var arm := _arms[i]
	var rest := _bone_world(arm[2])
	var frame := _skeleton.global_basis.inverse() * global_basis * broom.basis.orthonormalized() * global_basis.inverse() * _skeleton.global_basis
	var palm := rest.basis.slerp((frame * _grip_frames[i]).orthonormalized(),weight)
	var contact := _skeleton.to_local(to_global(broom * (GRIP_NEAR if i == 0 else GRIP_FAR)))
	var wrist := rest.origin.lerp(contact-palm*_grip_offsets[i],weight)
	var side := 1.0 if i == 0 else -1.0
	_solve(arm[0],arm[1],arm[2],wrist,Vector3(side*.71,-.55,-.34))
	var grip := _bone_world(arm[2])
	grip.basis = palm
	_set_global(arm[2],grip)
	_match(arm[3],arm[2])

func pose_flight(delta: float, bank: float, lift: float, airspeed: float, boost: float = 0.0) -> void:
	if not _ready_to_pose:
		return
	if not _mounted:
		set_mounted(true)
	_elapsed += delta
	var dt := maxf(0.0, delta)
	_casting.advance(dt, _skeleton.global_basis)
	var damp := 1.0 - exp(-dt * 7.0)
	_bank = lerpf(_bank, bank, damp)
	_lift = lerpf(_lift, lift, damp)
	_wind = lerpf(_wind, clampf(airspeed / 85.0, 0.0, 1.0), damp)
	_boost = boost
	_idle_weight = 0.0
	_aster.advance(dt, clampf(_wind * 0.45 + _boost * 0.55 + _casting.strength * 0.35, 0.0, 1.0), 0.0,
		Vector2.ZERO, Vector2.ZERO, _casting.strength, _boost * 0.5, 0.35, 0.0, 0.5)
	_spring(delta,Vector3(.17+.62*_wind+.26*_boost,-.67*_bank,.16*_lift))
	_build_flight_pose(Transform3D.IDENTITY)
	_present_pose(delta)

func _build_flight_pose(broom: Transform3D, saddle_swing: float = 0.0, seat: float = 1.0) -> void:
	_pose.clear()
	var flutter := sin(_elapsed * 2.2)
	var breath_ext := _aster.breath.extension * 1.15 * (1.0 - _boost * 0.65)
	var lean := lerpf(.675 + .11 * _wind + .24 * _boost - .060 * _lift,.12,side_weight) + .016 * flutter * (1.0-_boost) + breath_ext
	# The supplied model faces +Z, so positive local X pitch leans it forward
	# before the wrapper turns it to match the flight controller.
	_twist(_body_bones[5], Vector3.RIGHT, lerpf(.38 + .095 * _boost,.08,side_weight))
	_twist(_body_bones[5], Vector3.UP, .12 * saddle_swing + 1.32*side_weight)
	_twist(_body_bones[0], Vector3.RIGHT, lean * .77)
	_twist(_body_bones[1], Vector3.RIGHT, lean * .20)
	_twist(_body_bones[2], Vector3.RIGHT, lean * .14)
	_twist(_body_bones[2], Vector3.BACK, -.30 * _bank - .105 * saddle_swing)
	_twist(_body_bones[3], Vector3.RIGHT, -lean * .49 - breath_ext * 0.45)
	_twist(_body_bones[4], Vector3.RIGHT, -lean * .26 + .045 * _lift - .28 * _boost)
	_twist(_body_bones[2], Vector3.UP, -.47*side_weight)
	_twist(_body_bones[4], Vector3.UP, -.26 * _bank-.56*side_weight)
	_casting.brace_torso(self)
	for id in _face_bones:
		_match(id, _body_bones[4])
	for id in _chest_bones:
		_match(id, _body_bones[2])
	_pose_wind()
	for i in 2:
		_pose_arm(i,broom)
		_pose_leg(i,saddle_swing,seat)
		_pose_skirt(i,saddle_swing)
	_casting.aim_hand(self)
	_pose_fingers(lerpf(.42,1.0,seat))


func _pose_fingers(strength: float) -> void:
	var use_cascade := not _mounted and _finger_cascades.size() == _finger_curls.size()
	var relax_blend := (1.0 - _run_weight * 0.55) * (1.0 - _casting.strength * 0.75) if use_cascade else 0.0
	var breath_mod := 1.0 + 0.055 * _aster.breath_follow
	for idx in _finger_curls.size():
		var finger := _finger_curls[idx]
		var id := int(finger.x)
		var hand := _arms[int(finger.y)][2]
		if finger.w > .5:
			_match(id, hand)
		var primary := _bone_world(id).basis.y.normalized()
		var palm_down := Vector3.DOWN
		if not _mounted:
			palm_down = Vector3(-1.0 if int(finger.y) == 0 else 1.0, -.24, 0.0)
		var cross_axis := Vector3.BACK
		if cross_axis.cross(primary).dot(palm_down) < 0.0:
			cross_axis = -cross_axis
		var angle := finger.z * strength
		if use_cascade:
			angle = lerpf(angle, _finger_cascades[idx].z * breath_mod, relax_blend)
		_twist(id, cross_axis, angle)


func _spring(delta: float, target: Vector3) -> void:
	target.x += spark_gust*.98
	target.z += spark_gust*.42*sin(_elapsed*17.)
	var frequency := 10.4 + spark_gust*4.
	var displacement := _secondary - target
	var correction := _secondary_velocity + frequency*displacement
	var decay := exp(-frequency*maxf(delta,0.0))
	_secondary = target + (displacement+correction*delta)*decay
	_secondary_velocity = (_secondary_velocity-frequency*correction*delta)*decay
	_flutter_phase = fposmod(_flutter_phase + delta * (5.1+18.*spark_gust+14.1*_boost+3.3*_secondary.x),TAU*8.0)

func _pose_wind() -> void:
	var pull := _secondary.x
	var gust := _boost * .85 + pull * .28 + spark_gust*1.28
	for i in _hat_bones.size():
		var weight := 1.0-_boost*.84 if i == 5 else 1.0
		var wind_ripple := sin(_flutter_phase*.875 - float(i)*.89) * (.011+.037*gust)
		_twist(_hat_bones[i],Vector3.RIGHT,(-.026*pull+wind_ripple+_secondary.z*.044)*weight)
		_twist(_hat_bones[i],Vector3.BACK,(.057*_secondary.y+wind_ripple*.48)*weight)


func _present_pose(delta: float, advance: bool = true) -> void:
	if advance:
		_dynamics.apply(self,delta)
	_blend_age = minf(MODE_BLEND_TIME, _blend_age + delta)
	var weight := AsterActor.PoseTransition.smootherstep(_blend_age / MODE_BLEND_TIME)
	for id in _pose:
		var local_pose: Transform3D = _pose[id]
		if weight < 1.0:
			var prev: Transform3D = _previous_pose.get(id, _rest[id])
			local_pose = prev.interpolate_with(local_pose, weight)
		_skeleton.set_bone_pose(id, local_pose)
		_shown_pose[id] = local_pose
	if weight >= 1.0:
		_previous_pose.clear()


func _pose_arm(i: int, broom: Transform3D) -> void:
	var arm := _arms[i]
	if arm[0] == -1 or arm[1] == -1 or arm[2] == -1:
		return
	_match(arm[7], _body_bones[2])
	_match(arm[0], arm[7])
	var grip := _skeleton.to_local(to_global(broom * (GRIP_NEAR if i == 0 else GRIP_FAR)))
	var grip_basis := _grip_frames[i]
	var sign_x := 1.0 if i == 0 else -1.0
	var pole := Vector3(sign_x * .79,-.56,-.2)
	if i == 1 and side_weight>0.:
		grip = grip.lerp(_skeleton.to_local(to_global(broom*Vector3(.008,.032,-.27))),side_weight)
		pole = pole.lerp(Vector3(-.65,-.64,.13),side_weight)
	if i == 0 and maxf(_boost,side_weight) > .001 and _hat_root >= 0:
		var hold := maxf(side_weight,smoothstep(.08,.89,_boost) * (1.0 - _casting.strength))
		var hat := _bone_world(_hat_root) * _rest_world[_hat_root].affine_inverse()
		var rim := hat * _hat_contact
		grip = grip.lerp(rim,hold) + Vector3(.153,.018,.021) * sin(hold*PI)
		var knuckle := (_rest_world[arm[5]].origin - _rest_world[arm[2]].origin).normalized()
		var span := (_rest_world[arm[4]].origin - _rest_world[arm[6]].origin).normalized()
		var clamp_palm := _hand_frame((hat.basis*Vector3(-.79,.06,.61)).normalized(),hat.basis*Vector3.UP)
		var hat_grip := clamp_palm * _hand_frame(knuckle,span).inverse() * _rest_world[arm[2]].basis
		grip_basis = grip_basis.slerp(hat_grip.orthonormalized(),hold)
		pole = pole.lerp(Vector3(.93,.25,-.47),hold)
	var desired_wrist := grip - grip_basis * _grip_offsets[i]
	_solve(arm[0], arm[1], arm[2], desired_wrist, pole)
	var locked := _bone_world(arm[2])
	locked.basis = grip_basis
	_set_global(arm[2], locked)
	_match(arm[3], arm[2])

func _pose_leg(i: int, saddle_swing: float, seat: float) -> void:
	var leg := _legs[i]
	if leg[0] == -1 or leg[1] == -1 or leg[2] == -1:
		return
	_match(leg[0], _body_bones[5])
	var side := -1.0 if i == 0 else 1.0
	var sway := .009 * sin(_elapsed * 2.7 + i) * (1.0-_boost)
	var local_ankle := Vector3(
		side * (.175 + sway - .033 * _boost), ANKLE_HEIGHT + .022 * _wind - side * _bank * .036,
		.235 + .040 * _wind + .014 * _lift)
	# The right boot travels around the rear of the handle before tucking in.
	# The arrival leg remains outside the handle during the straddle.
	if i == 1 and saddle_swing > .001:
		local_ankle.x += (.205 + .015*(1.0-seat)) * saddle_swing
		local_ankle.y += .23 * saddle_swing
		local_ankle.z += .30 * saddle_swing
	var pendulum := sin(_elapsed*2.45+.25*i)*.023
	var tucked := Vector3(-.266+pendulum,-.457-.008*side,.014-side*.051+pendulum*.6)
	local_ankle = local_ankle.lerp(tucked,side_weight)
	# A brief knee lift clears the shaft while the far leg swings across.
	if i==1: local_ankle += Vector3(0,.21,.17)*sin(PI*side_weight)
	var ankle := _skeleton.to_local(to_global(local_ankle))
	_solve(leg[0], leg[1], leg[2], ankle, Vector3(-side * .50, -.34, .79).lerp(Vector3(1.,.08,.11+side*.075),side_weight))
	if leg[3] >= 0:
		var toward_toe := (_rest_world[leg[3]].origin - _rest_world[leg[2]].origin).normalized()
		var foot_basis := Basis(Quaternion(toward_toe, Vector3(-side * .15, -.70, .70).lerp(Vector3(.82,-.55,.14),side_weight).normalized()))
		var foot_pose := _bone_world(leg[2])
		foot_pose.basis = (foot_basis * _rest_world[leg[2]].basis).orthonormalized()
		_set_global(leg[2], foot_pose)

func _pose_skirt(i: int, saddle_swing: float) -> void:
	var sign_x := 1.0 if i == 0 else -1.0
	var panel_span := float(_skirts[i].size() + 1)
	for section in _skirts[i].size():
		var id: int = _skirts[i][section]
		if id < 0:
			continue
		# The waist pitches with the torso. Hang the fabric in saddle space
		# so the knees stay covered, even when leaning into the slipstream.
		var forward := .5 + .5*cos(PI*float(section+1)/panel_span)
		var gust := sin(_flutter_phase - section*.43 + i*.47)
		var flare := sign_x*(.107 + .128*forward + .07*saddle_swing)
		var pitch := lerpf(.75+.20*_boost, -.24-.05*_boost, smoothstep(.14,.79,forward))
		pitch += gust*(.015+.038*_boost+.05*spark_gust) + .045*_lift
		var cloth := _bone_world(id)
		var hang := Basis(Vector3.RIGHT,pitch) * Basis(Vector3.BACK,flare + _secondary.y*.055)
		cloth.basis = hang * _rest_world[id].basis.orthonormalized()
		_set_global(id,cloth)
		if side_weight>.0:
			# Drape the front panels over the joined knees in saddle space.
			var frame := _bone_world(id)
			var panel := smoothstep(.22,.80,forward)
			var drape := Basis(Vector3.BACK,.953*panel+.016*gust)
			var turn := Basis(Vector3.UP,1.53)
			var seated_flare := Basis(Vector3.BACK,sign_x*.09)
			var target := drape*turn*seated_flare*_rest_world[id].basis.orthonormalized()
			frame.basis = frame.basis.orthonormalized().slerp(target,side_weight)
			_set_global(id,frame)
			_twist(_hems[i][section],Vector3.BACK,-1.02*panel*side_weight)
		elif _hems[i][section]>=0:
			_pose[_hems[i][section]] = _rest[_hems[i][section]]

func _solve(upper: int, lower: int, end: int, target: Vector3, elbow_pole: Vector3) -> void:
	var origin := _bone_world(upper).origin
	var to_end := target - origin
	var distance := to_end.length()
	if distance < .0001:
		return
	var upper_length := _rest_world[upper].origin.distance_to(_rest_world[lower].origin)
	var lower_length := _rest_world[lower].origin.distance_to(_rest_world[end].origin)
	var reach := clampf(distance, absf(upper_length - lower_length) + .001, upper_length + lower_length - .001)
	var forward := to_end / distance
	var pole := (elbow_pole - forward * elbow_pole.dot(forward)).normalized()
	if pole.length_squared() < .001:
		pole = forward.cross(Vector3.UP).normalized()
	var upper_projection := (upper_length * upper_length - lower_length * lower_length
		+ reach * reach) / (2.0 * reach)
	var bend := sqrt(maxf(0.0, upper_length * upper_length - upper_projection * upper_projection))
	var middle := origin + forward * upper_projection + pole * bend
	_aim(upper, lower, middle)
	_aim(lower, end, origin + forward * reach)

func _aim(bone: int, child: int, point: Vector3) -> void:
	var transform := _bone_world(bone)
	var vector := (_bone_world(child).origin - transform.origin).normalized()
	var desired := (point - transform.origin).normalized()
	if vector.length_squared() > .001 and desired.length_squared() > .001:
		transform.basis = (Basis(Quaternion(vector, desired)) * transform.basis).orthonormalized()
		_set_global(bone, transform)

func _twist(id: int, axis: Vector3, radians: float) -> void:
	if id >= 0:
		var value := _bone_world(id)
		value.basis = (Basis(axis, radians) * value.basis).orthonormalized()
		_set_global(id, value)

func _match(id: int, basis_bone: int) -> void:
	if id >= 0 and basis_bone >= 0:
		# Rigify uses helper bones for the limb, eye and breast attachments.
		# Carry over their parent motion when exporting only deform bones.
		_set_global(id, _bone_world(basis_bone) * _rest_world[basis_bone].affine_inverse() * _rest_world[id])

func _bone_world(id: int) -> Transform3D:
	if id < 0:
		return Transform3D.IDENTITY
	var frame: Transform3D = _pose.get(id, _rest[id])
	return _bone_world(_parents[id]) * frame

func _set_global(id: int, value: Transform3D) -> void:
	_pose[id] = _bone_world(_parents[id]).affine_inverse() * value


## Crouches down smoothly and lifts the chest lid from bottom to top without clipping.
func pose_chest_open(delta: float, phase: float, chest_scale: float = 1.0) -> void:
	if not _ready_to_pose:
		return
	if _mounted:
		set_mounted(false)
	var dt := maxf(delta, 0.0)
	_elapsed += dt
	var crouch := smoothstep(0.0, 0.30, phase) * (1.0 - smoothstep(0.76, 1.0, phase))
	var lift_u := smoothstep(0.32, 0.78, phase)
	var reach := smoothstep(0.18, 0.34, phase) * (1.0 - smoothstep(0.74, 0.96, phase))
	_pose.clear()
	var root_bone := _body_bones[5]
	var pelvis := _rest_world[root_bone]
	var drop := lerpf(0.24, 0.09, lift_u) * crouch
	pelvis.origin += Vector3(0.0, -drop, -0.05 * crouch)
	pelvis.basis = Basis(Vector3.RIGHT, 0.16 * crouch) * pelvis.basis
	_set_global(root_bone, pelvis)

	var torso_lean := 0.34 * crouch - 0.14 * lift_u
	_twist(_body_bones[0], Vector3.RIGHT, torso_lean * 0.48)
	_twist(_body_bones[1], Vector3.RIGHT, torso_lean * 0.32)
	_twist(_body_bones[2], Vector3.RIGHT, torso_lean * 0.22)
	var head_pitch := lerpf(-0.18, -0.44, lift_u) * crouch
	_twist(_body_bones[3], Vector3.RIGHT, head_pitch * 0.45)
	_twist(_body_bones[4], Vector3.RIGHT, head_pitch * 0.55)
	for id in _face_bones:
		_match(id, _body_bones[4])
	for id in _chest_bones:
		_match(id, _body_bones[2])

	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var leg := _legs[i]
		_match(leg[0], root_bone)
		var ankle_rest := _rest_world[leg[2]].origin
		var foot_at := Vector3(ankle_rest.x + side * 0.045 * crouch, ankle_rest.y, ankle_rest.z - 0.06 * crouch)
		_solve(leg[0], leg[1], leg[2], foot_at, Vector3(side * 0.46, -0.05, 1.0))
		var planted := _bone_world(leg[2])
		planted.basis = _rest_world[leg[2]].basis
		_set_global(leg[2], planted)
		_pose_ground_skirt(i, _bone_world(leg[1]).origin)

		var arm := _arms[i]
		_match(arm[7], _body_bones[2])
		_match(arm[0], arm[7])
		var shoulder := _bone_world(arm[0]).origin
		var relaxed := Vector3(side * 0.18, shoulder.y - 0.34, shoulder.z + 0.06)
		var lid_y := lerpf(0.34, 0.88, lift_u) * chest_scale
		var lid_z := lerpf(0.47, 0.34, lift_u)
		var open_wrist := Vector3(side * 0.15 * clampf(chest_scale, 0.9, 1.25), lid_y, lid_z)
		var wrist := relaxed.lerp(open_wrist, reach)
		_solve(arm[0], arm[1], arm[2], wrist, Vector3(side * 0.52, -0.35, -0.45))
		var hand := _bone_world(arm[2])
		var forearm := _bone_world(arm[1]).origin
		var desired := (hand.origin - forearm).normalized()
		var palm_axis := (_rest_world[arm[5]].origin - _rest_world[arm[2]].origin).normalized()
		var across := (_rest_world[arm[4]].origin - _rest_world[arm[6]].origin).normalized()
		hand.basis = (_hand_frame(desired, Vector3.UP) * _hand_frame(palm_axis, across).inverse() * _rest_world[arm[2]].basis).orthonormalized()
		_set_global(arm[2], hand)
		_match(arm[3], arm[2])

	_pose_fingers(0.45 + 0.40 * reach)
	_spring(dt, Vector3(0.18 * crouch, 0.0, 0.0))
	_pose_wind()
	_present_pose(dt)


## Upper body trapped in mimic jaws while legs flail and kick rapidly to break free.
func pose_mimic_struggle(delta: float, clock: float, kick_boost: float = 0.0) -> void:
	if not _ready_to_pose:
		return
	if _mounted:
		set_mounted(false)
	var dt := maxf(delta, 0.0)
	_elapsed += dt
	_pose.clear()
	var root_bone := _body_bones[5]
	var pelvis := _rest_world[root_bone]
	var bounce := 0.03 * sin(clock * 15.0)
	pelvis.origin += Vector3(0.02 * sin(clock * 11.0), -0.34 + bounce, 0.14)
	pelvis.basis = Basis(Vector3.RIGHT, 1.32 + 0.06 * sin(clock * 13.0)) * Basis(Vector3.UP, 0.07 * sin(clock * 9.5)) * pelvis.basis
	_set_global(root_bone, pelvis)

	_twist(_body_bones[0], Vector3.RIGHT, 0.14)
	_twist(_body_bones[1], Vector3.RIGHT, 0.10)
	_twist(_body_bones[2], Vector3.RIGHT, 0.08)
	_twist(_body_bones[3], Vector3.RIGHT, -0.15)
	_twist(_body_bones[4], Vector3.RIGHT, -0.10)
	for id in _face_bones:
		_match(id, _body_bones[4])
	for id in _chest_bones:
		_match(id, _body_bones[2])

	var amp := 1.0 + 0.45 * kick_boost
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var leg := _legs[i]
		_match(leg[0], root_bone)
		var k := sin(clock * 17.5 + float(i) * PI)
		var lift := cos(clock * 17.5 + float(i) * PI)
		var ankle_target := pelvis.origin + Vector3(side * (0.14 + 0.04 * lift), 0.18 + 0.22 * k * amp, -0.58 - 0.16 * lift * amp)
		_solve(leg[0], leg[1], leg[2], ankle_target, Vector3(side * 0.24, 0.85, 0.25))
		var foot := _bone_world(leg[2])
		foot.basis = Basis(Vector3.RIGHT, -0.45 + 0.32 * k) * _rest_world[leg[2]].basis
		_set_global(leg[2], foot)
		_pose_ground_skirt(i, _bone_world(leg[1]).origin)

		var arm := _arms[i]
		_match(arm[7], _body_bones[2])
		_match(arm[0], arm[7])
		var push_at := pelvis.origin + Vector3(side * 0.28, -0.04 + 0.04 * k, 0.22)
		_solve(arm[0], arm[1], arm[2], push_at, Vector3(side * 0.72, 0.40, -0.30))
		_match(arm[3], arm[2])

	_pose_fingers(0.25)
	_spring(dt, Vector3(0.45 + 0.25 * kick_boost, 0.28 * sin(clock * 12.0), 0.35))
	_pose_wind()
	_present_pose(dt)

## Pose the user's rig in its local frame, leaving locomotion and combat IK untouched.
## Returned origin is the midpoint of the eyes; +Z points toward the photographer.
func pose_selfie(raised: bool, prop: Node3D) -> Transform3D:
	if not _ready_to_pose: return global_transform * Transform3D(Basis(Vector3.UP,PI),Vector3.UP*1.32)
	var head := _body_bones[4]
	var frame := _bone_world(head) * _rest_world[head].affine_inverse()
	frame.origin = (frame * (_rest_world[_face_bones[0]].origin+_rest_world[_face_bones[1]].origin)*.5)
	frame.basis = frame.basis.orthonormalized()
	for i in 2:
		var arm := _arms[i]
		var raised_sign := Vector3(-.210,.009,.163)
		var low_sign := Vector3(-.071,-.245,.218)
		var target := (raised_sign if raised else low_sign) if i==1 else Vector3(.192,-.171,.309)
		var elbow := Vector3(.62,-.52,-.08) if i==0 else Vector3(-.9,-.42,-.05)
		_solve(arm[0],arm[1],arm[2],frame*target,frame.basis*elbow)
		var wrist := arm[2]
		var palm := _bone_world(wrist)
		var along := _rest_world[arm[5]].origin-_rest_world[wrist].origin
		var across := _rest_world[arm[4]].origin-_rest_world[arm[6]].origin
		var lift := Vector3(.18,1.,.08).normalized() if i==1 else Vector3(-.22,.86,.4).normalized()
		var turn := _hand_frame(lift,Vector3.RIGHT if i==1 else Vector3.LEFT)*_hand_frame(along.normalized(),across).inverse()
		palm.basis = frame.basis*turn*_rest_world[wrist].basis
		_set_global(wrist,palm)
		_match(arm[3],wrist)
		for finger in _finger_curls:
			if int(finger.y)!=i: continue
			var id := int(finger.x)
			var key := String(_skeleton.get_bone_name(id))
			_pose[id] = _rest[id]
			if finger.w > .5: _match(id,wrist)
			if i==1 and ("f_index" in key or "f_middle" in key):
				if finger.w > .5:
					_twist(id,frame.basis.z,-.23 if "index" in key else .27)
			else:
				_twist(id,frame.basis.x,finger.z*(1.84 if i==1 else 1.08))
		if i==0:
			var center := palm.origin+frame.basis*Vector3(-.049,.054,.012)
			prop.global_transform = _skeleton.global_transform * Transform3D(frame.basis*Basis(Vector3.UP,-2.78),center)
	_present_pose(MODE_BLEND_TIME, false)
	return _skeleton.global_transform*frame
