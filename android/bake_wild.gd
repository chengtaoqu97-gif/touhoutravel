extends SceneTree
## Run from desktop Godot before export. Pack the same surfaces and materials.
const Models = preload("res://scripts/wild/wild_models.gd")
const LocalModels = preload("res://scripts/wild/regional_models.gd")
const Catalog = preload("res://scripts/wild/regional_catalog.gd")
const Loot = preload("res://scripts/wild/wild_loot.gd")
const DEST := "res://android_meshes"

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	Models.fairy()
	Models.sunflower_fairy()
	Models.phantom()
	Models.kedama()
	for index in Catalog.KEYS.size():
		LocalModels.make(index)
	Models.tile()
	for k in range(Loot.Kind.DEW, Loot.Kind.ECTOPLASM + 1):
		Models.drop(k)
	Models.pillar()
	Models.mote()
	for key in Models._cache:
		var mesh := Models._cache[key] as ArrayMesh
		if mesh == null:
			continue
		var path := DEST.path_join(str(key) + ".res")
		print(key, " ", mesh.surface_get_array_len(0))
		if ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS) != OK:
			push_error(path)
			quit(1)
			return
	quit()
