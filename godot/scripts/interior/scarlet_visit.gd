extends CanvasLayer
## Independent mansion rendering and physics. Never moves the parked outdoor player.
signal left
signal room_changed(id: String)
const Threshold = preload("res://scripts/interior/scarlet_threshold.gd")
const ANNEXES := {
	"library": "res://architecture/scarlet_interior/library.tscn",
	"feast": "res://architecture/scarlet_interior/feast.tscn",
}
const ENCOUNTER := "res://scripts/patchouli/encounter.gd"
var shared_hud := preload("res://scripts/interior/scarlet_hud.gd").new()
var room_id := "mansion"
var room_root: Node3D
var encounter: Node
var dialogue_locked := false
var travel_locked := false
var running := false
var threshold: ColorRect
var environment: Environment
var return_pos := Vector3.ZERO
var _arrival := 0.

const SCENE_PATH := "res://architecture/scarlet_interior/scarlet_interior.tscn"
const WALK_SPEED := 1.7
const RUN_SPEED := 3.65
const JUMP_SPEED := 4.5
const GRAVITY := 15.0
const FLIGHT_SPEEDS := [6.5, 13.5, 22.0]
const FLIGHT_RISE := 7.2
const SUMMON_DURATION := 1.04
const SUMMON_RISE := 0.78
const HANDLE_GRIP := Vector3(0.009, 0.027, -0.435)
const RIDER_LAYER := 8
const BODY_LAYER := 1
const HEAD_PARTS := ["头", "脸", "hair", "帽", "head", "hat", "star", "braid", "long_"]
const PAINT_CURVE := preload("res://shaders/paint_curve.tres")
const FILM_SHADER := preload("res://shaders/film_finish.gdshader")
const TAAController := preload("res://scripts/env/taa_controller.gd")
const GoldTrail = preload("res://scripts/player/broom_gold_trail.gd")
const Props = preload("res://scripts/env/flight_props.gd")
const Appearance = preload("res://scripts/player/marisa_appearance.gd")
# Exact same scene and broom model as World, including the private GLB loader,
# surface paint, authored gaits, trail, and layer setup.
const RiderScene = preload("res://rider/marisa_rider.tscn")
const Face = preload("res://scripts/player/marisa_face.gd")
var _film := ShaderMaterial.new()
var _film_rect := ColorRect.new()
var _taa := TAAController.new()
var _indoor_blur := 0.0
const PIVOT := Vector3(0, 1.38, 0)
const FLIGHT_PIVOT := Vector3(0, 1.53, 0)
const DEFAULT_BOOM := 4.35
const MIN_CHASE := 1.45
const MAX_CHASE := 8.5
const SHOULDER := 0.26
var rider: Node3D
var broom_pivot := Node3D.new()
var broom_visual: Node3D
var _broom_rest := Transform3D.IDENTITY
var gold_trail := GoldTrail.new()
var _shadow_disc := MeshInstance3D.new()
var _summon_sparks := CPUParticles3D.new()
var _summon_ring := MeshInstance3D.new()
var _ring_tint := StandardMaterial3D.new()
var face := Face.new()
var _probe := PhysicsShapeQueryParameters3D.new()
var _reach := 1.0
var mounted := false
var first_person := false
var chase_distance := DEFAULT_BOOM
var _smooth_distance := DEFAULT_BOOM
var _cam_yaw := 0.0
var _cam_pitch := 0.0
var _follow_lag := Vector3.ZERO
var _lateral_blend := 0.0
var side_saddle := false
var seat_phase := 0.0
var speed_mode := 1
var boost_held := false
var boost_weight := 0.0
var rise_input := 0.0
var bank := 0.0
var lift_pitch := 0.0
var summon_smile := 0.0
var _summon_time := SUMMON_DURATION
var _summon_base_y := 0.0
var _last_yaw := 0.0
var _turn_speed := 0.0
var _jump_queued := false
var _last_mounted_notified := false
var _last_fp_notified := false
const LOCK_NAMES := ["RemiliaDoor", "RemiliaLock", "RemiliaBlocker", "RemiliaDoorCollider"]
var viewport := SubViewport.new()
var villa: Node3D
var walker := CharacterBody3D.new()
var camera := Camera3D.new()
var hint := Label.new()
var wall_lock: Node3D
var look_yaw := 0.0
var look_pitch := 0.0
var drag := false
var axis := Vector2.ZERO
var clock := 0.0
var sun_is_up := true
var door_open := false
var lock_hold := false
var stopped := false
var stage: Node
var lights: Array[OmniLight3D] = []
var render_zones := {}
var last_light_at := Vector3.INF
var _active := false

func _mark_rider_layers(node: Node, part_is_head: bool = false) -> void:
	var label := str(node.name).to_lower()
	part_is_head = part_is_head or label in HEAD_PARTS
	if node is GeometryInstance3D:
		node.layers = RIDER_LAYER if part_is_head else RIDER_LAYER | BODY_LAYER
	for child in node.get_children():
		_mark_rider_layers(child, part_is_head)

func _build_broom() -> void:
	var path := "res://rider/local_assets/marisa_broom.glb"
	if ResourceLoader.exists(path):
		var packed := load(path) as PackedScene
		if packed != null:
			broom_visual = packed.instantiate() as Node3D
			if broom_visual != null:
				Appearance.paint_model(broom_visual)
	if broom_visual == null:
		broom_visual = Props.broom()
	broom_pivot.add_child(broom_visual)
	_broom_rest = broom_visual.transform
	broom_visual.visible = mounted
	_prepare_summon_effect()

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
	broom_pivot.add_child(_summon_sparks)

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
	broom_pivot.add_child(_summon_ring)

func is_summoning() -> bool:
	return mounted and _summon_time < SUMMON_DURATION

func set_mounted(next: bool, animate: bool = false) -> void:
	mounted = next
	side_saddle = false
	seat_phase = 0.0
	var lift_y := SUMMON_RISE if (next and not animate) else 0.0
	if is_instance_valid(rider):
		rider.position = Vector3(0.0, lift_y, 0.0)
		rider.side_weight = 0.0
		if rider.has_method("set_mounted"):
			rider.call("set_mounted", next and not animate)
	broom_pivot.position = Vector3(0.0, lift_y, 0.0)
	walker.velocity = Vector3.ZERO
	bank = 0.0
	lift_pitch = 0.0
	boost_weight = 0.0
	summon_smile = 0.0
	_turn_speed = 0.0
	_last_yaw = look_yaw
	_summon_time = 0.0 if next and animate else SUMMON_DURATION
	_summon_base_y = walker.position.y
	_summon_ring.hide()
	_summon_sparks.emitting = false
	if is_instance_valid(broom_visual):
		broom_visual.transform = _broom_rest
		broom_visual.visible = next and not is_summoning() and is_instance_valid(rider) and rider.visible
	if not next and is_instance_valid(rider):
		rider.rotation = Vector3(0.0, look_yaw, 0.0)
		broom_pivot.rotation = Vector3(0.0, look_yaw, 0.0)
		gold_trail.clear()
	_sync_flight_bridge()

