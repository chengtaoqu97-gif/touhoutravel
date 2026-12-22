extends Node
## One lit surface per authored material and finish, shared across meshes.
const PORTRAIT := preload("res://shaders/marisa_surface.gdshader")
const INK := preload("res://shaders/marisa_ink.gdshader")
# Keep in sync with the shader. Never classify skin or eyes by pixel colour.
enum Finish { PAINT, HAIR, SKIN, CLOTH, POLISH, BROOM, SKIRT, BRASS }

func _ready() -> void:
	paint_model(get_parent())

static func _finish(part: StringName, material_name: String) -> Finish:
	match material_name:
		"Gold Hair":
			# Eyebrows and irises use the same atlas as the locks.
			return Finish.HAIR if part == &"Hair" else Finish.PAINT
		"Face", "Skin":
			return Finish.SKIN
		"Original Cloth":
			if part == &"裙": return Finish.SKIRT
			if part == &"纽扣": return Finish.BRASS
			return Finish.POLISH if part == &"鞋" else Finish.CLOTH
		"Original Broom":
			return Finish.BROOM
	return Finish.PAINT

# The expression decals, lashes and irises lie over the face. Outlining
# those coplanar layers darkens the eyes and breaks the blink shape.
static func _stroke(part: StringName, surface: int, finish: Finish) -> float:
	if finish == Finish.BROOM or finish == Finish.PAINT or surface != 0:
		return 0.
	match part:
		&"脸", &"头": return .77
		&"Hair": return .69
		&"身", &"纽扣", &"束带": return .83
		&"帽", &"裙": return 1.1
	return 1.

static func paint_model(model: Node) -> void:
	var painted: Dictionary[String, ShaderMaterial] = {}
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		if part.mesh == null:
			continue
		for surface in part.mesh.get_surface_count():
			var source := part.get_active_material(surface) as StandardMaterial3D
			if source == null or source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or source.albedo_texture == null:
				continue
			var finish := _finish(part.name, source.resource_name)
			var stroke := _stroke(part.name, surface, finish)
			var under_brim := part.name == &"脸" or part.name == &"头"
			var key := "%d_%d_%.2f_%d" % [source.get_instance_id(), finish, stroke, int(under_brim)]
			if not painted.has(key):
				var material := ShaderMaterial.new()
				material.shader = PORTRAIT
				material.set_shader_parameter("paint", source.albedo_texture)
				material.set_shader_parameter("finish", finish)
				material.set_shader_parameter("under_brim", under_brim)
				if stroke > 0.:
					var line := ShaderMaterial.new()
					line.shader = INK
					line.set_shader_parameter("weight", stroke)
					line.set_shader_parameter("fine_strands", finish == Finish.HAIR)
					material.next_pass = line
				painted[key] = material
			part.set_surface_override_material(surface, painted[key])
