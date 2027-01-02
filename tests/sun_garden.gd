extends SceneTree
const Geo=preload("res://scripts/env/landscape.gd")
const Garden=preload("res://scripts/env/sun_field.gd")
const Circles=preload("res://scripts/env/teleport_shrines.gd")
const Center=Geo.Moon.SUN
var geo:=Geo.new()
var errors:=0
var garden:=Garden.new()

func check(ok:bool,label:String) -> void:
	if not ok:
		errors+=1
		push_error(label)

func _initialize() -> void:verify.call_deferred()

func route(nodes:Array[Vector2]) -> void:
	var at:=nodes[0]
	var y:=geo.height(Center+at)
	for goal in nodes.slice(1):
		var n:=ceili(at.distance_to(goal)*8.)
		for i in n:
			var local:=at.lerp(goal,(i+1.)/n)
			var p:=geo.point(Center+local)
			p.y=maxf(p.y,garden.walk_height(p))
			if absf(y-p.y)>.33 or garden.blocks(p+Vector3.UP*.41):
				check(false,"Unexpected step / obstacle at %s %.3f -> %.3f"%[local,y,p.y])
				return
			y=p.y
		at=goal
	print("Walked ",nodes[0]," to ",at," end height ",y)

func check_sunlight() -> void:
	var probes:Texture2D=garden.soil.get_shader_parameter("sun_probes")
	check(probes.get_size()==Vector2(1024,844),"garden ray texture size")
	check(probes==garden.petals.get_shader_parameter("sun_probes"),"different garden probes")
	var cover:=probes.get_image()
	var crown:=cover.get_pixel(482,442) # centre of the stage roof
	check(crown.g>.37 and crown.b>.65,"missing roof in the visibility map")
	var trail:=cover.get_pixel(512,723) # south trail rune
	check(trail.g<.02 and trail.a<.1,"sunflower shadow over a cleared rune")
	for tag in ["floret","clusters"]:
		var mat:=garden.soil if tag=="clusters" else garden.petals
		var atlas:Texture2D=mat.get_shader_parameter(tag)
		check(atlas.get_image().has_mipmaps(),"missing mip chain "+tag)
	var budget:={"corolla":54,"bloom":18,"distant":8}
	for style in budget:
		var mesh:ArrayMesh=load(Garden.SUN_ROOT+style+".res")
		check(mesh.get_faces().size()/3<=budget[style],"flower budget "+style)
		check(mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]!=null,"missing flower UV "+style)

func verify() -> void:
	var camera:=Camera3D.new()
	root.add_child(camera)
	root.add_child(garden)
	garden.place_sun(camera,true)
	check_sunlight()
	for corner in [Vector2(-204,-180),Vector2(204,156),Vector2(0,-180),Vector2(204,0)]:
		var p:Vector2=Center+corner
		check(absf(geo.height(p)-geo.height(p.lerp(Center,.0005)))<.1,"terrain seam")
	var old:=Circles.DEFINITIONS
	check(old.size()==34 and old[30].id=="myouren_hall" and old[31].id=="sun_pass","legacy order")
	garden.refresh(Vector3(-12,2,6),true)
	check(garden.visible_meshes.has("strings") and garden.living.size()>10,"missing stage details or planting")
	var size_total:=0
	for data:Array in garden.cells.flowers.values():size_total+=data[1].size()/12
	print("Sunflowers ",size_total)
	check(size_total==194325,"empty or truncated flower tiles")
	for c:Dictionary in old.slice(31):
		var pos:=geo.point(c.xz)
		print(c.name," ",pos)
		check(geo.area(c.xz)=="sun" and not garden.blocks(pos+Vector3.UP*.2),"unsafe circle "+c.id)
		for i in 16:
			var p:Vector2=c.xz+Vector2.from_angle(i*TAU/16)*3.2
			check(absf(geo.height(p)-pos.y)<.125,"rune clips slope "+c.id)
	var trail:Array[Vector2]=[]
	for i in Geo.Moon.SUN_PATH.size():trail.append(Vector2(Geo.Moon.SUN_PATH[i],i*6-144))
	route(trail)
	route([Vector2(-12,9.3),Vector2(-12,-6.)])
	route([Vector2(-18.72,-1.9),Vector2(-18.72,-5.),Vector2(-12,-5.)])
	var a:=garden.global_position+Vector3(7.74,5.33,-24.3)
	check(garden.contact(a,a+Vector3.FORWARD*5.,.25).w>1.,"gate opening")
	a.x+=1.07
	check(garden.contact(a,a+Vector3.FORWARD*5.,.25).w<1.,"gate post")
	for i in 3:
		garden.refresh(Vector3(32,2,52),true)
		print("Mobile draw batches ",garden.living.size())
		check(garden.living.size()<250,"unbounded batches")
		garden.refresh(Vector3(0,0,-3000),true)
		check(garden.living.is_empty() and garden.stems.is_empty() and garden.cells.is_empty(),"plant batches retained")
		check(garden.visible_meshes.keys()==["highland"],"distant geometry retained")
		await process_frame
	garden.queue_free()
	camera.queue_free()
	await process_frame
	quit(1 if errors else 0)