func toggle_mount() -> void:
	if not _active or _frozen() or _arrival > 0.0: return
	set_mounted(not mounted, not mounted)

func toggle_side_saddle() -> void:
	if not mounted: return
	side_saddle = not side_saddle
	if side_saddle:
		boost_held = false
		running = false
	if stage != null and stage.api != null:
		if stage.api.has_method("seatMode") or OS.has_feature("web"):
			stage.api.seatMode(side_saddle)

func cycle_speed_mode(mode: int = -1) -> void:
	if mode >= 0:
		speed_mode = clampi(mode, 0, FLIGHT_SPEEDS.size() - 1)
	else:
		speed_mode = (speed_mode + 1) % FLIGHT_SPEEDS.size()

func request_jump() -> void:
	if not mounted:
		_jump_queued = true

func set_first_person(enabled: bool) -> void:
	first_person = enabled
	_sync_flight_bridge()
	_follow(0.0)

func set_chase_distance(dist: float, immediate: bool = true) -> void:
	chase_distance = clampf(dist, MIN_CHASE, MAX_CHASE)
	if immediate:
		_smooth_distance = chase_distance
	_follow(0.0)

func zoom_by(delta: float) -> void:
	chase_distance = clampf(chase_distance + delta, MIN_CHASE, MAX_CHASE)

func core_position() -> Vector3:
	return walker.position + Vector3.UP * (0.95 if mounted else 0.91)

func _sync_flight_bridge() -> void:
	if stage == null or stage.api == null: return
	if _last_mounted_notified != mounted:
		_last_mounted_notified = mounted
		if stage.api.has_method("flightMode") or OS.has_feature("web"):
			stage.api.flightMode(mounted)
	if _last_fp_notified != first_person:
		_last_fp_notified = first_person
		if stage.api.has_method("camera") or OS.has_feature("web"):
			stage.api.camera(first_person)

func build(scene: PackedScene, world: Node = null) -> bool:
	stage = world
	layer = 4
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	# Disable embedded world input: it is driven by the parent canvas and mobile bridge.
	viewport.gui_disable_input = true
	add_child(viewport)
	villa = scene.instantiate() as Node3D
	if villa == null: return false
	viewport.add_child(villa)
	room_root = villa
	var spawn := point("PlayerSpawn")
	if spawn == null: return false
	walker.position = spawn.global_position + Vector3.UP * 0.05
	walker.floor_snap_length = 0.32
	walker.floor_max_angle = deg_to_rad(53.0)
	walker.floor_constant_speed = true
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.29
	capsule.height = 1.65
	collider.position.y = 0.825
	collider.shape = capsule
	walker.add_child(collider)
	if stage != null and stage.get("pilot") != null:
		chase_distance = clampf(float(stage.pilot.chase_distance), MIN_CHASE, MAX_CHASE)
		_smooth_distance = chase_distance
	camera.near = 0.06
	camera.far = 145.0
	camera.fov = 64.0
	rider = RiderScene.instantiate() as Node3D
	walker.add_child(rider)
	_mark_rider_layers(rider)
	var shadow_quad := QuadMesh.new()
	shadow_quad.size = Vector2(1.05, 1.05)
	var shadow_mat := ShaderMaterial.new()
	shadow_mat.shader = preload("res://scripts/interior/scarlet_contact.gdshader")
	_shadow_disc.mesh = shadow_quad
	_shadow_disc.material_override = shadow_mat
	_shadow_disc.rotation.x = -PI * 0.5
	_shadow_disc.position = Vector3(0.0, 0.025, 0.0)
	_shadow_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	walker.add_child(_shadow_disc)
	walker.add_child(broom_pivot)
	_build_broom()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.20
	_probe.shape = sphere
	_probe.exclude = [walker.get_rid()]
	walker.add_child(camera)
	viewport.add_child(walker)
	viewport.add_child(gold_trail)
	camera.make_current()
	rider.set_mounted(false)
	face.bind(rider)
	if is_instance_valid(stage) and stage.get("face") != null:
		face.manual_mood = stage.face.manual_mood
	var target := point("EntryLook")
	if target == null: target = point("FoyerFocus")
	if target != null: aim_at(target.global_position)
	else:
		look_yaw = spawn.rotation.y
		look_pitch = -0.10
		_reset_chase()
	var canvas := TextureRect.new()
	canvas.texture = viewport.get_texture()
	canvas.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	_film.shader = FILM_SHADER
	_film.set_shader_parameter(&"edge_filter", true)
	_film.set_shader_parameter(&"compact", false)
	_film.set_shader_parameter(&"bloom_boost", 0.34)
	_film_rect.material = _film
	_film_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_film_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_film_rect.visible = _allow_post(-1)
	add_child(_film_rect)
	add_child(_taa)
	_taa.setup(viewport, _film)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_top = -92
	hint.offset_bottom = -52
	hint.offset_left = -220
	hint.offset_right = 220
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_color_override("font_color", Color("#f7e3b5"))
	hint.add_theme_color_override("font_outline_color", Color("#26151c"))
	hint.add_theme_constant_override("outline_size", 7)
	hint.add_theme_font_size_override("font_size", 19)
	var font_path := "res://scripts/interior/scarlet_ui.otf"
	if ResourceLoader.exists(font_path):
		hint.add_theme_font_override("font", load(font_path) as Font)
	add_child(hint)
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#221725")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c8c2d8")
	env.ambient_light_energy = 0.44
	env.ambient_light_sky_contribution = 0.0
	# Match outdoor AgX + paint_curve + multi-level HDR Bloom so Marisa & halls look cohesive.
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.04
	env.tonemap_white = 5.6
	env.adjustment_enabled = true
	env.adjustment_color_correction = PAINT_CURVE
	env.adjustment_saturation = 1.075
	env.adjustment_contrast = 1.055
	env.glow_enabled = _allow_glow(-1)
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(0, 0.0)
	env.set_glow_level(1, 0.36)
	env.set_glow_level(2, 0.70)
	env.set_glow_level(3, 0.86)
	env.set_glow_level(4, 0.52)
	env.set_glow_level(5, 0.22)
	env.glow_intensity = 0.56
	env.glow_strength = 0.88
	env.glow_bloom = 0.062
	env.glow_hdr_threshold = 1.02
	env.glow_hdr_scale = 1.42
	env.glow_hdr_luminance_cap = 7.5
	world_env.environment = env
	environment = env
	viewport.add_child(world_env)
	# Overhead angled key matching outdoor warmth (negative X pitch shines downward in Godot).
	var bounce := DirectionalLight3D.new()
	bounce.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	bounce.light_color = Color("#fff0dc")
	bounce.light_energy = 1.05
	bounce.light_specular = 0.25
	viewport.add_child(bounce)
	_apply_indoor_globals()
	for title in LOCK_NAMES:
		var match_node := villa.find_child(title, true, false) as Node3D
		if match_node != null:
			wall_lock = match_node
			break
	for id: String in ["ScarletVestibule", "ScarletNightChamber", "FlandreSealedChamber"]:
		var piece := villa.find_child(id, true, false) as MeshInstance3D
		if piece != null: render_zones[id] = piece
	add_room_finish()
	seed_lights()
	if stage != null:
		set_clock(stage.world_time)
	adjust_size()
	get_viewport().size_changed.connect(adjust_size)
	_active = true
	if stage != null and stage.api != null:
		if stage.api.has_method("flightMode") or OS.has_feature("web"):
			stage.api.flightMode(mounted)
	return true

