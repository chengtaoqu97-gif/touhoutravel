extends SceneTree
const Site = preload("res://scripts/env/village_site.gd")
const Collision = preload("res://scripts/env/village_collision.gd")
const Residents = preload("res://scripts/env/villagers.gd")
const Atlas = preload("res://scripts/ui/travel_atlas.gd")

const Village = preload("res://scripts/env/human_village.gd")
var failed := false
func check(ok: bool, msg: String) -> void:
	if not ok:
		push_error(msg)
		failed = true

func _initialize() -> void:
	run.call_deferred()

func check_lighting() -> void:
	var field: Image = preload("res://architecture/village/street_light.png").get_image()
	check(field.get_size()==Vector2i(1024,1024) and field.has_mipmaps(),"street atlas resolution")
	# World-to-atlas scale is four texels/metre. A stripped alpha
	# channel would put a solid 15.9 m roof above the entire canal.
	var roof := field.get_pixel(512,492)
	var water := field.get_pixel(512,568)
	var gate := field.get_pixel(825,595)
	check(roof.a*15.9375>6. and roof.a*15.9375<9. and roof.b>.8,"bookshop roof")
	check(water.a*15.9375<.12 and water.g<.03,"canal under open sky")
	check(gate.a*15.9375>3.45 and gate.a*15.9375<4.25 and gate.g>.33,"gate and stone light")

func check_craft() -> void:
	var town := Village.new()
	var camera := Camera3D.new()
	root.add_child(camera)
	root.add_child(town)
	camera.position = Vector3(Site.ORIGIN.x+3.84,Site.DECK+2.,Site.ORIGIN.y+24.)
	if not town.place(camera,true):
		check(false,"village failed to load")
		return
	check(town._extents.size()>1,"missing detail bounds")
	for i in town._extents.size():
		var asset := "res://architecture/village/craft/block%02d.res"%i
		check(ResourceLoader.exists(asset),"missing facade "+asset)
		var bound: Vector3 = town._extents[i]
		check(bound.is_finite() and bound.y>0. and bound.y<35.,"invalid detail bounds "+asset)
	var count := town._waiting.size()
	check(count>0 and count<town._extents.size(),"detail culling")
	var prev := -INF
	while not town._waiting.is_empty():
		var center := town._extents[town._waiting.back()]
		var d := town.to_local(camera.position).distance_to(Vector3(center.x,3.,center.z))-center.y
		check(d>=prev-.001 and d<=town._craft_range,"unexpected detail order or distance")
		prev = d
		var before := town._facades.size()
		town._load_craft()
		check(town._facades.size()==before+1,"one detail cell per step")
	for block: MeshInstance3D in town._facades.values():
		check(block.mesh!=null and block.mesh.get_surface_count()==1,"detail surface")
	camera.position += Vector3(0,0,700)
	town._update_lod()
	check(town._facades.is_empty() and town._waiting.is_empty() and town._distant.visible,"unload after teleport")
	camera.position -= Vector3(0,0,700)
	town._update_lod()
	check(not town._distant.visible and town._waiting.size()==count,"restore on return")
	print("Visible facade cells at Willow Bridge ",count," / ",town._extents.size())
	town.free()
	camera.free()

func run() -> void:
	check_lighting()
	check_craft()
	var shape := Collision.new()
	shape.configure()
	var area := 4.*Site.HALF_WIDTH*Site.HALF_DEPTH-2.*Site.CUT*Site.CUT
	check(absf(area-46000.)<100.,"area")
	for j in Residents.LANES.size():
		var pair: Array = Residents.LANES[j]
		var n := ceili(pair[0].distance_to(pair[1])*5.)
		for i in n+1:
			var p: Vector2 = pair[0].lerp(pair[1],float(i)/n)
			var y := maxf(0.,shape.walk_height(Vector3(p.x+Site.ORIGIN.x,0.,p.y+Site.ORIGIN.y))-Site.DECK)
			if shape.contains(Vector3(p.x,y+.1,p.y)) or shape.contains(Vector3(p.x,y+1.,p.y)):
				check(false,"lane %d crosses obstacle %s"%[j,p])
				break
	for p in [
		Vector2(3.84,24.2),Vector2(-22.,6.),Vector2(-22.,8.2),Vector2(0.,1.95),Vector2(-25.65,4.8),Vector2(-8.5,3.35),
		Vector2(21.6,1.8),Vector2(12.7,27.1),Vector2(16.5,-17.0),Vector2(-11.5,-21.8),Vector2(77.2,20.8),Vector2(-111.7,23.6),
		Vector2(19.8,12.2),
	]:
		check(not shape.contains(Vector3(p.x,.1,p.y)),"blocked "+str(p))
	var deck_h := shape.walk_height(Vector3(Site.ORIGIN.x+19.8,0.,Site.ORIGIN.y+12.2))
	check(absf(deck_h-(Site.DECK+0.17))<0.02,"cooling deck walk height")
	var kappa_h := shape.walk_height(Vector3(Site.ORIGIN.x-111.7,0.,Site.ORIGIN.y+23.6))
	check(absf(kappa_h-Site.DECK)<0.05,"kappa warehouse terrace height")
	var atlas := Atlas.new()
	atlas.trail = PackedVector2Array([Vector2.ZERO,Vector2.ONE])
	root.add_child(atlas)
	await process_frame
	var anchor := atlas.size*.5+Vector2(12,18)
	var here := atlas.at(anchor)
	atlas.scale_at(3.,anchor,anchor)
	check(atlas.at(anchor).distance_to(here)<.005,"zoom drift")
	atlas._tap("人间之里")
	check(atlas.center==Site.ORIGIN,"village pin")
	for p: Vector2 in [Site.ORIGIN,Site.izakaya_world(),Site.bridge_center_world()]:
		check(atlas.at(atlas.project(p)).distance_to(p)<.01,"transform")
	atlas._tap("fit")
	check(Rect2(Vector2(-1,-1),atlas.size+Vector2(2,2)).has_point(atlas.project(Atlas.Geo.MIN_BOUND)),"fit")
	print("Area ",area," m2, routes ",Residents.LANES.size(),", facade lots ",Site.Blocks.HOUSES.size(),", hulls ",shape.pieces.size())
	quit(int(failed))
