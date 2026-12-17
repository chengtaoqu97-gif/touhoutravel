extends SceneTree
## Offline only. Rebuild with Godot 4.6.3:
## godot --headless --path godot --script ../tools/hakurei_needles.gd
func _initialize() -> void:
	var image := _spray_mask()
	var status := ResourceSaver.save(image, "res://architecture/hakurei/cedar_needles.res", ResourceSaver.FLAG_COMPRESS)
	print("Hakurei needles: ", error_string(status))
	quit(status)


# An 8-bit, mipmapped occupancy field shared by every branch; authored
# procedurally from a central stem, branchlets and alternating needles.
# Keeps the silhouette legible at a distance without alpha blending.
func _spray_mask() -> Image:
	var pixels := PackedByteArray()
	pixels.resize(256*256)
	var local := RandomNumberGenerator.new()
	local.seed=34376
	for side: float in [-1.,1.]:
		for j in 21:
			var t := j/21.
			var x := 4.+t*226.+local.randf_range(-3.,3.)
			var length := (1.-t*t)*local.randf_range(59.,105.)+9.
			var tilt := local.randf_range(.43,.81)
			var end := Vector2(minf(246.,x+length*tilt),128.+length*side)
			var joint := Vector2(x,128.)
			for k in 16:
				var s := k/16.
				var a := joint.lerp(end,s)
				var reach := local.randf_range(9.,20.)*(1.-.62*s)
				for sign_x: float in [-1.,1.]:
					var b := a+Vector2(sign_x+.39,side*.77)*reach
					_needle(pixels,a,b,local.randi_range(110,232),1)
			_needle(pixels,joint,end,143,2)
	_needle(pixels,Vector2(0,128),Vector2(255,128),157,3)
	var im := Image.create_from_data(256,256,false,Image.FORMAT_R8,pixels)
	im.generate_mipmaps()
	return im


func _needle(pixels: PackedByteArray,start: Vector2,end: Vector2,ink: int,radius: int) -> void:
	var count := ceili(start.distance_to(end))
	for i in count:
		var p := Vector2i(start.lerp(end,float(i)/count))
		if p.x<radius or p.x>=256-radius or p.y<radius or p.y>=256-radius: continue
		for y in range(p.y-radius,p.y+radius+1):
			for x in range(p.x-radius,p.x+radius+1):
				pixels[y*256+x]=ink