func _apply_indoor_globals() -> void:
	RenderingServer.global_shader_parameter_set("genso_indoor", 1.0)
	RenderingServer.global_shader_parameter_set("genso_sun_direction", Vector3(0.32, 0.74, 0.59).normalized())
	RenderingServer.global_shader_parameter_set("genso_daylight", 0.85)
	RenderingServer.global_shader_parameter_set("genso_dawn", 0.0)
	RenderingServer.global_shader_parameter_set("genso_dusk", 0.0)

func point(id: String) -> Marker3D:
	return room_root.find_child(id, true, false) as Marker3D

func aim_at(target: Vector3) -> void:
	# Yaw is relative to the player's feet, never the offset shoulder camera.
	var d := target - (walker.global_position + PIVOT)
	look_yaw = atan2(-d.x, -d.z)
	look_pitch = clampf(atan2(d.y - 0.16, Vector2(d.x,d.z).length() + chase_distance), -0.85, 0.35)
	_last_yaw = look_yaw
	_reset_chase()

func _reset_chase() -> void:
	rider.rotation = Vector3(0.0, look_yaw, 0.0)
	broom_pivot.rotation = rider.rotation
	if mounted:
		rider.pose_flight(0.0, bank, 0.0, 0.0, 0.0)
	else:
		rider.pose_ground(0., 0., 0., false, false, 0.)
	_follow(0.)

func _clear_fraction(offset: Vector3) -> float:
	_probe.motion = offset
	var hit := walker.get_world_3d().direct_space_state.cast_motion(_probe)
	return hit[0] if not hit.is_empty() else 1.0

func _follow(dt: float) -> void:
	var pivot := FLIGHT_PIVOT if mounted else PIVOT
	var fighting: bool = is_instance_valid(encounter) and encounter.state == "fight"
	var snap := dt <= 0.0
	if snap:
		_smooth_distance = chase_distance
		_cam_yaw = look_yaw
		_cam_pitch = look_pitch
		_follow_lag = Vector3.ZERO
		_lateral_blend = SHOULDER if fighting else 0.0
	else:
		var z_k := 1.0 - exp(-dt * 11.0)
		var r_k := 1.0 - exp(-dt * 14.0)
		_smooth_distance = lerpf(_smooth_distance, chase_distance, z_k)
		_cam_yaw = lerp_angle(_cam_yaw, look_yaw, r_k)
		_cam_pitch = lerpf(_cam_pitch, look_pitch, r_k)
		var target_lat := SHOULDER if fighting else 0.0
		_lateral_blend = lerpf(_lateral_blend, target_lat, 1.0 - exp(-dt * 9.0))
		var vel := walker.get_real_velocity()
		var speed := vel.length()
		var desired_lag := Vector3.ZERO if fighting else (-vel.limit_length(8.0) * 0.016 * smoothstep(0.4, 3.5, speed))
		_follow_lag = _follow_lag.lerp(desired_lag, 1.0 - exp(-dt * 8.0))
	if first_person:
		camera.position = pivot - Basis(Vector3.UP, look_yaw).z * (0.18 if mounted else 0.12)
		camera.rotation = Vector3(look_pitch, look_yaw, bank * 0.15)
		camera.set_cull_mask_value(4, false)
		return
	# Sweep a near-plane-sized sphere in the active room, not the parked exterior.
	# Retract immediately; ease only the return so a pillar can't cut across the lens.
	var focus_w: float = stage.combat.focus_weight if (fighting and is_instance_valid(stage) and stage.get("combat") != null) else 0.0
	var view_yaw := look_yaw if fighting else _cam_yaw
	var view_pitch := (look_pitch - 0.05 - focus_w * 0.14) if fighting else _cam_pitch
	var view := Basis.from_euler(Vector3(view_pitch, view_yaw, 0))
	var dist := (chase_distance + 0.35 + focus_w * 1.15) if fighting else _smooth_distance
	var zoom_t := inverse_lerp(MIN_CHASE, MAX_CHASE, dist)
	var lift := (0.25 if mounted else 0.16) + lerpf(0.06, 0.24, zoom_t)
	if fighting:
		lift += 0.38 + focus_w * 0.82
	var arm := view.z * dist + view.x * _lateral_blend + Vector3.UP * lift
	var low_cap := lerpf(-0.62, -0.98, zoom_t)
	arm.y = maxf(arm.y, low_cap)
	_probe.transform = Transform3D(Basis.IDENTITY, walker.global_position + pivot)
	var safe := _clear_fraction(arm)
	# Keep the lens in front of the decorative moulding on solid doors.
	if safe < 1.0: safe = maxf(0., safe - 0.29 / maxf(arm.length(), 0.001))
	_reach = safe if snap else minf(safe, lerpf(_reach, safe, 1.0 - exp(-dt * 9.0)))
	arm *= _reach
	# Back to a wall: look down over the hat instead of moving into the head.
	# Test the lifted path as well, notably under lintels and gallery stairs.
	var pitch := view_pitch
	var depth := dist * _reach
	var tight := 1.0 - smoothstep(1.25, 3.05, depth)
	if tight > 0.0:
		var back := Basis(Vector3.UP, view_yaw).z
		arm -= back * 0.25 * (1.0 - smoothstep(0., 0.42, depth))
		arm.y += 0.50 * pow(maxf(0., 2.25 - depth), 2)
		arm *= _clear_fraction(arm)
		var raised := -atan2(arm.y + 0.34, maxf(0.01, arm.dot(back)))
		pitch = lerpf(pitch, raised, sqrt(tight))
	camera.position = pivot + arm + _follow_lag
	camera.rotation = Vector3(pitch, view_yaw, bank * 0.34)
	camera.set_cull_mask_value(4, arm.length() > 0.78)

