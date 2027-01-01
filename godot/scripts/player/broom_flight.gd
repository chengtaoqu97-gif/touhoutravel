extends Node3D
## Flight uses a seat origin. On the ground the same control node is at the feet.
const FLIGHT_EYES := .75
const GROUND_EYES := 1.38
const CHASE_HEIGHT := 1.03
const RIDER_LAYER := 8
const BODY_LAYER := 1
const SPEEDS := [11.0, 53.0, 92.0]
const WALK_SPEED := 1.7
const RUN_SPEED := 3.65
const JUMP_SPEED := 4.5
const GRAVITY := 15.0
const STEP_UP := .34
const HEAD_PARTS := ["头", "脸", "hair", "帽", "head", "hat", "star", "braid", "long_"]
const SUMMON_DURATION := 1.04
const SUMMON_RISE := .78
const HANDLE_GRIP := Vector3(.009, .027, -.435)

const MIN_CHASE_DISTANCE := 1.45
const MAX_CHASE_DISTANCE := 8.5

var yaw := 0.0
var pitch := 0.0
var velocity := Vector3.ZERO
var first_person := false
var mounted := false
var grounded := true
var touch_steering := false
var swim := preload("res://scripts/player/swimming.gd").new()
var chase_distance := 4.35
var _smooth_distance := 4.35
var _cam_reach := 1.0
var _cam_yaw := 0.0
var _cam_pitch := 0.0
var _follow_lag := Vector3.ZERO
var _lateral_blend := 0.0
var combat_aim_weight := 0.0
var focus_weight := 0.0
var aiming := Basis.IDENTITY
var bank := 0.0
var airspeed_mix := 0.
var thrust := 0.
var _turn_load := 0.
var _flight_time := 0.
var _slip := 0.
var _energy := 1.

func _steady() -> void:
	airspeed_mix = 0.
	thrust = 0.
	_turn_load = 0.
	_slip = 0.
	_energy = 1.
	_flight_time = 0.
	view_pivot.position = Vector3.ZERO

var lift_pitch := 0.0
var ground_heading := 0.0
var broom_visual: Node3D
var rider_visual: Node3D
var pose_rider := Callable()
var pose_walk := Callable()
var pose_view := Callable()
var pose_summoning := Callable()
var view_pivot := Node3D.new()
var launch_origin := Vector3.ZERO
var launch_age := 10.0
var launch_impact := 0.0
var side_saddle := false
var seat_phase := 0.0
var boost_weight := 0.0
var summon_smile := 0.0
var _summon_time := SUMMON_DURATION
var _summon_ground := 0.0
var _last_yaw := 0.0
var _turn_speed := 0.0
var _broom_rest := Transform3D.IDENTITY
var _summon_sparks := CPUParticles3D.new()
var _summon_ring := MeshInstance3D.new()
var _ring_tint := StandardMaterial3D.new()

func _ready() -> void:
	add_child(view_pivot)
	_prepare_summon_effect()

func equip_broom(visual: Node3D) -> void:
	broom_visual = visual
	view_pivot.add_child(visual)
	_broom_rest = visual.transform
	visual.visible = mounted

func equip_rider(visual: Node3D) -> void:
	rider_visual = visual
	view_pivot.add_child(visual)
	_mark_rider_layers(visual)
	if visual.has_method("pose_flight"):
		pose_rider = Callable(visual,"pose_flight")
	if visual.has_method("pose_ground"):
		pose_walk = Callable(visual,"pose_ground")
	if visual.has_method("pose_summon"):
		pose_summoning = Callable(visual,"pose_summon")
	if visual.has_method("set_mounted"):
		visual.call("set_mounted", mounted)
	if visual.has_method("set_view_down"):
		pose_view=Callable(visual,"set_view_down")

func _mark_rider_layers(node: Node, part_is_head: bool = false) -> void:
	var label := str(node.name).to_lower()
	part_is_head = part_is_head or label in HEAD_PARTS
	if node is GeometryInstance3D:
		node.layers = RIDER_LAYER if part_is_head else RIDER_LAYER | BODY_LAYER
	for child in node.get_children():
		_mark_rider_layers(child, part_is_head)

