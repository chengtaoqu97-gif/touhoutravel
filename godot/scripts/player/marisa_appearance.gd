extends Node
## Each opaque authored material gets one shared, lit surface override.
const PORTRAIT := preload("res://shaders/marisa_surface.gdshader")

func _ready() -> void:
	var painted: Dictionary[String, ShaderMaterial] = {}
	for child in get_parent().find_children("*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		if part.mesh == null:
			continue
		for surface in part.mesh.get_surface_count():
			var source := part.get_active_material(surface) as StandardMaterial3D
			if source == null or source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or source.albedo_texture == null:
				continue
			# Eyebrows and irises reuse the hair atlas; only the hair mesh gets strand highlights.
			var hair := source.resource_name == "Gold Hair" and part.name == &"Hair"
			var key := "%d_%d" % [source.get_instance_id(),int(hair)]
			if not painted.has(key):
				var material := ShaderMaterial.new()
				material.shader = PORTRAIT
				material.set_shader_parameter("paint",source.albedo_texture)
				material.set_shader_parameter("golden",hair)
				painted[key] = material
			part.set_surface_override_material(surface,painted[key])