func _step_summon(delta: float) -> void:
	var prior := _summon_time / SUMMON_DURATION
	_summon_time = minf(SUMMON_DURATION, _summon_time + delta)
	var phase := _summon_time / SUMMON_DURATION
	var seat := smoothstep(.39, .94, phase)
	var raised := SUMMON_RISE * seat
	if is_instance_valid(rider):
		rider.position = Vector3(0.0, raised, 0.0)
		rider.rotation = Vector3(0.0, look_yaw, 0.0)
	broom_pivot.position = Vector3(0.0, raised, 0.0)
	broom_pivot.rotation = Vector3(0.0, look_yaw, 0.0)
	summon_smile = smoothstep(.09, .26, phase) * (1.0 - smoothstep(.89, 1.0, phase))
	var materialized := smoothstep(.075, .35, phase)
	var pivot_at := Vector3(.24, .88 - raised, -.04).lerp(Vector3.ZERO, seat)
	var orientation := Basis.from_euler(Vector3(.70, -.16, -.11) * (1.0 - seat))
	var hand := Transform3D(orientation, pivot_at + Vector3.UP * sin(seat * PI) * .16)
	if is_instance_valid(broom_visual):
		broom_visual.visible = materialized > .001 and rider.visible
		broom_visual.transform = hand.scaled_local(Vector3.ONE * lerpf(.08, 1.0, materialized)) * _broom_rest
		hand = broom_visual.transform
	rider.pose_summon(delta, phase, hand, raised)
	var grip := hand * HANDLE_GRIP
	if prior < .125 and phase >= .125:
		_summon_sparks.position = grip
		_summon_sparks.restart()
		_summon_sparks.emitting = true
	_summon_ring.visible = phase >= .07 and phase < .42
	if _summon_ring.visible:
		var flare := smoothstep(.07, .42, phase)
		_summon_ring.position = grip
		_summon_ring.rotation = Vector3(.38, 0, .29)
		_summon_ring.scale = Vector3.ONE * lerpf(.24, 1.85, flare)
		_ring_tint.albedo_color.a = sin(PI * flare) * .84
	face.tick(delta, 0.0, 0.0, 0.0, false, 0.0, summon_smile)
	if phase < 1.0:
		return
	if is_instance_valid(rider):
		rider.position = Vector3(0.0, SUMMON_RISE, 0.0)
	broom_pivot.position = Vector3(0.0, SUMMON_RISE, 0.0)
	walker.velocity.y = 1.8
	if is_instance_valid(broom_visual):
		broom_visual.transform = _broom_rest
		broom_visual.visible = rider.visible
	rider.set_mounted(true)
	summon_smile = 0.0

func _animate_rider(dt: float, motion: Vector3, sprint: bool, axes: Vector2 = Vector2.ZERO, lift_cmd: float = 0.0) -> void:
	var facing := motion
	var casting := false
	var brace := false
	var fighting: bool = is_instance_valid(encounter) and encounter.state == "fight"
	if fighting:
		var battle: Node = encounter.battle
		facing = battle.origin - core_position()
		casting = battle.fire_cd > 0.0 or battle.repeats > 0
		brace = battle.skill == "spark" and battle.repeats > 0
	var velocity := walker.get_real_velocity()
	var speed := Vector2(velocity.x, velocity.z).length()
	rider.set_combat_pose(facing.normalized(), 1.0 if casting else 0.0, 1.0 if brace else 0.0)
	_shadow_disc.visible = is_instance_valid(rider) and rider.visible and not first_person
	if _shadow_disc.visible:
		if mounted and not is_summoning():
			var space := walker.get_world_3d().direct_space_state
			var q := PhysicsRayQueryParameters3D.create(walker.global_position + Vector3.UP * 0.4, walker.global_position - Vector3.UP * 7.0)
			q.exclude = [walker.get_rid()]
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				_shadow_disc.visible = false
			else:
				var dist := walker.global_position.y - float(hit.position.y)
				_shadow_disc.global_position = Vector3(walker.global_position.x, float(hit.position.y) + 0.025, walker.global_position.z)
				var k := clampf(1.0 - dist * 0.09, 0.35, 1.0)
				_shadow_disc.scale = Vector3(k, k, 1.0)
		else:
			_shadow_disc.position = Vector3(0.0, 0.025, 0.0)
			var lift_k := clampf(1.0 - rider.position.y * 0.25, 0.72, 1.0)
			_shadow_disc.scale = Vector3(lift_k, lift_k, 1.0)
	if mounted:
		var target_yaw := atan2(-facing.x, -facing.z) if fighting and Vector2(facing.x, facing.z).length_squared() > 0.03 else look_yaw
		var steering := angle_difference(_last_yaw, look_yaw) / maxf(dt, 0.001) if dt > 0.0 else 0.0
		_turn_speed = lerpf(_turn_speed, clampf(steering, -4.0, 4.0), 1.0 - exp(-dt * 9.0))
		_last_yaw = look_yaw
		var flown := velocity.length()
		var fw := smoothstep(0.6, 12.0, flown)
		var target_bank := clampf(0.35 * tanh(_turn_speed * 0.56) * fw - 0.23 * axes.x, -0.55, 0.55)
		var damp := 1.0 - exp(-dt * 6.0)
		bank = lerpf(bank, target_bank, damp)
		var slope := atan2(velocity.y, maxf(speed, 3.2))
		lift_pitch = lerpf(lift_pitch, clampf(slope * 0.42, -0.38, 0.38) - boost_weight * 0.048, damp)
		var body_rot := Vector3(lift_pitch, lerp_angle(rider.rotation.y, target_yaw, 1.0 - exp(-dt * 12.0)), bank)
		rider.rotation = body_rot
		broom_pivot.rotation = body_rot
		rider.side_weight = smoothstep(0.0, 1.0, seat_phase)
		rider.pose_flight(dt, bank, lift_cmd, flown * 1.25, boost_weight)
		if is_instance_valid(broom_visual):
			broom_visual.visible = rider.visible and not is_summoning()
			var tip := broom_visual.to_global(Vector3(0, 0, 1.25))
			gold_trail.update_trail(dt, tip, rider.visible and not is_summoning(), flown, camera.global_position)
		face.combat_strength = 0.8 if fighting else 0.0
		face.focus_mode = stage.combat.focus_weight if (fighting and is_instance_valid(stage) and stage.get("combat") != null) else 0.0
		face.talking = is_instance_valid(stage) and stage.dialogue_active
		if brace:
			face.trigger_shout(0.45)
		face.tick(dt, speed, bank, clampf(lift_pitch / 0.16, -1.0, 1.0), true, boost_weight, 0.0)
		camera.fov = lerpf(camera.fov, 69.5 + 6.5 * boost_weight, 1.0 - exp(-dt * 4.6))
		_update_indoor_post(dt, flown, true)
		return
	if is_instance_valid(broom_visual):
		broom_visual.visible = false
	gold_trail.clear()
	bank = lerpf(bank, 0.0, 1.0 - exp(-dt * 8.0))
	lift_pitch = lerpf(lift_pitch, 0.0, 1.0 - exp(-dt * 8.0))
	if first_person:
		rider.rotation = Vector3(0.0, look_yaw, 0.0)
	elif Vector2(facing.x, facing.z).length_squared() > 0.03:
		var heading := atan2(-facing.x, -facing.z)
		rider.rotation = Vector3(0.0, lerp_angle(rider.rotation.y, heading, 1.0 - exp(-16.0 * dt)), 0.0)
	broom_pivot.rotation = rider.rotation
	if rider.has_method("set_view_down"):
		rider.set_view_down(smoothstep(0.52, 1.35, -look_pitch) if first_person else 0.0)
	rider.pose_ground(dt, speed, motion.length(), sprint, not walker.is_on_floor(), walker.velocity.y)
	face.combat_strength = 0.8 if fighting else 0.0
	face.focus_mode = stage.combat.focus_weight if (fighting and is_instance_valid(stage) and stage.get("combat") != null) else 0.0
	face.talking = is_instance_valid(stage) and stage.dialogue_active
	if brace:
		face.trigger_shout(0.45)
	face.tick(dt, speed, 0., 0., false)
	var target_fov := 68.5 if (sprint and speed > 1.8) else 64.0
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-dt * 4.6))
	_update_indoor_post(dt, 0.0, false)

