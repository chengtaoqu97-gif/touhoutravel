extends SceneTree
## Run after baking both surface precincts, before importing the new world.
const ROOT := "res://architecture/moon/"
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
	for code:String in ["06","08"]:
		var base:=scratch+code+"/"
		if "--plants" in OS.get_cmdline_user_args():
			var plant_dir:=base+"plants/"
			var manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(base+"groves.json"))
			var input:=FileAccess.open(base+"groves.dat",FileAccess.READ)
			var groves:=ArrayMesh.new()
			var batches:Dictionary={}
			for id:String in manifest:
				batches[id]=input.get_buffer(int(manifest[id])*48).to_float32_array()
			groves.set_meta("cells",batches)
			store(groves,code+"_groves")
			if not DirAccess.dir_exists_absolute(plant_dir): continue
			for file in DirAccess.get_files_at(plant_dir):
				if file.ends_with(".bin"):
					store(read_mesh(plant_dir+file),file.get_basename())
			continue
		var details:Dictionary={}
		var far:=read_mesh(base+"distant.bin")
		for file in DirAccess.get_files_at(base):
			if not file.ends_with(".bin") or file=="distant.bin": continue
			var id:=code+"_"+file.get_basename()
			var mesh:=read_mesh(base+file)
			store(mesh,id)
			if "detail" in file:
				details[id]=mesh.get_aabb()
		far.set_meta("details",details)
		far.set_meta("lamps",FileAccess.get_file_as_bytes(base+"lamps.f32").to_vector3_array())
		far.set_meta("stairs",FileAccess.get_file_as_bytes(base+"steps.f32").to_float32_array())
		store(far,code+"_distant")
		if code=="06":
			var image:=Image.create_from_data(361,389,false,Image.FORMAT_RF,FileAccess.get_file_as_bytes(base+"floor.f32"))
			store(image,"slope")
	quit()
