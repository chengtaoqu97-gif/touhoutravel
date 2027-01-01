extends RefCounted
## Full dynamic & interactive anime facial expression system for Marisa.
## Drives 18 facial blend shapes, eye gaze joints, cheek blush, and iris sparkle
## across natural non-smiling idle life, flight, diving, dialogue, combat, and photo mode.

const ExpressiveGaze = preload("res://addons/aster_motion/expressive_gaze.gd")

const BLINK_PERIOD := 5.0
const BLINK_LEAD := .083
const CLOSE_TIME := .076
const HOLD_UNTIL := .105
const OPEN_UNTIL := .242

enum Mood {
	AUTO,
	CALM,
	SMILE,
	SMIRK,
	HAPPY,
	WINK,
	FOCUSED,
	SURPRISED,
	SHY,
	DEADPAN,
	POUT,
	CRY_LAUGH,
}

const MOOD_LABELS := [
	"自动",
	"平静",
	"微笑",
	"得意",
	"开心",
	"Wink",
	"认真",
	"惊讶",
	"害羞",
	"盯—",
	"鼓嘴",
	"哭笑",
]

# Photo-mode expression table (indices 0, 1, 2 preserved for existing tests & muscle memory).
const PHOTO_LABELS := ["微笑", "Wink", "哭笑", "平静", "得意", "开心", "认真", "惊讶", "害羞", "盯—", "鼓嘴"]
const PHOTO_MOODS := [
	Mood.SMILE,
	Mood.WINK,
	Mood.CRY_LAUGH,
	Mood.CALM,
	Mood.SMIRK,
	Mood.HAPPY,
	Mood.FOCUSED,
	Mood.SURPRISED,
	Mood.SHY,
	Mood.DEADPAN,
	Mood.POUT,
]

# Public gameplay inputs updated by world.gd, scarlet_visit.gd, and marisa_combat.gd.
var combat_strength := 0.0
var focus_mode := 0.0
var diving_submerged := false
var oxygen_ratio := 1.0
var talking := false
var manual_mood: int = Mood.AUTO

var _focus := 0.0
var _face: MeshInstance3D
var _skin_mat: ShaderMaterial
var _detail_mat: ShaderMaterial
var _rig: Skeleton3D
var _rider: Node
var _gaze_solver := ExpressiveGaze.new()

# Blend shape indices (18 shapes on upgraded Marisa; graceful fallback to -1 on legacy mesh).
var _shapes: Dictionary = {}
const SHAPE_NAMES := [
	&"まばたき", &"ウィンク", &"笑う", &"じと目", &"びっくり", &"はうっ", &"キリッ",
	&"にこり", &"下", &"困る", &"怒り", &"片眉上げ",
	&"口角上げ", &"にやり", &"あ", &"お", &"むぅ", &"くいしばり",
]

# The animated expression remains intact behind the short, independent blink.
const LIDS := [&"ウィンク", &"笑う", &"じと目", &"びっくり", &"はうっ", &"キリッ"]
const LIPS := [&"あ", &"お", &"くいしばり", &"むぅ"]
var _expression: Dictionary = {}
var _weights: Dictionary = {}
var _blush := 0.0
var _sparkle := 0.0
var _head := -1
var _head_rest_inverse := Basis.IDENTITY
var _eyes := PackedInt32Array()
var _eye_parents := PackedInt32Array()
var _eyes_in_head: Array[Transform3D] = []
var _elapsed := 0.0
var _idle_age := 0.0
var _mood := 0.0
var _confidence := 0.0
var _gaze := Vector2.ZERO

# Reactive event timers (seconds remaining).
var _hit_timer := 0.0
var _shout_timer := 0.0
var _graze_timer := 0.0
var _celebrate_timer := 0.0
var _surprise_timer := 0.0
var _shy_timer := 0.0

