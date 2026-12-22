extends Node3D
## Feet at the origin, local +Z faces the player. The encounter supplies action time,
## not wall time: the palm, heel and warning trajectory all peak at progress 0.5.
## Game-pack-only conversion of アールビット's 紅美鈴 Ver. 2.00. © 上海アリス幻樂団 ZUN.
const MODEL_PATH := "res://boss/meiling/meiling.glb"
const CastMotion = preload("res://scripts/boss/cast_motion.gd")
var motion: CastMotion
const AsterActor = preload("res://scripts/player/aster_actor.gd")
const RAINBOW := [Color("#ff465a"), Color("#ff9b3f"), Color("#ffed60"),
	Color("#5fff85"), Color("#3cf9ff"), Color("#6687ff"), Color("#d96cff")]
const STRIKES := ["palm", "punch", "kick", "spin", "typhoon", "stomp", "dance"]

class Limb:
	var start: int
	var bend: int
	var end: int
	var upper: Vector3
	var lower: Vector3
	var side: float
	var rest_hand: Basis
	var fingers := PackedInt32Array()

var rig: Skeleton3D
var aster := AsterActor.new()
var figure: Node3D
var _face: MeshInstance3D
var _bones := {}
var _arms: Array[Limb] = []
var _legs: Array[Limb] = []
var _zzz: Label3D
var _ripple: MeshInstance3D
var _rip_mat: StandardMaterial3D
var _rip_time := 1.0
var _clock := 0.0
var _tilt := Vector2.ZERO
var _spring := Vector2.ZERO
var _wind := Vector2.ZERO
var _last_move := ""
var _last_progress := 0.0
var _blend := 1.0
var _dance_side := 1.0

func _ready() -> void:
	setup()

func setup() -> void:
	if figure != null:
		return
	var packed: PackedScene = load(MODEL_PATH) if ResourceLoader.exists(MODEL_PATH) else null
	if not packed:
		# The public source archive deliberately does not redistribute the model.
		# The signed APK and playable browser pack always include the licensed art.
		figure = MeshInstance3D.new()
		var marker := CapsuleMesh.new()
		marker.radius = .38
		marker.height = 1.66
		var jade := StandardMaterial3D.new()
		jade.albedo_color = Color("#5cbe89")
		marker.material = jade
		figure.mesh = marker
		figure.position.y = .83
		add_child(figure)
		return
	figure = packed.instantiate() as Node3D
	add_child(figure)
	rig = figure.get_node("Skeleton3D") as Skeleton3D
	_face = rig.get_node("MeilingFace") as MeshInstance3D
	for i in rig.get_bone_count():
		_bones[rig.get_bone_name(i)] = i
	for suffix: String in ["L", "R"]:
		var arm := _limb("Arm", "Elbow", "Wrist", suffix)
		var s := arm.side
		arm.rest_hand = _frame(Vector3(s * .81, -.59, 0), Vector3(-s * .59, -.81, 0)).inverse()
		for f in 5:
			for j in 2:
				arm.fingers.append(_bones["Digit%s%d%d" % [suffix, f, j]])
		_arms.append(arm)
		_legs.append(_limb("Thigh", "Knee", "Foot", suffix))
	for node in figure.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		mesh.extra_cull_margin = .65
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.get_active_material(i).duplicate() as StandardMaterial3D
			mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
			mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
			mat.roughness = .91
			mat.rim_enabled = mesh != _face
			mat.rim = .14
			mat.rim_tint = .52
			mesh.set_surface_override_material(i, mat)
	aster.reset(2.3)
	motion = CastMotion.new()
	motion.bind(figure, rig, CastMotion.Role.MEILING)
	_make_effects()
	step(0.0, "sleep")

func _limb(a: String, b: String, c: String, suffix: String) -> Limb:
	var limb := Limb.new()
	limb.side = 1.0 if suffix == "L" else -1.0
	limb.start = _bones[a + suffix]
	limb.bend = _bones[b + suffix]
	limb.end = _bones[c + suffix]
	limb.upper = rig.get_bone_rest(limb.bend).origin
	limb.lower = rig.get_bone_rest(limb.end).origin
	return limb

func _frame(forward: Vector3, normal: Vector3) -> Basis:
	var x := forward.normalized()
	var z := x.cross(normal).normalized()
	if z.length_squared() < .5:
		z = x.cross(Vector3.RIGHT).normalized()
	return Basis(x, z.cross(x), z)