func _update_indoor_post(dt: float, flown: float, is_flying: bool) -> void:
	var target := 0.0
	if is_flying and not is_summoning():
		target = clampf(smoothstep(5.5, 22.0, flown) * 0.36 + boost_weight * 0.44, 0.0, 0.78)
	_indoor_blur = lerpf(_indoor_blur, target, 1.0 - exp(-dt * (6.5 if target > _indoor_blur else 9.0)))
	if _film_rect.visible:
		_film.set_shader_parameter(&"radial_blur", _indoor_blur)
		_film.set_shader_parameter(&"radial_center", Vector2(clampf(0.5 - bank * 0.07, 0.43, 0.57), 0.47))
		_film.set_shader_parameter(&"radial_chroma", clampf(0.28 + boost_weight * 0.40, 0.0, 0.80))
		_film.set_shader_parameter(&"source_scale", viewport.scaling_3d_scale)
	_taa.step(camera, _film_rect.visible and _allow_glow(-1) and not _frozen())

func raster_load() -> int:
	return int(encounter.raster_load()) if is_instance_valid(encounter) and encounter.has_method("raster_load") else 0

func _allow_post(tier: int) -> bool:
	if OS.has_feature("android"): return false
	if stage != null:
		if stage.get("low") == true or stage.get("mobile") == true or stage.get("_native_ui") == true:
			return false
		if tier < 0:
			var t: Variant = stage.get("_perf_tier")
			tier = 0 if t == null else int(t)
	elif tier < 0:
		tier = 0
	return tier < 2

func _allow_glow(tier: int) -> bool:
	if OS.has_feature("android"): return false
	if stage != null:
		if stage.get("low") == true or stage.get("mobile") == true or stage.get("_native_ui") == true:
			return false
		if tier < 0:
			var t: Variant = stage.get("_perf_tier")
			tier = 0 if t == null else int(t)
	elif tier < 0:
		tier = 0
	return tier == 0

func apply_quality(tier: int) -> void:
	var glow_ok := _allow_glow(tier)
	var post_ok := _allow_post(tier)
	if environment != null:
		environment.glow_enabled = glow_ok
	_film_rect.visible = post_ok
	_film.set_shader_parameter(&"edge_filter", post_ok)
	_film.set_shader_parameter(&"bloom_boost", 0.34 if glow_ok else (0.22 if post_ok else 0.0))
	if not glow_ok:
		_taa.disable(camera)
	adjust_size()

func adjust_size() -> void:
	var parent := get_viewport()
	if parent == null or parent.get_texture() == null: return
	# Physical viewport size and the same 3-D scale, applied exactly once.
	# Using get_visible_rect() here would inherit logical UI stretch dimensions.
	var raw := Vector2(parent.get_texture().get_size())
	var max_edge := maxf(raw.x, raw.y)
	var output_ratio := minf(1.0, 2560.0 / maxf(1.0, max_edge))
	raw *= output_ratio
	var target_size := Vector2i(roundi(raw.x), roundi(raw.y)).max(Vector2i(2, 2))
	if viewport.size != target_size:
		viewport.size = target_size
	# The texture has already been reduced on wide displays. Do not scale twice.
	var scale := minf(1.0, parent.scaling_3d_scale / output_ratio)
	if not is_equal_approx(viewport.scaling_3d_scale, scale):
		viewport.scaling_3d_scale = scale
	if viewport.msaa_3d != parent.msaa_3d:
		viewport.msaa_3d = parent.msaa_3d

