extends SceneTree
## Offline: export the shipping transforms, then run field.py, then call with "pack".
const ROOT := "res://architecture/sun/"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var dir := args[0]+"/"
	if args.has("pack"):
		for tag in ["horizon", "floret", "clusters"]:
			var bytes := FileAccess.get_file_as_bytes(dir+tag+".rgba")
			var width := 1024 if tag=="horizon" else 512
			var height := 844 if tag=="horizon" else (768 if tag=="floret" else 512)
			var img := Image.create_from_data(width,height,false,Image.FORMAT_RGBA8,bytes)
			if tag=="floret":
				img.fix_alpha_edges()
			img.generate_mipmaps()
			var result := ResourceSaver.save(ImageTexture.create_from_image(img),ROOT+tag+".res",ResourceSaver.FLAG_COMPRESS)
			if result!=OK:
				quit(1)
				return
	else:
		var floor_file := FileAccess.open(dir+"soil.f32",FileAccess.WRITE)
		floor_file.store_buffer(load(ROOT+"slope.res").get_data())
		for name in ["flowers","tree"]:
			var output := FileAccess.open(dir+name+".f32",FileAccess.WRITE)
			for data in load(ROOT+name+".res").get_meta("cells").values():
				var batch:PackedFloat32Array=data if name=="tree" else data[1]
				output.store_buffer(batch.to_byte_array())
	quit()
