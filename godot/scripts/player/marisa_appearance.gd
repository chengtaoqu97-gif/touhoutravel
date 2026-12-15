extends Node
## One lit surface per authored material and finish, shared across meshes.
const PORTRAIT := preload("res://shaders/marisa_surface.gdshader")
# Keep in sync with the shader. Never classify skin or eyes by pixel colour.
enum Finish { PAINT, HAIR, SKIN, CLOTH, POLISH, BROOM }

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
			return Finish.POLISH if part == &"鞋" or part == &"纽扣" else Finish.CLOTH
		"Original Broom":
			return Finish.BROOM
	return Finish.PAINT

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
			var key := "%d_%d" % [source.get_instance_id(), finish]
			if not painted.has(key):
				var material := ShaderMaterial.new()
				material.shader = PORTRAIT
				material.set_shader_parameter("paint", source.albedo_texture)
				material.set_shader_parameter("finish", finish)
				painted[key] = material
			part.set_surface_override_material(surface, painted[key])
