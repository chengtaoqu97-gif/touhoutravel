extends Node
## Genuine GL Compatibility Temporal Anti-Aliasing (TAA) controller.
## Combines 8-phase Halton(2, 3) sub-pixel frustum jitter on Camera3D with a
## GPU-only previous-frame SubViewport history buffer and un-jittered camera
## reprojection matrix (consumed by film_finish.gdshader with YCoCg 3x3
## variance clipping to eliminate ghosting). Zero warnings in GL Compatibility.

const HALTON_8: Array[Vector2] = [
	Vector2(0.500000, 0.333333),
	Vector2(0.250000, 0.666667),
	Vector2(0.750000, 0.111111),
	Vector2(0.125000, 0.444444),
	Vector2(0.625000, 0.777778),
	Vector2(0.375000, 0.222222),
	Vector2(0.875000, 0.555556),
	Vector2(0.062500, 0.888900),
]

var _history_vp: SubViewport
var _copy_rect: TextureRect
var _source_vp: Viewport
var _film: ShaderMaterial
var _camera: Camera3D

var _phase := 0
var _stable_frames := 0
var _active := false
var _last_size := Vector2i.ZERO
var _prev_view_proj := Projection.IDENTITY
var _prev_cam_origin := Vector3.ZERO
var _prev_cam_forward := Vector3.FORWARD
var _prev_jitter_uv := Vector2.ZERO
var _curr_jitter_uv := Vector2.ZERO
var _has_prev := false

func setup(source_viewport: Viewport, film_material: ShaderMaterial) -> void:
	_source_vp = source_viewport
	_film = film_material
	if _history_vp == null:
		_history_vp = SubViewport.new()
		_history_vp.name = "TAAHistory"
		_history_vp.disable_3d = true
		_history_vp.transparent_bg = false
		_history_vp.handle_input_locally = false
		_history_vp.gui_disable_input = true
		_history_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
		_history_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_copy_rect = TextureRect.new()
		_copy_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_copy_rect.stretch_mode = TextureRect.STRETCH_SCALE
		_copy_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_copy_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_history_vp.add_child(_copy_rect)
		add_child(_history_vp)
	if _source_vp != null and _copy_rect != null:
		_copy_rect.texture = _source_vp.get_texture()
	if _film != null and _history_vp != null:
		_film.set_shader_parameter(&"taa_history", _history_vp.get_texture())
		_film.set_shader_parameter(&"taa_enabled", false)
		_film.set_shader_parameter(&"taa_blend", 0.0)

func reset_history() -> void:
	_stable_frames = 0
	_has_prev = false
	if _film != null:
		_film.set_shader_parameter(&"taa_blend", 0.0)

func disable(cam: Camera3D = null) -> void:
	var target := cam if cam != null else _camera
	if is_instance_valid(target) and target.projection == Camera3D.PROJECTION_FRUSTUM:
		target.projection = Camera3D.PROJECTION_PERSPECTIVE
		target.frustum_offset = Vector2.ZERO
	_active = false
	_stable_frames = 0
	_has_prev = false
	if _history_vp != null:
		_history_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _film != null:
		_film.set_shader_parameter(&"taa_enabled", false)
		_film.set_shader_parameter(&"taa_blend", 0.0)
		_film.set_shader_parameter(&"taa_jitter_uv", Vector2.ZERO)

func _unjittered_view_proj(cam: Camera3D, aspect: float) -> Projection:
	var proj := Projection.create_perspective(cam.fov, maxf(aspect, 0.1), cam.near, cam.far)
	var view := Projection(cam.global_transform.affine_inverse())
	return proj * view

func step(cam: Camera3D, enabled: bool) -> void:
	if not enabled or not is_instance_valid(cam) or _source_vp == null or _film == null:
		if _active or (is_instance_valid(cam) and cam.projection == Camera3D.PROJECTION_FRUSTUM):
			disable(cam)
		return
	var tex := _source_vp.get_texture()
	if tex == null:
		disable(cam)
		return
	var sz := Vector2i(tex.get_size())
	if sz.x < 64 or sz.y < 64:
		disable(cam)
		return

	_camera = cam
	_active = true
	if _copy_rect.texture != tex:
		_copy_rect.texture = tex
	if _last_size != sz:
		_last_size = sz
		_history_vp.size = sz
		_stable_frames = 0
		_has_prev = false
	_history_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS

	var aspect := float(sz.x) / float(sz.y)
	var curr_vp := _unjittered_view_proj(cam, aspect)
	var origin := cam.global_position
	var forward := -cam.global_basis.z

	# Detect teleport / scene cut / large camera snap and cleanly flush history.
	var jump_dist := origin.distance_to(_prev_cam_origin) if _has_prev else 0.0
	var turn_dot := forward.dot(_prev_cam_forward) if _has_prev else 1.0
	if not _has_prev or jump_dist > 5.0 or turn_dot < 0.86:
		_stable_frames = 0
	else:
		_stable_frames = mini(_stable_frames + 1, 64)

	# Compute camera-motion reprojection matrix (maps current clip coords -> previous clip coords).
	var reproj := Projection.IDENTITY
	if _has_prev and _stable_frames >= 2:
		reproj = _prev_view_proj * curr_vp.inverse()

	# Adaptive feedback weight: strong temporal supersampling when calm, quick response when panning.
	var motion_metric := clampf(jump_dist * 0.45 + (1.0 - clampf(turn_dot, -1.0, 1.0)) * 28.0, 0.0, 1.0)
	var blend := 0.0
	if _stable_frames >= 2:
		var ramp := minf(1.0, float(_stable_frames - 1) / 4.0)
		blend = lerpf(0.80, 0.22, motion_metric) * ramp

	# Apply 8-phase Halton(2, 3) sub-pixel frustum jitter on Camera3D.
	# Amplitude 0.42 px pairs cleanly with MSAA 8x (sharp geometry + zero sub-pixel shimmer).
	_phase = (_phase + 1) % HALTON_8.size()
	var h := HALTON_8[_phase] - Vector2(0.5, 0.5)
	var jitter_px := h * 0.84
	_prev_jitter_uv = _curr_jitter_uv
	_curr_jitter_uv = Vector2(jitter_px.x / float(sz.x), jitter_px.y / float(sz.y))

	var frustum_h := 2.0 * cam.near * tan(deg_to_rad(cam.fov) * 0.5)
	var frustum_w := frustum_h * aspect
	var offset := Vector2(jitter_px.x * frustum_w / float(sz.x), -jitter_px.y * frustum_h / float(sz.y))
	cam.set_frustum(frustum_h, offset, cam.near, cam.far)

	_film.set_shader_parameter(&"taa_enabled", true)
	_film.set_shader_parameter(&"taa_blend", blend)
	_film.set_shader_parameter(&"taa_jitter_uv", _curr_jitter_uv)
	_film.set_shader_parameter(&"taa_reproj", reproj)

	_prev_view_proj = curr_vp
	_prev_cam_origin = origin
	_prev_cam_forward = forward
	_has_prev = true