func set_mounted(next: bool, animate: bool = false) -> void:
	swim.reset()
	_steady()
	mounted = next
	side_saddle = false
	seat_phase = 0.
	if rider_visual: rider_visual.side_weight = 0.
	grounded = not next
	velocity = Vector3.ZERO
	bank = 0.0
	lift_pitch = 0.0
	ground_heading = yaw
	view_pivot.rotation = Vector3(0, yaw, 0)
	_summon_time = 0.0 if next and animate else SUMMON_DURATION
	_summon_ground = position.y
	launch_origin = global_position
	launch_age = 10.0
	launch_impact = 0.0
	boost_weight = 0.0
	summon_smile = 0.0
	_last_yaw = yaw
	_turn_speed = 0.0
	_summon_ring.hide()
	_summon_sparks.emitting = false
	if broom_visual:
		broom_visual.transform = _broom_rest
		broom_visual.visible = next and not is_summoning()
	if rider_visual and rider_visual.has_method("set_mounted"):
		rider_visual.call("set_mounted", next and not is_summoning())

func is_summoning() -> bool:
	return mounted and _summon_time < SUMMON_DURATION

func _prepare_summon_effect() -> void:
	var speck := SphereMesh.new()
	speck.radius = .033
	speck.height = .066
	speck.radial_segments = 5
	speck.rings = 2
	var sparkle_tint := StandardMaterial3D.new()
	sparkle_tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sparkle_tint.albedo_color = Color("#ffebb4")
	sparkle_tint.emission_enabled = true
	sparkle_tint.emission = Color("#ffc86a")
	speck.material = sparkle_tint
	_summon_sparks.mesh = speck
	_summon_sparks.emitting = false
	_summon_sparks.one_shot = true
	_summon_sparks.amount = 22
	_summon_sparks.lifetime = .53
	_summon_sparks.explosiveness = .84
	_summon_sparks.direction = Vector3.UP
	_summon_sparks.spread = 155.0
	_summon_sparks.initial_velocity_min = .36
	_summon_sparks.initial_velocity_max = 1.84
	_summon_sparks.gravity = Vector3(0,.65,0)
	_summon_sparks.scale_amount_min = .24
	_summon_sparks.scale_amount_max = 1.0
	var fade := Curve.new()
	fade.add_point(Vector2(0.0,1.0))
	fade.add_point(Vector2(.47,.52))
	fade.add_point(Vector2(1.0,0.0))
	_summon_sparks.scale_amount_curve = fade
	_summon_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view_pivot.add_child(_summon_sparks)

	var circle := TorusMesh.new()
	circle.inner_radius = .28
	circle.outer_radius = .295
	circle.rings = 28
	circle.ring_segments = 5
	_ring_tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_tint.albedo_color = Color("#ffe2a5")
	circle.material = _ring_tint
	_summon_ring.mesh = circle
	_summon_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_summon_ring.hide()
	view_pivot.add_child(_summon_ring)