func bind(avatar: Node3D) -> void:
	combat_strength = 0.0
	focus_mode = 0.0
	diving_submerged = false
	oxygen_ratio = 1.0
	talking = false
	manual_mood = Mood.AUTO
	_focus = 0.0
	_face = null
	_skin_mat = null
	_detail_mat = null
	_rig = null
	_rider = avatar
	_gaze_solver.reset()
	_shapes.clear()
	_weights.clear()
	_expression.clear()
	_blush = 0.0
	_sparkle = 0.0
	_head = -1
	_eyes.clear()
	_eye_parents.clear()
	_eyes_in_head.clear()
	_elapsed = 0.0
	_idle_age = 0.0
	_mood = 0.0
	_confidence = 0.0
	_gaze = Vector2.ZERO
	_hit_timer = 0.0
	_shout_timer = 0.0
	_graze_timer = 0.0
	_celebrate_timer = 0.0
	_surprise_timer = 0.0
	_shy_timer = 0.0
	for node in avatar.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.find_blend_shape_by_name(&"まばたき") >= 0:
			_face = mesh
			break
	if is_instance_valid(_face):
		for key in SHAPE_NAMES:
			_shapes[key] = _face.find_blend_shape_by_name(key)
			_expression[key] = 0.0
			_weights[key] = 0.0
		if _face.mesh != null:
			if _face.mesh.get_surface_count() > 0:
				_skin_mat = _face.get_active_material(0) as ShaderMaterial
			if _face.mesh.get_surface_count() > 1:
				_detail_mat = _face.get_active_material(1) as ShaderMaterial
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

# --- Reactive Gameplay Event Triggers ---

func trigger_hit(duration: float = 0.95) -> void:
	_hit_timer = maxf(_hit_timer, duration)

func trigger_shout(duration: float = 1.65) -> void:
	_shout_timer = maxf(_shout_timer, duration)

func trigger_graze(duration: float = 0.85) -> void:
	_graze_timer = maxf(_graze_timer, duration)

func trigger_celebrate(duration: float = 3.2) -> void:
	_celebrate_timer = maxf(_celebrate_timer, duration)

func trigger_surprise(duration: float = 1.35) -> void:
	_surprise_timer = maxf(_surprise_timer, duration)

func trigger_shy(duration: float = 2.4) -> void:
	_shy_timer = maxf(_shy_timer, duration)

func set_manual_mood(mood: int) -> String:
	manual_mood = clampi(mood, 0, MOOD_LABELS.size() - 1)
	return MOOD_LABELS[manual_mood]

func cycle_manual_mood(step: int = 1) -> String:
	manual_mood = posmod(manual_mood + step, MOOD_LABELS.size())
	return MOOD_LABELS[manual_mood]

func current_mood_label() -> String:
	return MOOD_LABELS[clampi(manual_mood, 0, MOOD_LABELS.size() - 1)]

func _preset_profile(mood: int) -> Dictionary:
	# Returns {shape_name: weight, "blush": float, "sparkle": float, "gaze": Vector2, "allow_blink": bool}
	match mood:
		Mood.CALM:
			return {"blush": 0.0, "sparkle": 0.0, "allow_blink": true}
		Mood.SMILE:
			return {&"口角上げ": 0.82, &"にこり": 0.36, &"笑う": 0.14, "blush": 0.22, "sparkle": 0.25, "allow_blink": true}
		Mood.SMIRK:
			return {&"にやり": 0.96, &"片眉上げ": 0.88, &"キリッ": 0.34, "blush": 0.08, "sparkle": 0.38, "allow_blink": true}
		Mood.HAPPY:
			return {&"笑う": 0.96, &"口角上げ": 0.86, &"あ": 0.64, &"にこり": 0.56, "blush": 0.48, "sparkle": 0.55, "allow_blink": false}
		Mood.WINK:
			return {&"ウィンク": 1.0, &"口角上げ": 0.82, &"にこり": 0.42, &"あ": 0.18, "blush": 0.36, "sparkle": 0.42, "allow_blink": false}
		Mood.FOCUSED:
			return {&"キリッ": 0.88, &"怒り": 0.54, &"下": 0.28, &"くいしばり": 0.38, "blush": 0.0, "sparkle": 0.32, "allow_blink": true}
		Mood.SURPRISED:
			return {&"びっくり": 1.0, &"お": 0.86, "blush": 0.18, "sparkle": 0.72, "allow_blink": true}
		Mood.SHY:
			return {&"困る": 0.82, &"口角上げ": 0.24, &"お": 0.18, &"じと目": 0.18, "blush": 0.95, "sparkle": 0.10, "gaze": Vector2(0.06, -0.05), "allow_blink": true}
		Mood.DEADPAN:
			return {&"じと目": 0.95, &"下": 0.26, "blush": 0.0, "sparkle": -0.32, "allow_blink": true}
		Mood.POUT:
			return {&"むぅ": 1.0, &"困る": 0.42, &"下": 0.36, &"じと目": 0.30, "blush": 0.46, "sparkle": 0.0, "allow_blink": true}
		Mood.CRY_LAUGH:
			return {&"笑う": 0.96, &"口角上げ": 0.88, &"あ": 0.68, &"困る": 0.82, &"下": 0.35, "blush": 0.58, "sparkle": 0.45, "allow_blink": false}
	return {"blush": 0.0, "sparkle": 0.0, "allow_blink": true}

