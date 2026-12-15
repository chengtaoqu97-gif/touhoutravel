extends ColorRect
## Full-viewport animated title art. The game can disable motion without changing its pause state.
const SKY := preload("res://shaders/touhou-title-sunrise.gdshader")

var _sky := ShaderMaterial.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sky.shader = SKY
	material = _sky
	resized.connect(_sync_viewport)
	_sync_viewport()

func _sync_viewport() -> void:
	_sky.set_shader_parameter("aspect_ratio", size.x / maxf(1.0, size.y))

func set_reduced_motion(enabled: bool) -> void:
	_sky.set_shader_parameter("motion", 0.0 if enabled else 1.0)