func _rotate(i: int, q: Quaternion) -> void:
	if _blend < .999:
		q = rig.get_bone_pose_rotation(i).slerp(q, _blend)
	rig.set_bone_pose_rotation(i, q.normalized())

func _turn(bone: String, x: float, y: float, z: float) -> void:
	_rotate(_bones[bone], Quaternion.from_euler(Vector3(x, y, z)))

# Analytic triangle in the joint parent's space; solve the wrist or foot in the
# same space so that straightening the elbow does not roll the contact surface.
func _reach(limb: Limb, offset: Vector3, pole: Vector3, end_basis: Basis) -> void:
	var a := limb.upper.length()
	var b := limb.lower.length()
	var length := clampf(offset.length(), absf(a - b) + .005, a + b - .001)
	var axis := offset.normalized()
	var along := (a * a + length * length - b * b) / (2.0 * length)
	var elbow := axis * along + pole.slide(axis).normalized() * sqrt(maxf(0.0, a * a - along * along))
	var upper := Quaternion(limb.upper.normalized(), elbow.normalized())
	var lower := Quaternion(limb.lower.normalized(), upper.inverse() * (axis * length - elbow).normalized())
	_rotate(limb.start, upper)
	_rotate(limb.bend, lower)
	_rotate(limb.end, (upper * lower).inverse() * end_basis.get_rotation_quaternion())

func _guard_arm(limb: Limb, move: String, rest: float, sleep: float, jump: float,
		draw: float, hit: float, step_phase: float) -> void:
	var s := limb.side
	var lead := s < 0.0
	if move == "dance":
		lead = s == _dance_side
	var hand := Vector3(.09 * s, -.105, .354) if lead else Vector3(-.07 * s, -.198, .243)
	var fingers := Vector3(.1 * s, 1.0, .22) if lead else Vector3(-.85 * s, .5, .18)
	var palm := Vector3(.09 * s, -.2, 1.0) if lead else Vector3(-s, .4, -.65)
	var pole := Vector3(.55 * s, -1., -.12)
	var curl := .23
	var sway := sin(step_phase) * s
	hand += Vector3(0, .025 * sway, .036 * sway)
	if move == "palm" or move == "punch" or move == "dance":
		if lead:
			hand = hand.lerp(Vector3(.085 * s, -.226, .125), draw)
			hand = hand.lerp(Vector3(.03 * s, .026, .5), hit)
			fingers = fingers.lerp(Vector3(-.12 * s, 1., .17), hit)
			palm = palm.lerp(Vector3(0, -.05, 1.), hit)
			if move == "punch":
				fingers = fingers.lerp(Vector3(0, .12, 1.), draw + hit)
				palm = palm.lerp(Vector3(0, -.95, .1), draw + hit)
				curl += 1.07 * (draw + hit)
		else:
			hand = hand.lerp(Vector3(-.22 * s, -.03, .28), draw)
			hand = hand.lerp(Vector3(.063 * s, -.23, -.075), hit)
			fingers = fingers.lerp(Vector3(0, 0, 1.), hit)
			curl += hit * .73
	elif move == "spin" or move == "typhoon" or move == "kick":
		hand = hand.lerp(Vector3(-.164 * s, -.145, .255), draw)
		var reach := Vector3(.43 * s, .135 * s, -.125)
		if move == "kick":
			reach = Vector3(.3 * s, .095, -.23) if lead else Vector3(-.09, .06, .31)
		hand = hand.lerp(reach, hit)
		fingers = fingers.lerp(reach.normalized(), hit)
		palm = palm.lerp(Vector3(0, -.88, .25), hit)
	elif move == "stomp":
		hand = hand.lerp(Vector3(-.105 * s, .23, .185), draw)
		hand = hand.lerp(Vector3(.275 * s, -.309, .142), hit)
		fingers = fingers.lerp(Vector3(.65 * s, -.2, .67), hit)
		palm = palm.lerp(Vector3(0, -.93, .1), hit)
	# Stand at ease, then fold one arm above the other in front of the vest.
	hand = hand.lerp(Vector3(.082 * s, -.471, .081), rest)
	fingers = fingers.lerp(Vector3(.1 * s, -1, .09), rest)
	palm = palm.lerp(Vector3(-s, -.1, .1), rest)
	hand = hand.lerp(Vector3(-.224 * s, -.169 + .061 * s, .251), sleep)
	fingers = fingers.lerp(Vector3(-s, .24, -.37), sleep)
	palm = palm.lerp(Vector3(.1 * s, -.3, -1), sleep)
	pole = pole.lerp(Vector3(.36 * s, -1, .22), sleep)
	# Check the road and loosen one wrist, or tuck the folded arms in sleep.
	if move == "idle" and (s > 0.) == motion.second:
		hand = hand.lerp(Vector3(.17*s,-.23,.30),motion.gesture)
		fingers = fingers.lerp(Vector3(.28*s,.12,.87),motion.follow)
		palm.z += .24*motion.beat*motion.gesture
	hand.y += .019*sleep*motion.gesture
	hand = hand.lerp(Vector3(.25 * s, .184, .205), jump)
	fingers = fingers.lerp(Vector3(.4 * s, 1, .22), jump)
	palm = palm.lerp(Vector3(0, 0, 1), jump)
	_reach(limb, hand, pole, _frame(fingers, palm) * limb.rest_hand)
	for i in limb.fingers.size():
		var angle := curl * (.3 if i < 2 else (1.0 if i % 2 == 0 else 1.18))
		_rotate(limb.fingers[i], Quaternion(Vector3.BACK, -s * angle))

