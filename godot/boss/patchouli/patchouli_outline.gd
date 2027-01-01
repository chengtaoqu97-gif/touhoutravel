extends RefCounted
## Keep the eyes, chair and reading props free of silhouette passes.
## Call Outline.enable(imported_character) and Outline.disable(imported_character).
const OUTLINE_SHADER: Shader = preload("res://shaders/marisa_ink.gdshader")
const SNAPSHOT_KEY: StringName = &"_patchouli_outline_overrides"
const WIDTH_BY_PART := {
	&"Face": .58,
	&"Silk": .78,
	&"Satin": .74,
	&"Hair": .70,
}

static func enable(root: Node, strength: float = 1.0, ink: Color = Color(.048, .038, .068)) -> int:
	if not is_instance_valid(root):
		return 0
	var work: Array[Node] = [root]
	var applied: int = 0
	while not work.is_empty():
		var node: Node = work.pop_back()
		work.append_array(node.get_children())
		var part := node as MeshInstance3D
		if part == null or part.mesh == null or part.material_override != null:
			continue
		if part.has_meta(SNAPSHOT_KEY):
			continue
		var part_name := StringName(part.name.get_slice(".", 0))
		if not WIDTH_BY_PART.has(part_name):
			continue
		var ledger: Array[Dictionary] = []
		for surface in range(part.mesh.get_surface_count()):
			var current := part.get_active_material(surface)
			if current == null or not current is BaseMaterial3D or current.next_pass != null:
				continue
			var restore := part.get_surface_override_material(surface)
			var base_copy := current.duplicate() as BaseMaterial3D
			var pass_material := ShaderMaterial.new()
			pass_material.shader = OUTLINE_SHADER
			pass_material.set_shader_parameter(&"weight", float(WIDTH_BY_PART[part_name]) * clampf(strength, 0.0, 2.0))
			pass_material.set_shader_parameter(&"fine_strands", part_name == &"Hair")
			pass_material.set_shader_parameter(&"ink", ink)
			var has_tex := base_copy.albedo_texture != null
			pass_material.set_shader_parameter(&"has_paint", has_tex)
			pass_material.set_shader_parameter(&"tint", base_copy.albedo_color)
			if has_tex:
				pass_material.set_shader_parameter(&"paint", base_copy.albedo_texture)
			pass_material.set_shader_parameter(&"tint_mix", 0.84 if has_tex else 0.76)
			base_copy.next_pass = pass_material
			part.set_surface_override_material(surface, base_copy)
			ledger.append({"surface": surface, "previous": restore, "outline_copy": base_copy})
			applied += 1
		if not ledger.is_empty():
			part.set_meta(SNAPSHOT_KEY, ledger)
	return applied

static func disable(root: Node) -> int:
	if not is_instance_valid(root):
		return 0
	var work: Array[Node] = [root]
	var restored: int = 0
	while not work.is_empty():
		var node: Node = work.pop_back()
		work.append_array(node.get_children())
		var part := node as MeshInstance3D
		if part == null or part.mesh == null or not part.has_meta(SNAPSHOT_KEY):
			continue
		var ledger: Array = part.get_meta(SNAPSHOT_KEY, [])
		for data: Dictionary in ledger:
			var surface: int = data.surface
			if surface < part.mesh.get_surface_count() and part.get_surface_override_material(surface) == data.outline_copy:
				part.set_surface_override_material(surface, data.previous)
				restored += 1
		part.remove_meta(SNAPSHOT_KEY)
	return restored