func _step_summon(delta: float) -> void:
	var prior := _summon_time / SUMMON_DURATION
	_summon_time = minf(SUMMON_DURATION, _summon_time + delta)
	var phase := _summon_time / SUMMON_DURATION
	var seat := smoothstep(.39,.94,phase)
	var raised := SUMMON_RISE * seat
	position.y = _summon_ground + raised
	launch_origin = global_position - Vector3.UP * raised
	view_pivot.rotation = Vector3(0,yaw,0)
	_refresh_aim()
	summon_smile = smoothstep(.09,.26,phase) * (1.0-smoothstep(.89,1.0,phase))
	var materialized := smoothstep(.075,.35,phase)
	var pivot_at := Vector3(.24,.88-raised,-.04).lerp(Vector3.ZERO,seat)
	var orientation := Basis.from_euler(Vector3(.70,-.16,-.11) * (1.0-seat))
	var hand := Transform3D(orientation,pivot_at + Vector3.UP * sin(seat * PI) * .16)
	if is_instance_valid(broom_visual):
		broom_visual.visible = materialized > .001
		broom_visual.transform = hand.scaled_local(Vector3.ONE * lerpf(.08,1.0,materialized)) * _broom_rest
		hand = broom_visual.transform
	if pose_summoning.is_valid():
		pose_summoning.call(delta,phase,hand,raised)
	var grip := hand * HANDLE_GRIP
	if prior < .125 and phase >= .125:
		_summon_sparks.position = grip
		_summon_sparks.restart()
		_summon_sparks.emitting = true
	_summon_ring.visible = phase >= .07 and phase < .42
	if _summon_ring.visible:
		var flare := smoothstep(.07,.42,phase)
		_summon_ring.position = grip
		_summon_ring.rotation = Vector3(.38,0,.29)
		_summon_ring.scale = Vector3.ONE * lerpf(.24,1.85,flare)
		_ring_tint.albedo_color.a = sin(PI * flare) * .84
	if phase < 1.0:
		return
	launch_age = 0.0
	launch_impact = 1.0
	velocity.y = 2.65
	if is_instance_valid(broom_visual):
		broom_visual.transform = _broom_rest
	if is_instance_valid(rider_visual):
		rider_visual.call("set_mounted",true)

func set_chase_distance(dist: float, immediate: bool = false) -> void:
	chase_distance = clampf(dist, MIN_CHASE_DISTANCE, MAX_CHASE_DISTANCE)
	if immediate:
		_smooth_distance = chase_distance

func zoom_by(delta: float) -> void:
	chase_distance = clampf(chase_distance + delta, MIN_CHASE_DISTANCE, MAX_CHASE_DISTANCE)

func snap(at: Vector3, looking_toward: Vector3) -> void:
	if is_summoning():
		set_mounted(true)
	swim.reset()
	_steady()
	position = at
	var direction := (looking_toward - (at + Vector3.UP * _eye_height())).normalized()
	yaw = atan2(-direction.x, -direction.z)
	pitch = asin(clampf(direction.y, -.995, .995))
	_cam_yaw = yaw
	_cam_pitch = pitch
	_smooth_distance = chase_distance
	_cam_reach = 1.0
	_follow_lag = Vector3.ZERO
	velocity = Vector3.ZERO
	bank = 0.0
	lift_pitch = 0.0
	ground_heading = yaw
	_last_yaw = yaw
	_turn_speed = 0.0
	grounded = not mounted
	view_pivot.rotation = Vector3(0, yaw, 0)
	_refresh_aim()
	if mounted:
		_flight_pose(0.0, Vector2.ZERO, 0.0)
	elif pose_walk.is_valid():
		pose_walk.call(0.0,0.0,0.0,false,false,0.0)

func look(turn: Vector2) -> void:
	yaw = wrapf(yaw - turn.x, -PI, PI)
	pitch = clampf(pitch - turn.y, -1.53, 1.44)
	_refresh_aim()