func _footwork(limb: Limb, move: String, relax: float, sleep: float, sink: float,
		draw: float, hit: float, stride: float) -> void:
	var s := limb.side
	var foot := Vector3(.186 * s, -.79 + sink, -.062 - .164 * s)
	var toe := Vector3(.04, .32 * s, 0.0)
	var pole := Vector3(.59 * s, 0, 1.)
	foot += Vector3(0, .135 * maxf(stride * s, 0.), .11 * stride * s)
	toe.x += .33 * maxf(-stride * s, 0.)
	if move == "kick" and s < 0.0:
		foot = foot.lerp(Vector3(-.237, -.373, .246), draw)
		foot = foot.lerp(Vector3(-.045, .18, .785), hit)
		toe = toe.lerp(Vector3(.99, -.1, .18), hit)
		pole = pole.lerp(Vector3(-.16, 1, .2), hit)
	elif move == "stomp" and s < 0.0:
		foot = foot.lerp(Vector3(-.239, -.382, .29), draw)
		foot = foot.lerp(Vector3(-.182, -.79 + sink, .12), hit)
	elif move == "spin" or move == "typhoon":
		foot = foot.lerp(Vector3(.043 * s, -.725, -.11), draw)
		foot = foot.lerp(Vector3(.56 * s, -.48, .182), hit)
		toe.x += hit * .49
	foot = foot.lerp(Vector3(.049 * s, -.79 + sink, -.044), relax)
	foot = foot.lerp(Vector3(.046 * s, -.79 + sink, -.048 + .040 * s), sleep)
	toe = toe.lerp(Vector3(0, .136 * s, 0), relax)
	_reach(limb, foot, pole, Basis.from_euler(toe))