func add_room_finish() -> void:
	# One batched soft contact-shadow layer replaces unsupported SSAO on Web.
	var stamps: Array[Vector4] = []
	for side: float in [-1.0, 1.0]:
		for z: float in [-14.18,-6.25,-.72,4.11]:
			stamps.append(Vector4(side * 7.19, .019, z, 1.3))
	for entry: Vector4 in [
		Vector4(6.12,.031,-30.44,4.5), Vector4(6.12,.031,-25.74,4.5),
		Vector4(-6.53,.021,-21.13,2.7),

		Vector4(13.07,4.535,-35.61,4.5), Vector4(-21.98,-4.466,-29.19,4.3)
	]:
		stamps.append(entry)
	var disc := QuadMesh.new()
	disc.size = Vector2.ONE
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = disc
	batch.instance_count = stamps.size()
	for i in stamps.size():
		var a := stamps[i]
		var basis := Basis(Vector3.RIGHT, -PI * 0.5).scaled(Vector3(a.w, 1, a.w))
		batch.set_instance_transform(i, Transform3D(basis, Vector3(a.x,a.y,a.z)))
	var footprints := MultiMeshInstance3D.new()
	var softened := ShaderMaterial.new()
	softened.shader = preload("res://scripts/interior/scarlet_contact.gdshader")
	footprints.multimesh = batch
	footprints.material_override = softened
	footprints.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	villa.add_child(footprints)
	# Two layers over a collidable iron door, not volumetric screen fog.
	for k in 2:
		var layer_mesh := QuadMesh.new()
		layer_mesh.size = Vector2(4.86,4.89) if k==0 else Vector2(4.72,1.66)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://scripts/interior/scarlet_mist.gdshader")
		layer_mesh.material = mat
		var mist := MeshInstance3D.new()
		mist.mesh = layer_mesh
		mist.position = Vector3(-13,-2.11,-33.66) if k==0 else Vector3(-13,-3.8,-33.3)
		mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		villa.add_child(mist)

func seed_lights() -> void:
	var luminaires := villa.find_children("Lamp_*", "Marker3D", true, false)
	for n: Node in luminaires:
		var lamp := n as Marker3D
		add_light(lamp.global_position, Color("#ffc68e"), 1.38, 8.9)
	for lz: float in [-10.9, -0.9]:
		add_light(Vector3(0, 4.7, lz), Color("#ffe1af"), 1.82, 13.9)
	for wall_side: float in [-1.0, 1.0]:
		for lz: float in [-12.4,-3.15,2.89]:
			add_light(Vector3(wall_side*6.75, 3.0, lz), Color("#ffc18a"), .87, 7.8)
	add_light(Vector3(0,6.4,-13.25), Color("#c7b8ff"), .78, 9.2)
	add_light(Vector3(0,3,-20.4), Color("#ffd0aa"), 1.53, 12.4)
	add_light(Vector3(-13,-2.1,-32.9),Color("#a0baff"),1.56,6.9)
	for entry in [
		["FoyerFocus", Vector3(0, 4, 0), Color("#ffd0a1"), 1.3, 15.0],
		["RemiliaPoint", Vector3(0, 3.1, -2), Color("#ffa88b"), 1.32, 10.2],
		["FlandrePoint", Vector3(1, 3.6, -2), Color("#cbb1ff"), 1.23, 11.0],
		["KitchenPoint", Vector3(0, 3.6, -2), Color("#ffd49b"), 1.35, 10.0],
		["TeaPoint", Vector3(0, 3.6, -2), Color("#ffd1a0"), 1.35, 10.0],
	]:
		var mark := point(str(entry[0]))
		if mark != null: add_light(mark.global_position + entry[1] as Vector3, entry[2], entry[3], entry[4])
	if lights.is_empty(): add_light(walker.position + Vector3(0,4,-5), Color("#ffcd9c"), 1.5, 18)
	update_lights(true)