func step(delta: float, axes: Vector2, lift: float, speed_mode: int, boost: bool, haste: float, buoyancy: float, immersion := 0.) -> void:
	if is_summoning():
		_step_summon(delta)
		return
	launch_age += delta
	launch_impact = 1.0 - smoothstep(.04,.82,launch_age)
	seat_phase = move_toward(seat_phase,1. if side_saddle else 0.,delta/.58)
	var ease := smoothstep(0.,1.,seat_phase)
	if rider_visual: rider_visual.side_weight = ease
	if side_saddle or focus_weight > 0.35: boost = false
	var speed: float = float(SPEEDS[speed_mode])
	if boost:
		speed = maxf(52.5, speed * 1.42)
	speed *= haste
	var rise := lerpf(7.8, 51.5, float(speed_mode) * 0.5) * buoyancy
	if focus_weight > 0.001:
		# Classic Touhou Focus Mode: crisp low-speed precision dodge with instant response!
		speed = lerpf(speed, 5.2 * haste, focus_weight)
		rise = lerpf(rise, 4.4 * buoyancy, focus_weight)
	axes = axes.limit_length()
	lift = clampf(lift,-1.0,1.0)
	var heading := Basis(Vector3.UP, yaw)
	var look_pitch := clampf(pitch,-.77,.88) * smoothstep(.035,.28,absf(pitch))
	var pitch_drive := look_pitch * (1.0 - smoothstep(.02,.7,absf(lift))) * (1.0 - focus_weight)
	# Ease the angle, not the vertical component. A unit of forward input
	# produces the same path speed before trading altitude for kinetic energy.
	var course_pitch := atan2(sin(pitch_drive)*.64,cos(pitch_drive))
	var strafe := 1.0 if focus_weight > 0.35 else (cos(course_pitch) if touch_steering else .84)
	var movement := heading * Vector3(axes.x * strafe,-sin(course_pitch)*axes.y,cos(course_pitch)*axes.y)
	# Resistance increases as the saddle goes under. Keep the three speed
	# ratios, analogue stick magnitude and the existing side-saddle limit.
	var drag_scale := lerpf(1.,.68,immersion)
	speed *= drag_scale
	rise = lerpf(rise,minf(7.2,rise*.68),immersion)
	# Trade airspeed for climb, recovering it gradually after levelling out.
	# The broom still hovers hands-off. No idle drift or permanent speed gain.
	var free := (1.-ease)*(1.-.85*combat_aim_weight)*(1.-.78*immersion)*(1.-focus_weight)
	var run := smoothstep(4.,38.,velocity.length()) * free
	var incline := clampf(velocity.y/maxf(velocity.length(),4.),-.8,.8)
	var potential := 1. - incline*.33*run
	_energy = lerpf(_energy,potential,1.-exp(-delta*(1.45 if potential>1. else 2.95)))
	var target := movement * speed * _energy + Vector3.UP * lift * rise
	var cap := minf(float(SPEEDS[speed_mode]),float(SPEEDS[1]))*.4*haste*drag_scale
	target = target.lerp(target.limit_length(cap),ease)
	if immersion > 0.:
		var dive_limit := lerpf(70.,6.,immersion)
		target.y = clampf(target.y,-dive_limit,dive_limit)
	var horizontal := Vector2(velocity.x, velocity.z)
	var target_horizontal := Vector2(target.x, target.z)
	var response := lerpf(6.7,3.65,maxf(float(speed_mode)*.5,.64 if boost else 0.0)) if axes.length_squared() > .001 else 8.4
	response = lerpf(response,2.75,ease)
	response = lerpf(response,22.0,focus_weight)
	var speed_before := horizontal.length()
	var desired := target_horizontal.length()
	var steering := 0.
	if desired>.05 and speed_before>.1:
		steering = horizontal.angle_to(target_horizontal)
	var glide := run * (1.-smoothstep(.2,.75,absf(lift)))
	if desired<.05:
		# Air drag gives the rider a short coasting arc before hover engages.
		response = lerpf(response,3.75,glide)
	var next := horizontal.lerp(target_horizontal, 1. - exp(-response*delta))
	if speed_before>3. and desired>.05 and focus_weight < 0.6:
		# Turn the velocity vector along an arc instead of interpolating its
		# two components through zero. Braking into a reverse stays responsive.
		var turn := clampf(steering*(1.-exp(-4.8*delta)), -3.25*delta,3.25*delta)
		var carve := run*(1.-smoothstep(1.30,2.61,absf(steering)))*(1.-focus_weight)
		var drag := .12*smoothstep(.30,1.55,absf(steering))
		var along := lerpf(speed_before,desired*(1.-drag),1.-exp(-delta*response))
		next = next.lerp(horizontal.rotated(turn)*(along/speed_before),carve)
	# A thumb steering while turning the camera should not have to
	# counter-steer the high-speed glide. Keep the visual lean.
	if touch_steering and desired > .05:
		var directed := horizontal.lerp(target_horizontal,1.-exp(-delta*18.))
		if directed.length_squared()>.0001:
			next = directed.normalized()*minf(next.length(),directed.length())
	var signed_g := clampf(-steering*1.5,-1.,1.)*run
	_turn_load = lerpf(_turn_load,signed_g,1.-exp(-delta*8.2))
	var accel := clampf((next.length()-speed_before)/maxf(.001,delta*maxf(22.,speed*2.5)),-1.,1.)
	thrust = lerpf(thrust,accel*free,1.-exp(-delta*6.5))
	horizontal = next
	var vertical_response := lerpf(5.6,2.8,ease)
	if absf(lift)<.01: vertical_response = lerpf(vertical_response,3.75,run)
	vertical_response = lerpf(vertical_response,12.,immersion)
	vertical_response = lerpf(vertical_response,22.0,focus_weight)
	var up_speed := lerpf(velocity.y, target.y, 1.0 - exp(-delta*vertical_response))
	velocity = Vector3(horizontal.x, up_speed, horizontal.y)
	if side_saddle:
		velocity = velocity.limit_length(lerpf(velocity.length(),minf(velocity.length(),cap),ease))
	position += velocity * delta
	var sprinting := not side_saddle and focus_weight < 0.35 and (boost or speed_mode == 2) and axes.length_squared() > .20
	boost_weight = lerpf(boost_weight,smoothstep(3.0,15.0,velocity.length()) if sprinting else 0.0,1.0-exp(-delta*5.1))
	_flight_pose(delta, axes, lift)

