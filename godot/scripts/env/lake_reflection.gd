extends Node3D
## One frustum-gated offscreen reflection, shared by both lake basins. The
## material also has a baked terrain/sky fallback for distant and river views.

const WATER_LAYER := 2
const SOUTH_BASIN := Vector2(750, 890)
const NORTH_BASIN := Vector2(615, 740)
const NORTH_OFFSET := Vector2(-135, -1180)
const RESOLUTION_SCALE := 0.50
const MIRROR_OVERSCAN := 1.10
const DESKTOP_PIXEL_LIMIT := 960 * 540
const MOBILE_PIXEL_LIMIT := 480 * 270
const RIDER_LAYER := 8
const MOVING_INTERVAL := 0.110
const STILL_INTERVAL := 0.360

var source_camera: Camera3D
var surface_material: ShaderMaterial
var mirror_view: SubViewport
var mirror_camera: Camera3D
var plane_y := 0.0
var compact := false
var since_capture := 0.0
var original_environment: Environment
var raw_environment: Environment
var previous_camera := Transform3D.IDENTITY
var last_view_size := Vector2i.ZERO
var frames_since_capture := 0
var captured_fov := 0.0
var warmed := false


func configure(camera: Camera3D, material: ShaderMaterial, water_height: float, low: bool) -> void:
	source_camera = camera
	surface_material = material
	plane_y = water_height
	material.set_shader_parameter("mirror_strength", 0.0)
	if is_instance_valid(mirror_view):
		mirror_view.queue_free()
		mirror_view = null
	compact = low
	mirror_view = SubViewport.new()
	mirror_view.world_3d = camera.get_world_3d()
	mirror_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	mirror_view.gui_disable_input = true
	mirror_view.positional_shadow_atlas_size = 0
	mirror_view.msaa_3d = Viewport.MSAA_DISABLED
	mirror_view.mesh_lod_threshold = 4.0 if compact else 2.0
	mirror_view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	add_child(mirror_view)
	mirror_camera = Camera3D.new()
	mirror_view.add_child(mirror_camera)
	mirror_camera.current = true
	# Run after camera movement. Keep the last reflection during pacing gaps.
	process_priority = 2
	warmed = false
	since_capture = 0.0
	set_process(true)


func set_budget(tier: int) -> void:
	compact = tier >= 1
	var fallback_only := tier == 2
	mirror_view.mesh_lod_threshold = 4.0 if compact else 2.0
	if fallback_only:
		_disable()
	set_process(not fallback_only)


func _process(dt: float) -> void:
	if not is_instance_valid(source_camera) or not is_instance_valid(mirror_view):
		return
	var source := source_camera.get_camera_transform()
	var observer := source.origin
	var position_xz := Vector2(observer.x, observer.z)
	var normalized_range := minf(
		(position_xz / SOUTH_BASIN).length(),
		((position_xz - NORTH_OFFSET) / NORTH_BASIN).length()
	)
	var weight := (1.0 - smoothstep(1.17, 1.80, normalized_range)) \
		* (1.0 - smoothstep(405.0, 760.0, observer.y - plane_y))
	var visible_size := source_camera.get_viewport().get_visible_rect().size
	if weight <= .001 or visible_size.y < 2.0 or not _sees_lake(source, visible_size):
		_disable()
		return

	since_capture += dt
	frames_since_capture += 1
	var moving := not previous_camera.is_equal_approx(source) or absf(source_camera.fov-captured_fov)>.03
	var period := MOVING_INTERVAL if moving else STILL_INTERVAL
	if compact:
		period = .22 if moving else .55
	var pixel_limit := MOBILE_PIXEL_LIMIT if compact else DESKTOP_PIXEL_LIMIT
	var scale_factor := minf(RESOLUTION_SCALE, sqrt(float(pixel_limit) / (visible_size.x * visible_size.y)))
	var render_size := Vector2i((visible_size * scale_factor).round()).max(Vector2i(1, 1))
	# On a fill-rate-limited phone a single long frame can exceed the time
	# interval. Leave extra main-view frames between captures in that case.
	var skip_heavy := (compact and dt > .034 and frames_since_capture < 5) or (dt > .042 and frames_since_capture < 3)
	if warmed and (since_capture < period or skip_heavy) and render_size == last_view_size:
		surface_material.set_shader_parameter("mirror_strength", weight)
		return
	if render_size != last_view_size:
		last_view_size = render_size
		mirror_view.size = render_size

	var eye := observer
	eye.y = 2.0 * plane_y - eye.y
	var normal := Vector3.UP
	var direction := (-source.basis.z).bounce(normal)
	# Reverse the reflected up vector to preserve horizontal handedness.
	var up := -source.basis.y.bounce(normal)
	mirror_camera.global_transform = Transform3D(Basis.looking_at(direction, up), eye)
	mirror_camera.keep_aspect = source_camera.keep_aspect
	# Extra angular coverage keeps the edge blend outside the visible water.
	var half_angle := deg_to_rad(source_camera.fov * .5)
	var mirror_fov := rad_to_deg(2.0 * atan(tan(half_angle) * MIRROR_OVERSCAN))
	var mirror_far := minf(source_camera.far, 1800.0 if compact else 4200.0)
	mirror_camera.set_perspective(mirror_fov, source_camera.near, mirror_far)
	mirror_camera.cull_mask = (source_camera.cull_mask | RIDER_LAYER) & ~(WATER_LAYER | preload("res://scripts/boss/ice_field.gd").PROJECTILE_LAYER)
	_update_environment()
	var view := Projection(mirror_camera.global_transform.affine_inverse())
	surface_material.set_shader_parameter("mirror_projection", mirror_camera.get_camera_projection() * view)
	surface_material.set_shader_parameter("mirror_color", mirror_view.get_texture())
	surface_material.set_shader_parameter("mirror_strength", weight if warmed else 0.0)
	mirror_view.render_target_update_mode = SubViewport.UPDATE_ONCE

	frames_since_capture = 0
	captured_fov = source_camera.fov
	previous_camera = source
	since_capture = 0.0
	warmed = true


