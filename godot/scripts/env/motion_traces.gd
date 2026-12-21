extends MultiMeshInstance3D
## A single batch of world-space motes. The same cards become rising air
## bubbles below water and long, velocity-aligned wisps in fast flight.
const COUNT := 96
var paint := ShaderMaterial.new()

func _ready() -> void:
	name = "AirAndWater"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = 2
	paint.shader = preload("res://shaders/motion_traces.gdshader")
	var quad := QuadMesh.new()
	quad.material = paint
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = COUNT
	multimesh.custom_aabb = AABB(Vector3.ONE*-26.,Vector3.ONE*52.)
	var rng := RandomNumberGenerator.new()
	rng.seed = 370
	for i in COUNT:
		multimesh.set_instance_transform(i,Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	hide()

func advance(eye: Camera3D, speed: Vector3, diving: bool, flying: bool, tier: int) -> void:
	var weight := smoothstep(14.,95.,speed.length())
	visible = diving or (flying and weight>.01)
	if not visible: return
	global_position = eye.global_position
	multimesh.visible_instance_count = [96,68,40][tier]
	paint.set_shader_parameter("submerged",diving)
	paint.set_shader_parameter("travel",Vector4(speed.x,speed.y,speed.z,weight))