func _evaluate_auto_targets(speed: float, mounted: bool, summoning: float) -> Dictionary:
	var targets: Dictionary = {}
	var blush := 0.0
	var sparkle := 0.0
	var gaze_bias := Vector2.ZERO
	var suppress_blink := false

	# Priority 1: Taking bullet damage or mimic bite -> instant > < wince!
	if _hit_timer > 0.0:
		var w := clampf(_hit_timer / 0.25, 0.0, 1.0)
		targets[&"はうっ"] = 0.98 * w
		targets[&"困る"] = 0.78 * w
		targets[&"くいしばり"] = 0.86 * w
		blush = 0.22 * w
		sparkle = -0.25 * w
		suppress_blink = w > 0.5
		return {"shapes": targets, "blush": blush, "sparkle": sparkle, "gaze": gaze_bias, "suppress_blink": suppress_blink}

	# Priority 2: Master Spark / big spellcard battle shout!
	if _shout_timer > 0.0:
		var w := clampf(_shout_timer / 0.28, 0.0, 1.0)
		targets[&"キリッ"] = 0.95 * w
		targets[&"怒り"] = 0.92 * w
		targets[&"あ"] = (0.78 + 0.14 * sin(_elapsed * 18.0)) * w
		sparkle = 0.88 * w
		return {"shapes": targets, "blush": 0.12 * w, "sparkle": sparkle, "gaze": gaze_bias, "suppress_blink": false}

	# Priority 3: Sudden surprise (Mimic / chest / boss ambush)
	if _surprise_timer > 0.0:
		var w := clampf(_surprise_timer / 0.30, 0.0, 1.0)
		targets[&"びっくり"] = 0.95 * w
		targets[&"お"] = 0.84 * w
		blush = 0.18 * w
		sparkle = 0.70 * w
		return {"shapes": targets, "blush": blush, "sparkle": sparkle, "gaze": gaze_bias, "suppress_blink": false}

	# Priority 4: Underwater breath-hold (puffed cheeks -> flustered when low oxygen!)
	if diving_submerged:
		var low_o2 := 1.0 - smoothstep(0.12, 0.42, oxygen_ratio)
		targets[&"むぅ"] = lerpf(0.95, 0.45, low_o2)
		targets[&"下"] = 0.24 * (1.0 - low_o2)
		targets[&"困る"] = 0.85 * low_o2
		targets[&"くいしばり"] = 0.45 * low_o2
		blush = 0.34 + 0.36 * low_o2
		return {"shapes": targets, "blush": blush, "sparkle": -0.1 * low_o2, "gaze": gaze_bias, "suppress_blink": false}

	# Priority 5: Active combat / low-speed danmaku focus -> sharp, serious, ZERO smile!
	var fight_w := maxf(_focus, focus_mode)
	if fight_w > 0.15:
		targets[&"キリッ"] = clampf(0.86 * fight_w + 0.14 * focus_mode, 0.0, 1.0)
		targets[&"怒り"] = 0.48 * fight_w + 0.24 * focus_mode
		targets[&"下"] = 0.30 * fight_w
		targets[&"くいしばり"] = 0.34 * fight_w + 0.22 * focus_mode
		sparkle = 0.30 * fight_w + 0.35 * focus_mode
		# Thrilling graze pulse gives Marisa a brief signature cheeky smirk mid-fight!
		if _graze_timer > 0.0:
			var gw := clampf(_graze_timer / 0.25, 0.0, 1.0)
			targets[&"にやり"] = 0.82 * gw
			targets[&"片眉上げ"] = 0.48 * gw
			targets[&"くいしばり"] *= (1.0 - 0.85 * gw)
			sparkle = maxf(sparkle, 0.62 * gw)
		return {"shapes": targets, "blush": 0.05 * fight_w, "sparkle": sparkle, "gaze": gaze_bias, "suppress_blink": false}

	# Priority 6: Victory / chest celebration or broom summon joy!
	if _celebrate_timer > 0.0 or summoning > 0.18:
		var cw := maxf(clampf(_celebrate_timer / 0.45, 0.0, 1.0), smoothstep(0.15, 0.75, summoning))
		targets[&"笑う"] = 0.78 * cw
		targets[&"口角上げ"] = 0.86 * cw
		targets[&"あ"] = 0.46 * cw
		targets[&"にこり"] = 0.50 * cw
		blush = 0.42 * cw
		sparkle = 0.55 * cw
		suppress_blink = cw > 0.65
		return {"shapes": targets, "blush": blush, "sparkle": sparkle, "gaze": gaze_bias, "suppress_blink": suppress_blink}

	# Priority 7: Shy reaction
	if _shy_timer > 0.0:
		var sw := clampf(_shy_timer / 0.45, 0.0, 1.0)
		targets[&"困る"] = 0.76 * sw
		targets[&"口角上げ"] = 0.22 * sw
		targets[&"じと目"] = 0.16 * sw
		blush = 0.90 * sw
		gaze_bias = Vector2(0.05, -0.04) * sw
		return {"shapes": targets, "blush": blush, "sparkle": 0.08 * sw, "gaze": gaze_bias, "suppress_blink": false}

	# Priority 8: High-speed broom boost -> confident cheeky Marisa smirk + wind squint!
	if _confidence > 0.12:
		var c := _confidence
		targets[&"にやり"] = 0.88 * c
		targets[&"片眉上げ"] = 0.68 * c
		targets[&"キリッ"] = 0.44 * c
		targets[&"じと目"] = 0.24 * smoothstep(0.55, 0.98, c)
		blush = 0.14 * c
		sparkle = 0.45 * c
		return {"shapes": targets, "blush": blush, "sparkle": sparkle, "gaze": gaze_bias, "suppress_blink": false}

	# Priority 9: Dialogue active -> attentive listening & gentle animated lip-sync!
	if talking:
		# Alternate rounded vowels with open ones and give the jaw a rest between phrases.
		var phrase := smoothstep(-0.85, -0.25, sin(_elapsed * 3.6 + 0.45 * sin(_elapsed * 1.3)))
		var syllable := phrase * maxf(0.0, sin(_elapsed * 16.4) * 0.65 + sin(_elapsed * 24.8) * 0.35)
		targets[&"あ"] = 0.34 * syllable
		targets[&"お"] = 0.23 * phrase * (1.0 - syllable) * maxf(0.0, cos(_elapsed * 12.9))
		targets[&"にこり"] = 0.22
		targets[&"口角上げ"] = 0.26
		sparkle = 0.20
		return {"shapes": targets, "blush": 0.10, "sparkle": sparkle, "gaze": gaze_bias, "suppress_blink": false}

	# Default: Dynamic, non-smiling organic exploration & idle cycle!
	# When moving briskly or flying gently: attentive focused/alert face, NOT fixed smile.
	if mounted or absf(speed) > 2.2:
		var fast := smoothstep(2.2, 14.0 if mounted else 4.2, absf(speed))
		targets[&"キリッ"] = 0.26 * fast
		targets[&"にやり"] = 0.22 * fast * maxf(0.0, sin(_elapsed * 0.45))
		targets[&"にこり"] = 0.14 * (1.0 - fast)
		sparkle = 0.18 * fast
		return {"shapes": targets, "blush": 0.04 * fast, "sparkle": sparkle, "gaze": gaze_bias, "suppress_blink": false}

	# Standing still / slow stroll: cycle organically through Calm (neutral), Curious,
	# brief Touhou Deadpan (じと目), and occasional soft fleeting smirk — NEVER frozen smiling!
	var cycle := fposmod(_idle_age, 22.0)
	if cycle < 9.0:
		# Calm composed neutral (default rest face!)
		pass
	elif cycle < 13.0:
		# Curious observant gaze around Gensokyo
		var cw := smoothstep(9.0, 10.0, cycle) * (1.0 - smoothstep(12.0, 13.0, cycle))
		targets[&"にこり"] = 0.34 * cw
		targets[&"お"] = 0.14 * cw
		targets[&"片眉上げ"] = 0.24 * cw
		gaze_bias = Vector2(0.048 * cos(cycle * 1.65), 0.026) * cw
		sparkle = 0.22 * cw
	elif cycle < 18.0:
		# Classic Marisa relaxed / half-lidded じと目 daydream
		var dw := smoothstep(13.0, 14.2, cycle) * (1.0 - smoothstep(16.8, 18.0, cycle))
		targets[&"じと目"] = 0.68 * dw
		targets[&"下"] = 0.18 * dw
		sparkle = -0.22 * dw
	else:
		# Brief warm passing cheeky smirk before returning to calm neutral
		var sw := smoothstep(18.0, 19.0, cycle) * (1.0 - smoothstep(21.0, 22.0, cycle))
		targets[&"にやり"] = 0.56 * sw
		targets[&"片眉上げ"] = 0.35 * sw
		blush = 0.10 * sw
		sparkle = 0.18 * sw
	return {"shapes": targets, "blush": blush, "sparkle": sparkle, "gaze": gaze_bias, "suppress_blink": false}

