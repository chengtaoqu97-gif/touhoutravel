extends RefCounted

const MeshUpload = preload("res://scripts/mobile/mesh_upload.gd")
## Survey the zero contour of the same height field as the rendered lake.
const Geography = preload("res://scripts/env/landscape.gd")

static func populate(parent: Node3D, geo: Geography, add_tree: Callable, willow: int) -> void:
	var stone := SurfaceTool.new()
	stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 50731
	var arms := [
		[Vector2.ZERO, Vector2(700,820), -.61, .39],
		[Vector2.ZERO, Vector2(700,820), 2.38, 3.36],
		[Vector2(-135,-1180), Vector2(550,690), -2.88, -2.17],
		[Vector2(-135,-1180), Vector2(550,690), -.99, -.31],
	]
	for arm: Array in arms:
		var center: Vector2 = arm[0]
		var radii: Vector2 = arm[1]
		var previous := PackedVector3Array()
		for i in 32:
			var t := float(i)/31.
			var angle := lerpf(arm[2],arm[3],t)
			var reach := radii * Vector2(cos(angle),sin(angle))
			var scale_low := .60
			var scale_high := 1.52
			if geo.height(center+reach*scale_low)>0.0 or geo.height(center+reach*scale_high)<0.0:
				previous.clear()
				continue
			for j in 12:
				var mid := (scale_low+scale_high)*.5
				if geo.height(center+reach*mid)<0.0: scale_low=mid
				else: scale_high=mid
			var outward := reach.normalized()
			var edge := center+reach*scale_high
			var foot := edge+outward*rng.randf_range(1.8,3.6)
			var lip := foot+outward*rng.randf_range(2.5,4.9)
			var back := lip+outward*rng.randf_range(9.,15.)
			var height := .35+sin(t*PI)*(.8+absf(sin(t*13.))*.9)*rng.randf_range(2.5,5.3)
			var base := geo.point(foot)-Vector3.UP*.45
			var rim := geo.point(lip)+Vector3.UP*height
			var ledge := base.lerp(rim,rng.randf_range(.36,.55))-Vector3(outward.x,0,outward.y)*.8
			var section := PackedVector3Array([base,ledge,rim,geo.point(back)-Vector3.UP*.16])
			if not previous.is_empty():
				for j in 3:
					var tint := [Color("#515b65"),Color("#61717b"),Color("#7b8276")][j] as Color
					tint=tint.darkened(rng.randf_range(.0,.10))
					_facet(stone,previous[j],section[j],section[j+1],tint)
					_facet(stone,previous[j],section[j+1],previous[j+1],tint.lightened(.02))
			if i%4 == 1:
				add_tree.call(geo.point(back+outward*4.),rng.randf_range(6.8,12.4),willow)
			previous=section
	var surface := MeshInstance3D.new()
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/lake_slate.gdshader")
	material.set_shader_parameter("mineral",preload("res://stream_stone.webp"))
	stone.index()
	surface.mesh=MeshUpload.commit(stone)
	surface.material_override=material
	surface.name="LakeRockShelves"
	parent.add_child(surface)

static func _facet(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
	var normal := (b-a).cross(c-a).normalized()
	if normal.y<0.: normal = -normal
	for p: Vector3 in [a,c,b]:
		st.set_normal(normal)
		st.set_color(tint)
		st.add_vertex(p)
