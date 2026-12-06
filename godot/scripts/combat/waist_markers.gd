extends Node3D

const Field = preload("res://scripts/boss/ice_field.gd")
const RANGE_SHADER := preload("res://shaders/combat/graze_shell.gdshader")
var _point := MeshInstance3D.new()
var _range := MeshInstance3D.new()
var _shell := ShaderMaterial.new()
var _fade := 0.0

func _ready() -> void:
	var dot := SphereMesh.new()
	dot.radius = Field.HIT_RADIUS
	dot.height = Field.HIT_RADIUS * 2.0
	dot.radial_segments = 12
	dot.rings = 6
	var yellow := StandardMaterial3D.new()
	yellow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	yellow.albedo_color = Color("#ffd954")
	yellow.no_depth_test = true
	yellow.render_priority = 11
	_point.mesh = dot
	_point.material_override = yellow
	_point.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_point)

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
	global_position = waist
	_point.visible = not camera.is_position_behind(waist)
	_fade = move_toward(_fade, 1.0 if nearby else 0.0, dt * (10.0 if nearby else 4.0))
	_range.visible = _fade > .001
	if _range.visible:
		_shell.set_shader_parameter("inside", camera.global_position.distance_squared_to(waist) < Field.GRAZE_RADIUS ** 2)
	_shell.set_shader_parameter("opacity", _fade)
