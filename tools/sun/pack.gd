extends SceneTree
## Pack Garden of the Sun meshes and spatial planting batches.
const ROOT := "res://architecture/sun/"
var scratch := OS.get_cmdline_user_args()[0]+"/"

func store(mesh:Resource, file:String) -> void:
	var status := ResourceSaver.save(mesh,ROOT+file+".res",ResourceSaver.FLAG_COMPRESS)
	if status!=OK:
		push_error(file)
		quit(1)

func read_mesh(path:String) -> ArrayMesh:
	var file := FileAccess.open(path, FileAccess.READ)
	var count := file.get_32()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=file.get_buffer(count*12).to_vector3_array()
	arr[Mesh.ARRAY_NORMAL]=file.get_buffer(count*12).to_vector3_array()
	var tint := file.get_buffer(count*16).to_color_array()
	for i in count:
		tint[i].a /= 32.
	arr[Mesh.ARRAY_COLOR]=tint
	arr[Mesh.ARRAY_INDEX]=file.get_buffer(file.get_length()-file.get_position()).to_int32_array()
	assert(arr[Mesh.ARRAY_INDEX].size()%3==0)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	return mesh

func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT))
	for file in DirAccess.get_files_at(scratch):
		if file.ends_with(".bin"):
			store(read_mesh(scratch+file),file.get_basename())
	for type:String in ["flowers","tree","grass"]:
		var batches:Dictionary={}
		var input:=FileAccess.open(scratch+type+".dat",FileAccess.READ)
		while input.get_position()<input.get_length():
			var head:=input.get_buffer(16).to_int32_array()
			var key:=Vector2i(head[0],head[1])
			var buffer:=input.get_buffer(head[3]*48).to_float32_array()
			if type=="tree":
				batches[Vector3i(key.x,key.y,head[2])]=buffer
			else:
				batches[key]=[head[2],buffer]
		var resource:=Resource.new()
		resource.set_meta("cells",batches)
		store(resource,type)
	store(Image.create_from_data(409,337,false,Image.FORMAT_RF,FileAccess.get_file_as_bytes(scratch+"floor.f32")),"slope")
	quit()
