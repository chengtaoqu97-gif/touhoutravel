extends RefCounted
## Keep the eyes, chair and reading props free of silhouette passes.
## Call Outline.enable(imported_character) and Outline.disable(imported_character).
const OUTLINE_SHADER: Shader = preload("res://shaders/marisa_ink.gdshader")
const CastMotion = preload("res://scripts/boss/cast_motion.gd")
const SNAPSHOT_KEY: StringName = &"_patchouli_outline_overrides"
const WIDTH_BY_PART := {
	&"Face": .58,
	&"Silk": .78,
	&"Satin": .74,
	&"Hair": .70,
}
const KIND_BY_PART := {
	&"Face": 0,  # SKIN_SSS
	&"Hair": 1,  # HAIR_NPR
	&"Silk": 2,  # CLOTH_NPR
	&"Satin": 2, # CLOTH_NPR
	&"Gold": 3,  # METAL_NPR
	&"Eyes": 4,  # DETAILS_NPR (no outline)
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
		if not KIND_BY_PART.has(part_name):
			continue
		var ledger: Array[Dictionary] = []
		var kind: int = int(KIND_BY_PART[part_name])
		var width: float = float(WIDTH_BY_PART.get(part_name, 0.0)) * clampf(strength, 0.0, 2.0)
		for surface in range(part.mesh.get_surface_count()):
			var current := part.get_active_material(surface)
			if current == null or not current is BaseMaterial3D or current.next_pass != null:
				continue
			var restore := part.get_surface_override_material(surface)
			var upgraded := CastMotion.make_cast_material(current as BaseMaterial3D, kind, width, part_name == &"Hair", false, ink)
			part.set_surface_override_material(surface, upgraded)
			ledger.append({"surface": surface, "previous": restore, "outline_copy": upgraded})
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