func add_light(pos: Vector3, tint: Color, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = pos
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.omni_attenuation = 1.24
	lamp.shadow_enabled = false
	villa.add_child(lamp)
	lights.append(lamp)

func update_lights(force := false) -> void:
	if not force and last_light_at.distance_squared_to(walker.position) < 1.0: return
	last_light_at = walker.position
	# Conservative portal culling: bedrooms/library stay visible from their open
	# approaches, but their mesh batches aren't submitted from unrelated rooms.
	var p := walker.position
	var views := {
		"ScarletVestibule": p.z > -31.0,
		"ScarletNightChamber": p.x > 6.7 and p.z < -20.0 and p.y > 2.5,
		"FlandreSealedChamber": p.x < -15.9 and p.z < -24.4 and p.z > -33.2 and p.y < 0.5,
	}
	for id in render_zones: (render_zones[id] as MeshInstance3D).visible = views[id]
	var ranked := lights.duplicate()
	ranked.sort_custom(func(a: OmniLight3D, b: OmniLight3D) -> bool: return a.position.distance_squared_to(last_light_at) / a.omni_range < b.position.distance_squared_to(last_light_at) / b.omni_range)
	var cap := 5 if stage == null or not stage.mobile else 3
	for i in ranked.size(): ranked[i].visible = i < cap

func set_clock(value: float) -> void:
	clock = value
	const Day = preload("res://scripts/env/day_cycle.gd")
	var phase := Day.phase_at(value)
	sun_is_up = phase != 3
	# Inactive rooms are outside the tree: no physics, particles, clock ticks
	# or lighting updates. Door locks catch up when foyer is restored.
	if room_id != "mansion":
		room_root.update_clock(value)
		return
	if not sun_is_up and not door_open: set_door(true)
	if sun_is_up and door_open:
		var entry := point("RemiliaPoint")
		if entry != null and walker.position.x > 7.65 and walker.position.x < 17.95 and walker.position.z < -27.88 and walker.position.z > -39.3 and walker.position.y > 3.9:
			lock_hold = true
		else:
			lock_hold = false
			set_door(false)

func set_door(open: bool) -> void:
	door_open = open
	if wall_lock == null: return
	wall_lock.visible = not open
	var shape := wall_lock as CollisionShape3D
	if shape != null: shape.set_deferred("disabled", open)
	for n: Node in wall_lock.find_children("*", "CollisionShape3D", true, false):
		(n as CollisionShape3D).set_deferred("disabled", open)

func near(id: String, radius: float) -> bool:
	var mark := point(id)
	return mark != null and walker.position.distance_to(mark.global_position) <= radius

func _frozen() -> bool:
	return stopped or is_instance_valid(threshold) or dialogue_locked or (is_instance_valid(encounter) and encounter.blocks_move())

func _clear_input() -> void:
	axis = Vector2.ZERO
	drag = false
	running = false
	boost_held = false
	rise_input = 0.0
	_jump_queued = false
	walker.velocity = Vector3.ZERO

func _ask() -> void:
	_clear_input()
	if stage!=null and stage.api: stage.api.photoMode(true)
	threshold = Threshold.new()
	add_child(threshold)
	threshold.chosen.connect(_decide)
	update_hint()

func _decide(yes: bool) -> void:
	if not is_instance_valid(threshold) or stopped: return
	threshold.hide()
	threshold.queue_free()
	threshold = null
	if stage!=null and stage.api: stage.api.photoMode(false)
	_clear_input()
	if yes: enter_annex("library")
	else: update_hint()

func enter_annex(id: String) -> bool:
	if room_id != "mansion" or not ANNEXES.has(id): return false
	var scene := load(ANNEXES[id]) as PackedScene
	if scene == null: return false
	var next := scene.instantiate() as Node3D
	if next==null or not next.has_node("PlayerSpawn"):
		if next: next.free()
		return false
	_clear_input()
	gold_trail.clear()
	return_pos = Vector3(-13,-4.435,-32.14) if id=="library" else Vector3(0,.055,-22.89)
	viewport.remove_child(villa)
	room_id = id
	room_root = next
	next.mobile = stage != null and stage.mobile
	viewport.add_child(next)
	walker.position = point("PlayerSpawn").global_position
	look_pitch = -0.09
	look_yaw = 0.
	_last_yaw = 0.
	_reset_chase()
	_taa.reset_history()
	environment.fog_enabled = true
	environment.fog_light_color = Color("#555172" if id=="library" else "#704451")
	environment.fog_mode = Environment.FOG_MODE_DEPTH if id=="library" else Environment.FOG_MODE_EXPONENTIAL
	environment.fog_depth_begin = 11.
	environment.fog_depth_end = 74.
	environment.fog_depth_curve = 1.4
	environment.fog_density = .98 if id=="library" else .004
	environment.fog_light_energy = .72
	environment.ambient_light_color = Color("#cdc6e4" if id=="library" else "#e6cad1")
	environment.ambient_light_energy = 0.46
	_apply_indoor_globals()
	next.update_clock(clock)
	next.focus(walker.position)
	_arrival = .32
	if stage != null and id == "library" and ResourceLoader.exists(ENCOUNTER):
		var code := load(ENCOUNTER) as Script
		if code != null and code.can_instantiate():
			encounter = code.new()
			room_root.add_child(encounter)
			encounter.setup(stage,walker,camera,point("ReaderSeat").global_position,self)
	room_changed.emit(room_id)
	_sync_flight_bridge()
	update_hint()
	return true

func leave_annex() -> void:
	if room_id == "mansion" or travel_locked or _frozen() or (is_instance_valid(encounter) and encounter.in_battle()): return
	_clear_input()
	gold_trail.clear()
	var former := room_root
	encounter = null
	viewport.remove_child(former)
	former.queue_free()
	room_id = "mansion"
	room_root = villa
	viewport.add_child(villa)
	walker.position = return_pos
	look_pitch = -0.10
	look_yaw = PI
	_last_yaw = PI
	_reset_chase()
	_taa.reset_history()
	environment.fog_enabled = false
	environment.ambient_light_color = Color("#c8c2d8")
	environment.ambient_light_energy = 0.44
	_apply_indoor_globals()
	set_clock(clock)
	update_lights(true)
	_arrival = .32
	room_changed.emit(room_id)
	_sync_flight_bridge()
	update_hint()

func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("genso_indoor", 0.0)
	# Loading a save or returning to title while in an annex owns a detached foyer.
	if is_instance_valid(villa) and villa.get_parent()==null:
		villa.free()

func update_hint() -> void:
	var prompt := ""
	if _frozen() or _arrival>0.: pass
	elif room_id != "mansion":
		if is_instance_valid(encounter): prompt = encounter.hint_text()
		if prompt.is_empty() and near("ExitPoint",3.5) and not travel_locked and not (is_instance_valid(encounter) and encounter.in_battle()):
			prompt = "返回红魔馆"
	elif near("ExitPoint", 2.8): prompt = "返回红魔馆庭院"
	elif near("LibraryPoint", 3.1): prompt = "不动的大图书馆"
	elif near("FeastPoint", 2.5): prompt = "进入宴会礼厅"
	elif near("FlandrePoint", 3.1): prompt = "二小姐的房间 · 门已锁上"
	elif near("RemiliaPoint", 3.1): prompt = "大小姐的卧室 · 夜间开放" if sun_is_up and not lock_hold else "大小姐的卧室"
	if hint.text == prompt and (stage == null or stage.prompt == prompt): return
	hint.text = prompt
	hint.visible = not prompt.is_empty()
	if stage != null:
		hint.visible = false if stage.api else not prompt.is_empty()
		stage._set_hint(prompt)

func interact() -> void:
	if not _active or _frozen() or _arrival>0.: return
	if room_id!="mansion":
		if is_instance_valid(encounter) and encounter.interact(): return
		if near("ExitPoint",3.5): leave_annex()
	elif near("ExitPoint",2.8): left.emit()
	elif near("LibraryPoint",3.1): _ask()
	elif near("FeastPoint",2.5): enter_annex("feast")
	else: update_hint()

func attack(key: String) -> void:
	if not is_instance_valid(encounter): return
	if key == "release" or (not _frozen() and _arrival <= 0.):
		encounter.attack(key)

func turn(delta: Vector2) -> void:
	if _frozen(): return
	look_yaw -= delta.x
	look_pitch = clampf(look_pitch - delta.y, -1.19, 0.65)
	# Physics applies the final orbit after the library's soft lock and movement.

func handle(event: InputEvent) -> void:
	if not _active or stopped: return
	if is_instance_valid(threshold):
		threshold.route(event)
		return
	if is_instance_valid(encounter) and encounter.handle(event):
		get_viewport().set_input_as_handled()
		return
	if _frozen(): return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_E:
				interact()
				get_viewport().set_input_as_handled()
			KEY_R:
				toggle_mount()
				get_viewport().set_input_as_handled()
			KEY_C:
				if mounted:
					toggle_side_saddle()
					get_viewport().set_input_as_handled()
			KEY_V:
				set_first_person(not first_person)
				get_viewport().set_input_as_handled()
			KEY_BRACKETLEFT:
				var label := face.cycle_manual_mood(-1)
				if is_instance_valid(stage) and stage.get("face") != null:
					stage.face.manual_mood = face.manual_mood
				if is_instance_valid(stage) and stage.api:
					stage.api.message("✦ 表情：" + label + ("（动态自动切换）" if face.manual_mood == 0 else "（按 \\ 恢复自动）"))
				get_viewport().set_input_as_handled()
			KEY_BRACKETRIGHT:
				var label := face.cycle_manual_mood(1)
				if is_instance_valid(stage) and stage.get("face") != null:
					stage.face.manual_mood = face.manual_mood
				if is_instance_valid(stage) and stage.api:
					stage.api.message("✦ 表情：" + label + ("（动态自动切换）" if face.manual_mood == 0 else "（按 \\ 恢复自动）"))
				get_viewport().set_input_as_handled()
			KEY_BACKSLASH:
				face.set_manual_mood(0)
				if is_instance_valid(stage) and stage.get("face") != null:
					stage.face.manual_mood = 0
				if is_instance_valid(stage) and stage.api:
					stage.api.message("✦ 表情：自动（随情境自然变化）")
				get_viewport().set_input_as_handled()
			KEY_SPACE:
				if not mounted:
					_jump_queued = true
					get_viewport().set_input_as_handled()
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			drag = event.pressed
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(-0.45)
			get_viewport().set_input_as_handled()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(0.45)
			get_viewport().set_input_as_handled()
	if event is InputEventMouseMotion and drag:
		turn(event.relative * 0.0038)

func _physics_process(delta: float) -> void:
	if not _active or stopped: return
	var horizontal := float(Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	var vertical := float(Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	var control := (Vector2(horizontal, vertical) + axis).limit_length()
	_arrival = maxf(0.,_arrival-delta)
	var sprint := running or Input.is_key_pressed(KEY_SHIFT)
	var fighting: bool = is_instance_valid(encounter) and encounter.state == "fight"
	var key_rise := (1.0 if (mounted and Input.is_key_pressed(KEY_SPACE)) else 0.0) - (1.0 if (mounted and not fighting and Input.is_key_pressed(KEY_Q)) else 0.0)
	var lift_cmd := clampf(rise_input + key_rise, -1.0, 1.0)
	if is_instance_valid(encounter) and not is_instance_valid(threshold):
		encounter.tick(delta,control.length_squared()>.01,sprint or (mounted and boost_weight > 0.35))
	if is_instance_valid(broom_visual):
		broom_visual.visible = mounted and not is_summoning() and is_instance_valid(rider) and rider.visible
	shared_hud.refresh(self, delta)
	if _frozen():
		_clear_input()
		gold_trail.clear()
		update_hint()
		return
	if is_summoning():
		_step_summon(delta)
		_follow(delta)
		if room_id == "mansion": update_lights()
		else: room_root.focus(walker.position)
		update_hint()
		return
	var focus_w: float = stage.combat.focus_weight if (fighting and is_instance_valid(stage) and stage.get("combat") != null) else 0.0
	if mounted:
		seat_phase = move_toward(seat_phase, 1.0 if side_saddle else 0.0, delta / 0.58)
		var seat_ease := smoothstep(0.0, 1.0, seat_phase)
		var boosting := not side_saddle and focus_w < 0.35 and (boost_held or running or Input.is_key_pressed(KEY_SHIFT))
		var airspeed: float = float(FLIGHT_SPEEDS[speed_mode]) * (1.42 if boosting else 1.0)
		var rise_speed: float = FLIGHT_RISE
		if focus_w > 0.001:
			airspeed = lerpf(airspeed, 4.8, focus_w)
			rise_speed = lerpf(rise_speed, 3.8, focus_w)
		var heading := Basis(Vector3.UP, look_yaw)
		var pitch_mag := clampf(look_pitch, -0.77, 0.88) * smoothstep(0.035, 0.28, absf(look_pitch))
		var pitch_drive := pitch_mag * (1.0 - smoothstep(0.02, 0.7, absf(lift_cmd))) * (1.0 - focus_w)
		var strafe := 1.0 if focus_w > 0.35 else 0.84
		var move_dir := heading * Vector3(control.x * strafe, -sin(pitch_drive) * control.y * 0.56, cos(pitch_drive) * control.y)
		var target := move_dir * airspeed + Vector3.UP * lift_cmd * rise_speed
		var cap := minf(float(FLIGHT_SPEEDS[speed_mode]), float(FLIGHT_SPEEDS[1])) * 0.45
		target = target.lerp(target.limit_length(cap), seat_ease)
		var horiz := Vector2(walker.velocity.x, walker.velocity.z)
		var resp := lerpf(6.7, 3.8, maxf(float(speed_mode) * 0.5, 0.64 if boosting else 0.0)) if control.length_squared() > 0.001 else 8.4
		resp = lerpf(resp, 2.75, seat_ease)
		resp = lerpf(resp, 22.0, focus_w)
		horiz = horiz.lerp(Vector2(target.x, target.z), 1.0 - exp(-resp * delta))
		var v_resp := lerpf(lerpf(5.6, 2.8, seat_ease), 22.0, focus_w)
		var vy := lerpf(walker.velocity.y, target.y, 1.0 - exp(-delta * v_resp))
		walker.velocity = Vector3(horiz.x, vy, horiz.y)
		if side_saddle:
			walker.velocity = walker.velocity.limit_length(lerpf(walker.velocity.length(), minf(walker.velocity.length(), cap), seat_ease))
		walker.move_and_slide()
		var sprinting := not side_saddle and focus_w < 0.35 and (boosting or speed_mode == 2) and control.length_squared() > 0.20
		boost_weight = lerpf(boost_weight, smoothstep(1.8, 8.0, walker.velocity.length()) if sprinting else 0.0, 1.0 - exp(-delta * 5.1))
		if walker.position.y < -45:
			walker.position = point("PlayerSpawn").global_position
			walker.velocity = Vector3.ZERO
		_animate_rider(delta, move_dir * airspeed, boosting, control, lift_cmd)
	else:
		var speed := RUN_SPEED if (sprint and focus_w < 0.35) else WALK_SPEED
		if focus_w > 0.001:
			speed = lerpf(speed, 2.15, focus_w)
		var motion := Basis(Vector3.UP, look_yaw) * Vector3(control.x, 0, control.y) * speed
		var horiz := Vector2(walker.velocity.x, walker.velocity.z)
		var resp := lerpf(13.0 if walker.is_on_floor() else 5.3, 22.0, focus_w)
		horiz = horiz.lerp(Vector2(motion.x, motion.z), 1.0 - exp(-resp * delta))
		walker.velocity.x = horiz.x
		walker.velocity.z = horiz.y
		if _jump_queued and walker.is_on_floor():
			walker.velocity.y = JUMP_SPEED
		_jump_queued = false
		if not walker.is_on_floor():
			walker.velocity.y = maxf(walker.velocity.y - GRAVITY * delta, -18.0)
		walker.move_and_slide()
		if walker.position.y < -45:
			walker.position = point("PlayerSpawn").global_position
			walker.velocity = Vector3.ZERO
		_animate_rider(delta, motion, sprint, control, 0.0)
	_follow(delta)
	if room_id=="mansion": update_lights()
	else: room_root.focus(walker.position)
	update_hint()
