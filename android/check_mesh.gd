extends SceneTree
## godot --headless --path godot --script /absolute/path/android/check_mesh.gd -- --native-ui
const Upload := preload("res://scripts/mobile/mesh_upload.gd")

func _initialize() -> void:
	if not "--native-ui" in OS.get_cmdline_user_args():
		push_error("Pass -- --native-ui to exercise the Android upload path.")
		quit(1)
		return
	var combined := ArrayMesh.new()
	for count in [4517, 22992]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var material := StandardMaterial3D.new()
		Upload.bind_material(st, material)
		for i in count:
			st.set_color(Color(float(i % 254)/255.0, 0.7, 0.2))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(i % 23, i % 13, i % 7))
			st.add_index(i)
		if count % 3 == 2:
			st.add_index(0)
		var expected := st.commit()
		var index := combined.get_surface_count()
		Upload.commit(st, combined)
		if combined.get_surface_count() != index + 1 or combined.surface_get_material(index) != material or not matches(expected, combined, index):
			push_error("Mesh mismatch: %s" % count)
			quit(1)
			return
		print("Identical surface and material: ", count)
	quit()

func matches(a: ArrayMesh, b: ArrayMesh, index: int) -> bool:
	return var_to_bytes(a.surface_get_arrays(0)) == var_to_bytes(b.surface_get_arrays(index))