func _flight_pose(delta: float, axes: Vector2, lift: float) -> void:
	_refresh_aim()
	var response := 1.0 - exp(-delta * 6.0)
	if delta > 0.0:
		var steering := angle_difference(_last_yaw,yaw) / delta
		_turn_speed = lerpf(_turn_speed,clampf(steering,-4.0,4.0),1.0-exp(-delta*9.0))
	_last_yaw = yaw
	var flown_speed := velocity.length()
	var flight_weight := smoothstep(.8,22.0,flown_speed)
	_flight_time += delta
	airspeed_mix = smoothstep(6.,95.,flown_speed)
	var freedom := (1.-seat_phase)*(1.-.80*combat_aim_weight)*(1.-.85*focus_weight)
	var turn := tanh(_turn_speed*.56)
	var target_bank := clampf((.34*turn*flight_weight-.21*axes.x)*(1.-.5*seat_phase)+.41*_turn_load,-.78,.78)*(1.-.82*focus_weight)
	var slip := 0.
	if axes.y<-.10 and flown_speed>1.:
		var course := atan2(-velocity.x,-velocity.z)
		slip = clampf(angle_difference(yaw,course),-.64,.64)*freedom*flight_weight*.76
	_slip = lerpf(_slip,slip,1.-exp(-delta*8.6))
	bank = lerpf(bank,target_bank,response)
	var slope := atan2(velocity.y,maxf(velocity.slide(Vector3.UP).length(),4.2))
	var heave := sin(_flight_time*1.84)+.42*sin(_flight_time*3.73)
	var lift_load := (slope*(.48+.29*freedom)-boost_weight*.066-.142*thrust)*(1.-.75*focus_weight)
	lift_pitch = lerpf(lift_pitch,clampf(lift_load,-.64,.63),response)
	view_pivot.position.y = .034*heave*(1.-.68*airspeed_mix)*freedom*smoothstep(.0,.7,launch_age)
	view_pivot.rotation = Vector3(lift_pitch, yaw+_slip, bank)
	if pose_rider.is_valid():
		pose_rider.call(delta,bank,lift,flown_speed,boost_weight)