func step(dt: float, mode: String, progress: float = 0., velocity: Vector3 = Vector3.ZERO) -> void:
	if figure == null:
		setup()
	if rig == null: return
	_clock += dt
	var p := clampf(progress, 0., 1.)
	var strike := mode in STRIKES
	var fresh := mode != _last_move or p < _last_progress - .15
	if fresh and mode == "dance":
		_dance_side *= -1.
	# Draw, issue force, return. Smoothstep has zero slope at every join.
	var issue := smoothstep(.38, .50, p)
	var recover := smoothstep(.65, 1., p)
	var draw := smoothstep(0., .38, p) * (1. - issue) if strike else 0.
	var hit := issue * (1. - recover) if strike else 0.
	var relax := 1.0 if mode in ["sleep", "wake", "idle"] else 0.
	var sleep := 1.0 if mode == "sleep" else 0.0
	var jump := 0.
	if mode == "wake":
		sleep = 1. - smoothstep(.025, .24, p)
		jump = smoothstep(.035, .245, p) * (1. - smoothstep(.32, .81, p))
	var local_v := global_basis.orthonormalized().inverse() * velocity if is_inside_tree() else velocity
	var speed := clampf(local_v.length() / 9., 0., 1.)
	var target := Vector2(clampf(local_v.z * .034, -.24, .37), clampf(-local_v.x * .038, -.39, .39))
	# A stable damped spring keeps the trailing lean through abrupt stops.
	var remaining := minf(dt, .1)
	while remaining > .0001:
		var h := minf(.016, remaining)
		_spring += ((target - _tilt) * 147. - _spring * 16.) * h
		_tilt += _spring * h
		remaining -= h
	_wind = _wind.lerp(_tilt, 1. - exp(-7. * dt))
	var stride := speed * sin(_clock * 10.8)
	var effort := clampf(speed * 0.5 + (0.65 if strike else 0.0) + jump * 0.4, 0.0, 1.0)
	var idle_w := 1.0 if mode == "idle" else 0.0
	aster.advance(dt, effort, idle_w, Vector2.ZERO, Vector2.ZERO, 1.0 - relax, jump, 0.35 * relax, sleep, 1.0)
	var breath := (aster.breath_air - 0.5) * 2.0
	motion.advance(dt,maxf(idle_w,sleep),local_v,breath)
	var nod := pow(.5 + .5 * sin(_clock * 2.05), 4.)
	var stomp := hit if mode == "stomp" else 0.
	var kick := hit if mode == "kick" else 0.
	var spin := mode == "spin" or mode == "typhoon"
	var turn := 0.
	if spin:
		turn = TAU * (4. if mode == "typhoon" else 2.) * smoothstep(.095, .905, p)
	var sink := (.112 + .01 * breath) * (1. - relax) + .008 * relax + .064 * draw + .075 * stomp
	sink -= .064 * kick
	var hop := .084 * jump + .036 * absf(stride) + .028 * (1. - relax)
	var xfer := -.052 * draw + .065 * hit - .065 * kick
	var shift := Vector3(-.069 * sleep + .046 * kick + aster.hip_shift.x * 0.45, hop - sink + aster.hip_shift.y * 0.45, xfer)
	var immediate := _last_move.is_empty() or dt <= 0.
	_blend = 1.0 if immediate else 1. - exp(-(55. if strike else 18.) * minf(dt, .1))
	figure.position = figure.position.lerp(shift, _blend)
	figure.rotation.y = turn
	var push := hit if mode in ["palm", "punch", "dance"] else 0.
	var chest_yaw := (-.29 + .058 * breath - .28 * draw + .61 * push) * (1. - relax)
	if mode == "dance":
		chest_yaw *= -_dance_side
	var lean := _tilt.x + .162 * sleep + .114 * draw + .16 * push - .39 * kick - .095 * jump
	var bank := _tilt.y + .218 * sleep - .17 * kick + .063 * stride
	_turn("Waist", lean + aster.hip_euler.x * 0.4, chest_yaw * .54 + aster.hip_euler.y * 0.4, bank + aster.hip_euler.z * 0.4)
	_turn("Chest", .025 * breath + .035 * sleep + aster.chest_euler.x * 0.55, chest_yaw * .46 + aster.chest_euler.y * 0.5, -.21 * bank + aster.chest_euler.z * 0.45)
	_turn("Neck", .091 * sleep - .35 * lean + aster.neck_euler.x, -.24 * chest_yaw, -.2 * bank)
	_turn("Head", (.119 + .163 * nod + .115*motion.follow) * sleep - .128 * jump + .021 * breath + aster.head_euler.x * 0.45, -.61 * chest_yaw + .19*motion.lead*idle_w + aster.head_euler.y * 0.45, -.34 * bank + aster.head_euler.z * 0.4)
	_turn("Hat", .16 * jump, 0, .12 * jump)
	for limb in _arms:
		_guard_arm(limb, mode, relax, sleep, jump, draw, hit, _clock * 2.7)
	for limb in _legs:
		_footwork(limb, mode, relax, sleep, sink, draw, hit, stride)
	# Front and rear cloth panels have separate hinges so the kicking leg can rise.
	var sweep := .23 * hit if spin else 0.
	var chamber := draw if mode == "kick" or mode == "stomp" else 0.
	_turn("SkirtFront", -.676 * (1. - relax) - .129 * sleep - .21 * draw
		- 1.23 * kick - .087 * stride - sweep, .36 * chamber, .09 * _wind.y + .45 * chamber)
	_turn("SkirtFrontEdge", .52 * (1. - relax) + .074 * sleep - .57 * kick, 0, .036 * breath)
	_turn("SkirtBack", .295 * (1. - relax) + .37 * speed + sweep, 0, .21 * _wind.y)
	_turn("SkirtBackEdge", .085 * breath + .24 * speed, 0, .06 * stride)
	for strand: String in ["HairL", "HairC", "HairR", "BraidL", "BraidR"]:
		var front := strand.begins_with("Braid")
		var sway := .041 * sin(3.2 * _clock + float(_bones[strand]))
		var flow := -.43 * sleep - .12 if front else .13 - .32 * sleep - .13 * nod * sleep + sweep + .46 * speed
		_turn(strand, flow - .32 * _wind.x, 0, -.58 * _wind.y + sway)
		_turn(strand + "Tip", .07 * breath + .21 * speed, 0, -.35 * _wind.y + sway)
	var blink := 1. - smoothstep(.009, .085, absf(fposmod(_clock + .8, 3.61) - 1.82))
	_face.set_blend_shape_value(0, maxf(blink, sleep))
	_face.set_blend_shape_value(1, jump)
	_face.set_blend_shape_value(2, .73 * jump + .22 * hit)
	_face.set_blend_shape_value(3, .72 * (1. - relax))
	_face.set_blend_shape_value(4, .42 * (relax - jump))
	var rise := fposmod(_clock * .51, 1.)
	_zzz.visible = sleep > .06
	if _zzz.visible:
		_zzz.position = Vector3(-.165 - .105 * rise, 1.715 + .19 * rise, .014)
		_zzz.modulate.a = sleep * (.28 + .5 * sin(PI * rise))
		_zzz.outline_modulate.a = _zzz.modulate.a * .78
	if strike and p >= .5 and (fresh or _last_progress < .5):
		_rip_time = 0.
		_ripple.position = _socket(mode)
		_ripple.rotation.x = PI * .5 if mode == "stomp" else 0.
	else:
		_rip_time += dt
	_ripple.visible = _rip_time < .285
	if _ripple.visible:
		var u := _rip_time / .285
		_ripple.scale = Vector3.ONE * (.042 + .48 * (1. - (1. - u) * (1. - u)))
		_rip_mat.albedo_color.a = .96 * (1. - u)
	_last_move = mode
	_last_progress = p

