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
const WALK := 4.35
# Same scene as World, including the private GLB loader, surface paint and authored gaits.
# Only the presentation is instanced. No second inventory, combat or movement controller.
const RiderScene = preload("res://rider/marisa_rider.tscn")
const Face = preload("res://scripts/player/marisa_face.gd")
const PIVOT := Vector3(0, 1.34, 0)
const BOOM := 3.65
var rider: Node3D
var face := Face.new()
var _probe := PhysicsShapeQueryParameters3D.new()
var _reach := 1.0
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
	camera.near = 0.06
	camera.far = 145.0
	camera.fov = 66.0
	rider = RiderScene.instantiate() as Node3D
	walker.add_child(rider)
	var sphere := SphereShape3D.new()
	sphere.radius = 0.20
	_probe.shape = sphere
	_probe.exclude = [walker.get_rid()]
	walker.add_child(camera)
	viewport.add_child(walker)
	camera.make_current()
	rider.set_mounted(false)
	face.bind(rider)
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
	env.ambient_light_color = Color("#c4b9cb")
	env.ambient_light_energy = 0.68
	env.ambient_light_sky_contribution = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_env.environment = env
	environment = env
	viewport.add_child(world_env)
	# A single non-shadowed indirect bounce keeps dark walnut and ceiling relief
	# readable on Compatibility. It never contributes outside this World3D.
	var bounce := DirectionalLight3D.new()
	bounce.rotation_degrees = Vector3(52.0, -14.0, 0)
	bounce.light_color = Color("#ceb4a0")
	bounce.light_energy = 0.32
	bounce.light_specular = 0.16
	viewport.add_child(bounce)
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
	return true

func point(id: String) -> Marker3D:
	return room_root.find_child(id, true, false) as Marker3D

func aim_at(target: Vector3) -> void:
	# Yaw is relative to the player's feet, never the offset shoulder camera.
	var d := target - (walker.global_position + PIVOT)
	look_yaw = atan2(-d.x, -d.z)
	look_pitch = clampf(atan2(d.y - 0.16, Vector2(d.x,d.z).length() + BOOM), -0.85, 0.35)
	_reset_chase()

func _reset_chase() -> void:
	rider.rotation.y = look_yaw
	rider.pose_ground(0., 0., 0., false, false, 0.)
	_follow(0.)

func _clear_fraction(offset: Vector3) -> float:
	_probe.motion = offset
	var hit := walker.get_world_3d().direct_space_state.cast_motion(_probe)
	return hit[0] if not hit.is_empty() else 1.0

func _follow(dt: float) -> void:
	# Sweep a near-plane-sized sphere in the active room, not the parked exterior.
	# Retract immediately; ease only the return so a pillar can't cut across the lens.
	var view := Basis.from_euler(Vector3(look_pitch, look_yaw, 0))
	var arm := view.z * BOOM + view.x * 0.78 + Vector3.UP * 0.16
	arm.y = maxf(arm.y, -0.98)
	_probe.transform = Transform3D(Basis.IDENTITY, walker.global_position + PIVOT)
	var safe := _clear_fraction(arm)
	# Keep the lens in front of the decorative moulding on solid doors.
	if safe < 1.0: safe = maxf(0., safe - 0.29 / arm.length())
	_reach = safe if dt <= 0.0 else minf(safe, lerpf(_reach, safe, 1.0 - exp(-dt * 9.0)))
	arm *= _reach
	# Back to a wall: look down over the hat instead of moving into the head.
	# Test the lifted path as well, notably under lintels and gallery stairs.
	var pitch := look_pitch
	var depth := BOOM * _reach
	var tight := 1.0 - smoothstep(1.25, 3.05, depth)
	if tight > 0.0:
		var back := Basis(Vector3.UP, look_yaw).z
		arm -= back * 0.25 * (1.0 - smoothstep(0., 0.42, depth))
		arm.y += 0.50 * pow(maxf(0., 2.25 - depth), 2)
		arm *= _clear_fraction(arm)
		var raised := -atan2(arm.y + 0.34, maxf(0.01, arm.dot(back)))
		pitch = lerpf(pitch, raised, sqrt(tight))
	camera.position = PIVOT + arm
	camera.rotation = Vector3(pitch, look_yaw, 0)

