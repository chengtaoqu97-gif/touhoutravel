extends RefCounted
## Godot 4.6.3 GLES release: avoid landing the last Color against a guard page.
## Both crash reports point to _surface_set_data, ARRAY_COLOR on the last vertex.
## Reserve tail room on the CPU only. No dummy geometry or extra GPU attributes.
static func bind_material(tool: SurfaceTool, material: Material) -> void:
	tool.set_material(material)
	tool.set_meta(&"upload_material", material)

static func commit(tool: SurfaceTool, target: ArrayMesh = null) -> ArrayMesh:
	if not OS.has_feature("android") and not "--native-ui" in OS.get_cmdline_user_args():
		return tool.commit(target)
	var arrays := tool.commit_to_arrays()
	if arrays[Mesh.ARRAY_COLOR] == null:
		return tool.commit(target)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var count := colors.size()
	if count == 0:
		return tool.commit(target)
	# CowData retains the capacity on a small shrink in 4.6.3.
	colors.resize(count + 2)
	colors.resize(count)
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := target if target != null else ArrayMesh.new()
	var surface := mesh.get_surface_count()
	mesh.add_surface_from_arrays(tool.get_primitive_type(), arrays)
	if tool.has_meta(&"upload_material") and mesh.get_surface_count() > surface:
		mesh.surface_set_material(surface, tool.get_meta(&"upload_material") as Material)
	return mesh
