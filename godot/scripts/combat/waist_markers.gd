extends Node3D

const Field = preload("res://scripts/boss/ice_field.gd")
const RANGE_SHADER := preload("res://shaders/combat/graze_shell.gdshader")
var _point := MeshInstance3D.new()
var _rim := MeshInstance3D.new()
var _range := MeshInstance3D.new()
var _shell := ShaderMaterial.new()
var _fade := 0.0
var _spin := 0.0

func _ready() -> void:
	# Crisp Touhou-style solid hitbox core matching exact collision radius (Field.HIT_RADIUS)
	var dot := SphereMesh.new()
	dot.radius = Field.HIT_RADIUS * 0.76
	dot.height = Field.HIT_RADIUS * 1.52
	dot.radial_segments = 14
	dot.rings = 8
	var white_core := StandardMaterial3D.new()
	white_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white_core.albedo_color = Color("#ffffff")
	white_core.no_depth_test = true
	white_core.render_priority = 14
	_point.mesh = dot
	_point.material_override = white_core
	_point.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_point)

	# Glowing crimson outer boundary ring marking the exact solid hit perimeter
	var halo := SphereMesh.new()
	halo.radius = Field.HIT_RADIUS
	halo.height = Field.HIT_RADIUS * 2.0
	halo.radial_segments = 16
	halo.rings = 8
	var crimson := StandardMaterial3D.new()
	crimson.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	crimson.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	crimson.albedo_color = Color(1.0, 0.22, 0.32, 0.78)
	crimson.no_depth_test = true
	crimson.render_priority = 13
	_rim.mesh = halo
	_rim.material_override = crimson
	_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rim)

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

func update_marker(camera: Camera3D, waist: Vector3, battle: bool, nearby: bool, dt: float) -> void:
	visible = battle
	if not battle:
		_fade = 0.0
		return
	_spin += dt * 4.5
	global_position = waist
	var in_view := not camera.is_position_behind(waist)
	_point.visible = in_view
	_rim.visible = in_view
	var pulse := 1.0 + 0.06 * sin(_spin)
	_rim.scale = Vector3.ONE * pulse
	_fade = move_toward(_fade, 1.0 if nearby else 0.0, dt * (10.0 if nearby else 4.0))
	_range.visible = _fade > .001
	if _range.visible:
		_shell.set_shader_parameter("inside", camera.global_position.distance_squared_to(waist) < Field.GRAZE_RADIUS ** 2)
	_shell.set_shader_parameter("opacity", _fade)