func _animate_rider(dt: float, motion: Vector3, sprint: bool) -> void:
	var facing := motion
	var casting := false
	var brace := false
	var fighting: bool = is_instance_valid(encounter) and encounter.state == "fight"
	if fighting:
		# The existing arena solves projectiles and grazing from the walker core.
		# Match its auto-aim pose without ever using the camera as a muzzle.
		var battle: Node = encounter.battle
		facing = battle.origin - (walker.global_position + Vector3.UP * 0.91)
		casting = battle.fire_cd > 0.0 or battle.repeats > 0
		brace = battle.skill == "spark" and battle.repeats > 0
	if Vector2(facing.x, facing.z).length_squared() > 0.03:
		var heading := atan2(-facing.x, -facing.z)
		rider.rotation.y = lerp_angle(rider.rotation.y, heading, 1.0 - exp(-16.0 * dt))
	var velocity := walker.get_real_velocity()
	var speed := Vector2(velocity.x, velocity.z).length()
	rider.set_combat_pose(facing.normalized(), 1.0 if casting else 0.0, 1.0 if brace else 0.0)
	rider.pose_ground(dt, speed, motion.length(), sprint, not walker.is_on_floor(), walker.velocity.y)
	face.combat_strength = 0.8 if fighting else 0.0
	face.tick(dt, speed, 0., 0., false)

func raster_load() -> int:
	return int(encounter.raster_load()) if is_instance_valid(encounter) and encounter.has_method("raster_load") else 0

func adjust_size() -> void:
	var parent := get_viewport()
	# Physical viewport size and the same 3-D scale, applied exactly once.
	# Using get_visible_rect() here would inherit logical UI stretch dimensions.
	viewport.size = Vector2i(parent.get_texture().get_size()).max(Vector2i(2,2))
	viewport.scaling_3d_scale = parent.scaling_3d_scale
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
	return_pos = Vector3(-13,-4.435,-32.14) if id=="library" else Vector3(0,.055,-22.89)
	viewport.remove_child(villa)
	room_id = id
	room_root = next
	next.mobile = stage != null and stage.mobile
	viewport.add_child(next)
	walker.position = point("PlayerSpawn").global_position
	look_pitch = -0.09
	look_yaw = 0.
	_reset_chase()
	environment.fog_enabled = true
	environment.fog_light_color = Color("#555172" if id=="library" else "#704451")
	environment.fog_mode = Environment.FOG_MODE_DEPTH if id=="library" else Environment.FOG_MODE_EXPONENTIAL
	environment.fog_depth_begin = 11.
	environment.fog_depth_end = 74.
	environment.fog_depth_curve = 1.4
	environment.fog_density = .98 if id=="library" else .004
	environment.fog_light_energy = .72
	environment.ambient_light_color = Color("#cdc6e4" if id=="library" else "#e6cad1")
	environment.ambient_light_energy = .75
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
	update_hint()
	return true

func leave_annex() -> void:
	if room_id == "mansion" or travel_locked or _frozen() or (is_instance_valid(encounter) and encounter.in_battle()): return
	_clear_input()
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
	_reset_chase()
	environment.fog_enabled = false
	environment.ambient_light_color = Color("#c4b9cb")
	environment.ambient_light_energy = .68
	set_clock(clock)
	update_lights(true)
	_arrival = .32
	room_changed.emit(room_id)
	update_hint()

func _exit_tree() -> void:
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
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		interact()
		get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		drag = event.pressed
	if event is InputEventMouseMotion and drag:
		turn(event.relative * 0.0038)

func _physics_process(delta: float) -> void:
	if not _active or stopped: return
	var horizontal := float(Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	var vertical := float(Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	var control := (Vector2(horizontal, vertical) + axis).limit_length()
	_arrival = maxf(0.,_arrival-delta)
	var sprint := running or Input.is_key_pressed(KEY_SHIFT)
	if is_instance_valid(encounter) and not is_instance_valid(threshold):
		encounter.tick(delta,control.length_squared()>.01,sprint)
	shared_hud.refresh(self, delta)
	if _frozen():
		_clear_input()
		update_hint()
		return
	var speed := WALK*(1.87 if room_id=="library" and sprint else 1.)
	var motion := Basis(Vector3.UP, look_yaw) * Vector3(control.x, 0, control.y) * speed
	walker.velocity.x = move_toward(walker.velocity.x, motion.x, 29.0 * delta)
	walker.velocity.z = move_toward(walker.velocity.z, motion.z, 29.0 * delta)
	walker.velocity.y = maxf(walker.velocity.y - 24.0 * delta, -18.0)
	walker.move_and_slide()
	if walker.position.y < -45:
		walker.position = point("PlayerSpawn").global_position
		walker.velocity = Vector3.ZERO
	_animate_rider(delta, motion, room_id == "library" and sprint)
	_follow(delta)
	if room_id=="mansion": update_lights()
	else: room_root.focus(walker.position)
	update_hint()