func step_ground(delta: float, axes: Vector2, run: bool, jump: bool, floor_height: Callable,
		blocked: Callable) -> void:
	if not grounded:
		velocity.y -= GRAVITY * delta
	elif jump:
		grounded = false
		velocity.y = JUMP_SPEED
	var heading := Basis(Vector3.UP, yaw)
	var direction := axes.limit_length()
	var speed := (RUN_SPEED if (run and focus_weight < 0.35) else WALK_SPEED)
	if focus_weight > 0.001:
		speed = lerpf(speed, 2.25, focus_weight)
	var target := Vector2(direction.x, direction.y) * speed
	var intended := heading * Vector3(target.x, 0.0, target.y)
	var horizontal := Vector2(velocity.x, velocity.z)
	var response := (19. if touch_steering else 13.) if grounded else 5.3
	response = lerpf(response, 22.0, focus_weight)
	horizontal = horizontal.lerp(Vector2(intended.x, intended.z), 1.0 - exp(-delta * response))
	var old := position
	var ground_now := float(floor_height.call(old))
	_move_ground_axis(Vector3(horizontal.x * delta, 0, 0), ground_now, floor_height, blocked)
	_move_ground_axis(Vector3(0, 0, horizontal.y * delta), ground_now, floor_height, blocked)
	var bed := float(floor_height.call(position))
	if grounded and position.y - bed <= STEP_UP:
		position.y = bed
	else:
		grounded = false
		position.y += velocity.y * delta
		if position.y <= bed and velocity.y <= 0:
			position.y = bed
			velocity.y = 0.0
			grounded = true
	var actual := Vector2(position.x - old.x, position.z - old.z) / maxf(delta, .0001)
	velocity.x = actual.x
	velocity.z = actual.y
	if first_person:
		ground_heading = yaw
	elif intended.length_squared() > .03:
		var forward_angle := atan2(-intended.x, -intended.z)
		ground_heading = lerp_angle(ground_heading, forward_angle, 1.0 - exp(-delta * 16.0))
	view_pivot.rotation = Vector3(0, ground_heading, 0)
	_refresh_aim()
	if pose_view.is_valid():
		pose_view.call(_look_down())
	if pose_walk.is_valid():
		pose_walk.call(delta,actual.length(),target.length(),run,not grounded,velocity.y)

func _move_ground_axis(offset: Vector3, previous_floor: float, floor_height: Callable,
		blocked: Callable) -> void:
	if offset.length_squared() < .0000001:
		return
	var candidate := position + offset
	var floor_y := float(floor_height.call(candidate))
	var can_step := floor_y <= maxf(position.y, previous_floor) + STEP_UP
	if can_step and not bool(blocked.call(candidate)):
		position = candidate

func _refresh_aim() -> void:
	aiming = Basis.from_euler(Vector3(pitch, yaw, 0.0))

func _eye_height() -> float:
	if is_summoning():
		var seat := smoothstep(.39,.94,_summon_time/SUMMON_DURATION)
		return lerpf(GROUND_EYES, FLIGHT_EYES + SUMMON_RISE,seat)-SUMMON_RISE*seat
	return FLIGHT_EYES if mounted else GROUND_EYES

func _look_down() -> float:
	return smoothstep(.52,1.35,-pitch) if first_person and not mounted and not swim.active else 0.0

func eye_anchor() -> Vector3:
	var lean:=_look_down()
	var reach:=.18 if mounted else .12 + .17 * lean
	return position + Vector3.UP * (_eye_height() - .06 * lean) - Basis(Vector3.UP, yaw).z * reach

