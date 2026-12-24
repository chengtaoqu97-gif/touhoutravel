extends Node3D
## Touhou-style solid hitbox core + counter-rotating magic ring + graze perimeter shell.
const Field = preload("res://scripts/boss/ice_field.gd")
const RANGE_SHADER := preload("res://shaders/combat/graze_shell.gdshader")
const FOCUS_RING_SHADER := preload("res://shaders/combat/focus_core_ring.gdshader")
var _point := MeshInstance3D.new()
var _rim := MeshInstance3D.new()
var _outer_halo := MeshInstance3D.new()
var _outer_mat := ShaderMaterial.new()
var _range := MeshInstance3D.new()
var _shell := ShaderMaterial.new()
var _fade := 0.0
var _spin := 0.0
var _graze_flash := 0.0

func _ready() -> void:
	# Crisp Touhou-style solid white hitbox core matching exact collision radius (Field.HIT_RADIUS)
	var dot := SphereMesh.new()
	dot.radius = Field.HIT_RADIUS * 0.72
	dot.height = Field.HIT_RADIUS * 1.44
	dot.radial_segments = 14
	dot.rings = 8
	var white_core := StandardMaterial3D.new()
	white_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white_core.albedo_color = Color("#ffffff")
	white_core.no_depth_test = true
	white_core.render_priority = 15
	_point.mesh = dot
	_point.material_override = white_core
	_point.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_point)

	# Glowing crimson outer boundary marking the exact solid hit perimeter (Field.HIT_RADIUS)
	var halo := SphereMesh.new()
	halo.radius = Field.HIT_RADIUS
	halo.height = Field.HIT_RADIUS * 2.0
	halo.radial_segments = 16
	halo.rings = 8
	var crimson := StandardMaterial3D.new()
	crimson.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	crimson.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	crimson.albedo_color = Color(1.0, 0.20, 0.30, 0.86)
	crimson.no_depth_test = true
	crimson.render_priority = 14
	_rim.mesh = halo
	_rim.material_override = crimson
	_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rim)

	# Camera-facing counter-rotating Touhou starlight focus magic circle right around the hitbox core
	var ring_quad := QuadMesh.new()
	var span := Field.HIT_RADIUS * 6.4
	ring_quad.size = Vector2(span, span)
	_outer_mat.shader = FOCUS_RING_SHADER
	_outer_mat.render_priority = 13
	_outer_halo.mesh = ring_quad
	_outer_halo.material_override = _outer_mat
	_outer_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_outer_halo)

	var shell := SphereMesh.new()
	shell.radius = Field.GRAZE_RADIUS
	shell.height = Field.GRAZE_RADIUS * 2.0
	shell.radial_segments = 24
	shell.rings = 12
	_shell.shader = RANGE_SHADER
	_range.mesh = shell
	_range.material_override = _shell
	_range.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_range)
	hide()

func pulse_graze() -> void:
	_graze_flash = 1.0

func update_marker(camera: Camera3D, waist: Vector3, battle: bool, nearby: bool, dt: float, focus_weight := 0.0) -> void:
	visible = battle
	if not battle:
		_fade = 0.0
		_graze_flash = 0.0
		return
	_spin += dt * lerpf(2.8, 5.2, focus_weight)
	_graze_flash = move_toward(_graze_flash, 0.0, dt * 4.2)
	global_position = waist
	var in_view := camera == null or not camera.is_position_behind(waist)
	_point.visible = in_view
	_rim.visible = in_view
	_outer_halo.visible = in_view
	var pulse := 1.0 + (0.05 + 0.03 * focus_weight) * sin(_spin * 1.4)
	_rim.scale = Vector3.ONE * pulse
	if camera != null:
		# Face the focus magic circle directly toward the camera so the hitbox stays unmistakable from any 3D angle.
		var to_cam := (camera.global_position - waist).normalized()
		if not to_cam.is_zero_approx():
			var up_ref := Vector3.RIGHT if absf(to_cam.y) > 0.96 else Vector3.UP
			_outer_halo.basis = Basis.looking_at(-to_cam, up_ref)
	_outer_halo.scale = Vector3.ONE * lerpf(0.92, 1.18, focus_weight)
	_outer_mat.set_shader_parameter("spin", _spin)
	_outer_mat.set_shader_parameter("focus", focus_weight)
	_outer_mat.set_shader_parameter("graze_flash", _graze_flash)
	_outer_mat.set_shader_parameter("opacity", 1.0)

	var show_shell := nearby or focus_weight > 0.15 or _graze_flash > 0.02
	_fade = move_toward(_fade, 1.0 if show_shell else 0.0, dt * (10.0 if show_shell else 4.0))
	_range.visible = _fade > 0.001 or _graze_flash > 0.01
	if _range.visible:
		var inside := camera != null and camera.global_position.distance_squared_to(waist) < Field.GRAZE_RADIUS ** 2
		_shell.set_shader_parameter("inside", inside)
		_shell.set_shader_parameter("focus", focus_weight)
		_shell.set_shader_parameter("graze_flash", _graze_flash)
		_shell.set_shader_parameter("opacity", _fade)