func _update_environment() -> void:
	var environment := source_camera.environment
	if not environment:
		environment = source_camera.get_world_3d().environment
	if not environment:
		mirror_camera.environment = null
		return
	if environment != original_environment:
		original_environment = environment
		raw_environment = environment.duplicate(false) as Environment
		raw_environment.glow_enabled = false
		raw_environment.adjustment_enabled = false
		raw_environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		raw_environment.tonemap_exposure = 1.0
		mirror_camera.environment = raw_environment
	# The main pass grades the composed lake once. Keep the offscreen atmosphere
	# current as the clock advances without copying or rebuilding the sky.
	raw_environment.sky = environment.sky
	raw_environment.ambient_light_color = environment.ambient_light_color
	raw_environment.ambient_light_energy = environment.ambient_light_energy
	raw_environment.fog_light_color = environment.fog_light_color
	raw_environment.fog_light_energy = environment.fog_light_energy
	raw_environment.fog_sun_scatter = environment.fog_sun_scatter
	raw_environment.fog_density = environment.fog_density
	raw_environment.fog_height = environment.fog_height
	raw_environment.fog_height_density = environment.fog_height_density


func _sees_lake(camera: Transform3D, viewport_px: Vector2) -> bool:
	var ratio := viewport_px.x / viewport_px.y
	var tangent := tan(deg_to_rad(source_camera.fov * .5))
	var wide_factor := sqrt(1.0 + maxf(ratio, 1.0 / ratio) ** 2.0)
	var diagonal := atan(tangent * wide_factor)
	if -camera.basis.z.y > sin(diagonal) and camera.origin.y > plane_y:
		return false
	return _overlaps_view(camera, Vector3(0.0, plane_y, 0.0), 955.0, diagonal) \
		or _overlaps_view(camera, Vector3(NORTH_OFFSET.x, plane_y, NORTH_OFFSET.y), 770.0, diagonal)


func _overlaps_view(camera: Transform3D, center: Vector3, radius: float, diagonal: float) -> bool:
	var offset := center - camera.origin
	var distance_to_center := offset.length()
	if distance_to_center <= radius:
		return true
	var apparent_radius := asin(minf(.99, radius / distance_to_center))
	return offset.dot(-camera.basis.z) / distance_to_center >= cos(diagonal + apparent_radius)


func _disable() -> void:
	if warmed:
		surface_material.set_shader_parameter("mirror_strength", 0.0)
		warmed = false
	since_capture = 0.0
	mirror_view.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _exit_tree() -> void:
	if is_instance_valid(surface_material):
		surface_material.set_shader_parameter("mirror_strength", 0.0)
		surface_material.set_shader_parameter("mirror_color", null)