func camera_transform(eye: Camera3D, floor_height: Callable, blocked := Callable(), dt: float = 0.0) -> void:
	var pivot := eye_anchor()
	var extra := Vector3.ZERO
	var actual_dist := 0.0
	if first_person:
		_smooth_distance = chase_distance
		_cam_yaw = yaw
		_cam_pitch = pitch
		_cam_reach = 1.0
		_follow_lag = Vector3.ZERO
		if not mounted:
			ground_heading = yaw
			view_pivot.rotation.y = yaw
		eye.global_transform = Transform3D(aiming * Basis(Vector3.BACK, bank * 0.15), pivot)
		eye.set_cull_mask_value(4, false)
		return
	if dt > 0.0:
		var sd := 1.0 - exp(-dt * 12.0)
		_smooth_distance = lerpf(_smooth_distance, chase_distance, sd)
		var rush := airspeed_mix * (1.-combat_aim_weight) if mounted else 0.
		var ang_d := 1.0 - exp(-dt * lerpf(24.,12.5,rush))
		_cam_yaw = lerp_angle(_cam_yaw, yaw, ang_d)
		_cam_pitch = lerpf(_cam_pitch, pitch, ang_d)
		_lateral_blend = lerpf(_lateral_blend, 0.24 * combat_aim_weight, 1.0 - exp(-dt * 8.0))
		var hvel := Vector3(velocity.x, 0.0, velocity.z)
		var lag_target := (-hvel * .025).limit_length(.34+.46*rush)
		lag_target.y = clampf(-velocity.y*.015,-.16-.21*rush,.16+.21*rush)
		if mounted:
			lag_target += aiming.x*bank*rush*.56
			lag_target += aiming.z*thrust*.39*(1.-combat_aim_weight)
		_follow_lag = _follow_lag.lerp(lag_target, 1.0 - exp(-dt * (6.5 if velocity.length_squared() > 0.04 else 10.0)))
	else:
		_smooth_distance = chase_distance
		_cam_yaw = yaw
		_cam_pitch = pitch
		_lateral_blend = 0.24 * combat_aim_weight
		_follow_lag = Vector3.ZERO
	var tactical_pitch := clampf(_cam_pitch - combat_aim_weight * 0.055 - focus_weight * 0.13, -1.45, 1.35)
	var cam_basis := Basis.from_euler(Vector3(tactical_pitch, _cam_yaw, 0.0))
	var zoom_t := smoothstep(MIN_CHASE_DISTANCE, MAX_CHASE_DISTANCE, _smooth_distance)
	var lift := CHASE_HEIGHT if mounted else lerpf(0.10, 0.56, zoom_t)
	# Lift camera cleanly above Marisa's witch hat brim in combat & Focus Mode so incoming center bullets are never occluded!
	lift += combat_aim_weight * 0.42 + focus_weight * 0.92
	if mounted and swim.active:
		lift = lerpf(lift,.17,smoothstep(0.,1.4,swim.depth))
	if is_summoning():
		lift = lerpf(lerpf(0.10, 0.56, zoom_t), CHASE_HEIGHT, smoothstep(.38, .94, _summon_time / SUMMON_DURATION))
	# Gentle Genshin low-angle pitch compression when looking upward near the ground.
	var low_angle := smoothstep(0.18, 0.85, _cam_pitch)
	var arm_dist := _smooth_distance * (1.0 - 0.18 * low_angle) + combat_aim_weight * 0.42 + focus_weight * 1.48
	extra = cam_basis.z * arm_dist + Vector3.UP * lift + cam_basis.x * _lateral_blend + _follow_lag * (1.0 - 0.72 * focus_weight)
	# 24-step spring-arm probe: snap inward immediately on occlusion, ease smoothly outward.
	var safe := 1.0
	for i in range(1, 25):
		var at := pivot + extra * (i / 24.0)
		if at.y < float(floor_height.call(at)) + .24 or (blocked.is_valid() and blocked.call(at)):
			safe = maxf(.09, (i - 1) / 24.0)
			break
	if dt > 0.0:
		_cam_reach = safe if safe < _cam_reach else lerpf(_cam_reach, safe, 1.0 - exp(-dt * 7.5))
	else:
		_cam_reach = safe
	extra *= _cam_reach
	actual_dist = extra.length()
	var camera_bank := bank * lerpf(.32,.115,combat_aim_weight)
	eye.global_transform = Transform3D(cam_basis * Basis(Vector3.BACK, camera_bank), pivot + extra)
	eye.set_cull_mask_value(4, actual_dist > 0.78)