func tick(delta: float, speed: float, bank: float, lift: float, mounted: bool,
		boost: float = 0.0, summoning: float = 0.0) -> void:
	_elapsed += delta
	if delta > 0.0:
		_hit_timer = maxf(0.0, _hit_timer - delta)
		_shout_timer = maxf(0.0, _shout_timer - delta)
		_graze_timer = maxf(0.0, _graze_timer - delta)
		_celebrate_timer = maxf(0.0, _celebrate_timer - delta)
		_surprise_timer = maxf(0.0, _surprise_timer - delta)
		_shy_timer = maxf(0.0, _shy_timer - delta)
		if not mounted and absf(speed) < 0.8 and combat_strength < 0.1:
			_idle_age += delta
		else:
			_idle_age = 0.0

	var blink := _blink_weight()
	var activity := smoothstep(.4, 16.0 if mounted else 3.5, absf(speed))
	_mood = lerpf(_mood, activity, 1.0 - exp(-delta * 3.7))
	_confidence = lerpf(_confidence, smoothstep(.15, .94, boost), 1.0 - exp(-delta * 5.5))
	_focus = move_toward(_focus, clampf(combat_strength, 0.0, 1.0), delta * 4.8)

	var idle_gaze := Vector2.ZERO
	if is_instance_valid(_rider) and not mounted and _rider.has_method("idle_gaze_offset"):
		idle_gaze = _rider.idle_gaze_offset()

	# Resolve target weights from manual override (unless interrupted by combat damage/Master Spark) or dynamic auto state machine!
	var targets: Dictionary = {}
	var target_blush := 0.0
	var target_sparkle := 0.0
	var gaze_bias := Vector2.ZERO
	var allow_blink := true

	if manual_mood != Mood.AUTO and _hit_timer <= 0.0 and _shout_timer <= 0.0:
		var prof := _preset_profile(manual_mood)
		targets = prof
		target_blush = float(prof.get("blush", 0.0))
		target_sparkle = float(prof.get("sparkle", 0.0))
		gaze_bias = prof.get("gaze", Vector2.ZERO)
		allow_blink = bool(prof.get("allow_blink", true))
	else:
		var auto := _evaluate_auto_targets(speed, mounted, summoning)
		targets = auto["shapes"]
		target_blush = float(auto["blush"])
		target_sparkle = float(auto["sparkle"])
		gaze_bias = auto["gaze"]
		allow_blink = not bool(auto["suppress_blink"])

	var ahead := Vector2(
		clampf(bank, -.36, .36) * -.29 + idle_gaze.x * 0.65,
		clampf(lift, -1.0, 1.0) * .039 + idle_gaze.y * 0.65
	) + gaze_bias
	ahead = ahead.lerp(Vector2(-.023, -.018), _focus * .77)
	var alert := clampf(summoning * 0.7 + _confidence * 0.35 + (0.8 if _surprise_timer > 0.0 else 0.0), 0.0, 1.0)
	var amusement := clampf(0.18 + 0.16 * _mood + 0.38 * summoning, 0.0, 1.0)
	var eff_blink := blink if allow_blink else 0.0
	_gaze_solver.sample(_elapsed, ahead, Vector2.ZERO, _focus, alert, amusement, eff_blink, 1.0)

	if not is_instance_valid(_face):
		return
	var reactive := _hit_timer > 0.0 or _shout_timer > 0.0 or _surprise_timer > 0.0
	var blink_free := 1.0 - eff_blink
	for key in SHAPE_NAMES:
		var goal := float(targets.get(key, 0.0))
		var lid: bool = key in LIDS
		var lip: bool = key in LIPS
		var rate := 13.0 if lid else (16.0 if lip else 8.5)
		if reactive:
			rate = 23.0 if lid else 18.0
		var k := 1.0 if delta <= 0.0 else 1.0 - exp(-delta * rate)
		var cur := lerpf(float(_expression[key]), goal, k)
		if absf(cur - goal) < 0.0005:
			cur = goal
		_expression[key] = cur
		# Mask AFTER easing. Otherwise the previous mood can still displace
		# the eyelids when the blink is already fully closed.
		var value := cur * blink_free if lid else cur
		if key == &"まばたき":
			value = eff_blink
		if value != _weights[key]:
			_weights[key] = value
			_apply_shape_key(key, value)

	# Warmth lingers a little longer than the smile. Catchlights respond first.
	_blush = lerpf(_blush, target_blush, 1.0 if delta <= 0.0 else 1.0 - exp(-delta * 4.8))
	_sparkle = lerpf(_sparkle, target_sparkle, 1.0 if delta <= 0.0 else 1.0 - exp(-delta * 12.0))
	_apply_shader_params(_blush, _sparkle)
	_gaze = _gaze.lerp(_gaze_solver.gaze, 1.0 if delta <= 0.0 else 1.0 - exp(-delta * 10.0))
	_pose_eyes(_gaze * (1.0 - _closed_weight()))

