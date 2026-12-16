extends RefCounted
## Optional outline pass for the original Patchouli preview assets.
## Call Outline.enable(imported_character) and Outline.disable(imported_character).
const OUTLINE_SHADER: Shader = preload("patchouli_outline.gdshader")
const SNAPSHOT_KEY: StringName = &"_patchouli_outline_overrides"
const WIDTH_BY_PART := {
	&"Face": 0.00062,
	&"Silk": 0.00093,
	&"Satin": 0.00088,
	
}

static func enable(root: Node, strength: float = 1.0, ink: Color = Color(0.38, 0.25, 0.40, 1.0)) -> int:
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
			var base_copy := current.duplicate() as Material
			var pass_material := ShaderMaterial.new()
			pass_material.shader = OUTLINE_SHADER
			pass_material.set_shader_parameter(&"width_m", float(WIDTH_BY_PART[part_name]) * clampf(strength, 0.0, 2.0))
			pass_material.set_shader_parameter(&"ink_color", ink)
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

