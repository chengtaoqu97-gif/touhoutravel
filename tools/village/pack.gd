extends SceneTree
const ROOT := "res://architecture/village/"
var src_dir := OS.get_cmdline_user_args()[0].simplify_path() + "/"
func read_mesh(name: String, foliage := false) -> ArrayMesh:
	var file := FileAccess.open(src_dir+name+".bin",FileAccess.READ)
	var n := file.get_32()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = file.get_buffer(12*n).to_vector3_array()
	if foliage:
		arr[Mesh.ARRAY_TEX_UV] = file.get_buffer(8*n).to_vector2_array()
		var normals := PackedVector3Array()
		normals.resize(n)
		normals.fill(Vector3.UP)
		arr[Mesh.ARRAY_NORMAL] = normals
	else:
		arr[Mesh.ARRAY_NORMAL] = file.get_buffer(12*n).to_vector3_array()
	var colors := file.get_buffer(16*n).to_color_array()
	if not foliage:
		for i in n:
			colors[i].a /= 32.
	arr[Mesh.ARRAY_COLOR] = colors
	arr[Mesh.ARRAY_INDEX] = file.get_buffer(file.get_length()-file.get_position()).to_int32_array()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	return mesh

func save_mesh(mesh: ArrayMesh, name: String) -> void:
	var status := ResourceSaver.save(mesh,ROOT+name+".res",ResourceSaver.FLAG_COMPRESS)
	assert(status==OK)

func _initialize():
	var craft_dir := ProjectSettings.globalize_path(ROOT + "craft")
	DirAccess.make_dir_recursive_absolute(craft_dir)
	var dir := DirAccess.open(craft_dir)
	if dir:
		for f in dir.get_files():
			if f.begins_with("block") and f.ends_with(".res"):
				dir.remove(f)
	var extents := PackedVector3Array()
	var count := FileAccess.get_file_as_string(src_dir+"carvings.txt").to_int()
	for j in count:
		var mesh := read_mesh("carving%d"%j)
		var aabb := mesh.get_aabb()
		extents.append(Vector3(aabb.get_center().x, aabb.size.length()*.5, aabb.get_center().z))
		save_mesh(mesh,"craft/block%02d"%j)
	save_mesh(read_mesh("willows",true),"willows")
	for tier in 3:
		var mesh := read_mesh("canal%d"%tier)
		if tier==2:
			mesh.set_meta("craft_extents",extents)
		save_mesh(mesh,"canal%d"%tier)
	if "--canal-only" in OS.get_cmdline_user_args():
		quit()
		return
	# Keep just the outer market, gate, river bridge and izakaya from v0.48.
	for suffix in ["","_far"]:
		var file := "human_village%s.scn"%suffix
		var src := load(src_dir+file).instantiate() as Node3D
		var node: MeshInstance3D = src.find_children("*","MeshInstance3D",true,false)[0]
		var mesh := ArrayMesh.new()
		for i in node.mesh.get_surface_count():
			var a := node.mesh.surface_get_arrays(i)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var keep := PackedInt32Array()
			var used := {}
			for j in range(0,idx.size(),3):
				var p := (v[idx[j]]+v[idx[j+1]]+v[idx[j+2]])/3.
				if not keep_outer(p):
					continue
				for k in 3:
					var ix := idx[j+k]
					if not used.has(ix): used[ix] = used.size()
					keep.append(used[ix])
			if keep.size()==0:continue
			for j in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR]:
				if a[j]==null:continue
				var prev = a[j]
				var values = prev.slice(0,used.size())
				for key in used:values[used[key]]=prev[key]
				a[j]=values
			a[Mesh.ARRAY_INDEX]=keep
			a[Mesh.ARRAY_TANGENT]=null
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
			mesh.surface_set_material(mesh.get_surface_count()-1,node.mesh.surface_get_material(i))
		node.mesh=mesh
		var packed := PackedScene.new()
		packed.pack(src)
		assert(ResourceSaver.save(packed,ROOT+file,ResourceSaver.FLAG_COMPRESS)==OK)
		src.free()
	quit()

func keep_outer(p: Vector3) -> bool:
	if p.x >= 117. or p.z >= 95. or (p.z > 59. and p.z < 86.):
		return true
	if absf(p.x) > 80. and (absf(p.z) < 6. or absf(absf(p.z) - 26.) < 9. or (p.z < -44. and p.x > 96.)):
		return true
	return absf(absf(p.x) - 58.) < 9. and p.z < -65. and p.z > -82.