func _closed_weight() -> float:
	return clampf(float(_weights[&"まばたき"]) + float(_weights[&"笑う"]) + float(_weights[&"はうっ"]), 0.0, 1.0)

func _blink_weight() -> float:
	# Full closure includes the 5-second boundary. Closing is faster than
	# reopening, and the short hold preserves the blink at mobile frame rates.
	if _elapsed < BLINK_PERIOD - BLINK_LEAD:
		return 0.0
	var phase := fposmod(_elapsed + BLINK_LEAD, BLINK_PERIOD)
	return smoothstep(0.0, CLOSE_TIME, phase) * (1.0 - smoothstep(HOLD_UNTIL, OPEN_UNTIL, phase))

func _apply_shape_key(key: StringName, value: float) -> void:
	var idx: int = int(_shapes.get(key, -1))
	if idx >= 0:
		_face.set_blend_shape_value(idx, value)

func _apply_shader_params(blush: float, sparkle: float) -> void:
	var close_r := _closed_weight()
	var close_l := minf(1.0, close_r + float(_weights[&"ウィンク"]))
	if is_instance_valid(_skin_mat):
		_skin_mat.set_shader_parameter("face_blush", blush)
		_skin_mat.set_shader_parameter("close_eye_l", close_l)
		_skin_mat.set_shader_parameter("close_eye_r", close_r)
	if is_instance_valid(_detail_mat):
		_detail_mat.set_shader_parameter("eye_sparkle", sparkle)
		_detail_mat.set_shader_parameter("close_eye_l", close_l)
		_detail_mat.set_shader_parameter("close_eye_r", close_r)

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
	if not is_instance_valid(_face):
		return
	var idx := clampi(expression, 0, PHOTO_MOODS.size() - 1)
	var mood: int = PHOTO_MOODS[idx]
	var prof := _preset_profile(mood)
	for key in SHAPE_NAMES:
		var val := float(prof.get(key, 0.0))
		_expression[key] = val
		_weights[key] = val
		_apply_shape_key(key, val)
	_blush = float(prof.get("blush", 0.0))
	_sparkle = float(prof.get("sparkle", 0.0))
	_apply_shader_params(_blush, _sparkle)
	_pose_eyes(prof.get("gaze", Vector2.ZERO))

func end_photo() -> void:
	if is_instance_valid(_face):
		for key in SHAPE_NAMES:
			_expression[key] = 0.0
			_weights[key] = 0.0
			_apply_shape_key(key, 0.0)
		_blush = 0.0
		_sparkle = 0.0
		_apply_shader_params(0.0, 0.0)
	tick(0.0, 0.0, 0.0, 0.0, false)