func _socket(kind: String) -> Vector3:
	var joint := "WristR"
	var offset := Vector3(-.036, -.026, 0)
	match kind:
		"head":
			joint = "Head"
			offset = Vector3(0, .04, .05)
		"chest":
			joint = "Chest"
			offset = Vector3(0, .082, .022)
		"kick", "stomp":
			joint = "FootR"
			offset = Vector3(0, -.057, .136)
		"dance":
			if _dance_side > 0:
				joint = "WristL"
				offset.x *= -1
	return figure.transform * rig.transform * (rig.get_bone_global_pose(_bones[joint]) * offset)

func anchor(kind: String) -> Vector3:
	if rig == null: return to_global(Vector3(0.,.9,.2))
	return to_global(_socket(kind))

func _make_effects() -> void:
	_zzz = Label3D.new()
	_zzz.text = "Zzz"
	_zzz.font_size = 42
	_zzz.outline_size = 10
	_zzz.pixel_size = .0029
	_zzz.modulate = Color("#e0fff2")
	_zzz.outline_modulate = Color("#234065")
	_zzz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_zzz.visibility_range_end = 26.
	add_child(_zzz)
	# One reusable vertex-coloured strip. No lights, per-frame surface builds or particles.
	_ripple = MeshInstance3D.new()
	_ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rip_mat = StandardMaterial3D.new()
	_rip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rip_mat.vertex_color_use_as_albedo = true
	_rip_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rip_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_rip_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 57:
		var a := TAU * i / 56.
		var color: Color = RAINBOW[int(i / 8.0) % 7]
		for radius: float in [.87, 1.]:
			strip.set_color(color)
			strip.add_vertex(Vector3(cos(a), sin(a), 0) * radius)
	_ripple.mesh = strip.commit()
	_ripple.material_override = _rip_mat
	add_child(_ripple)
