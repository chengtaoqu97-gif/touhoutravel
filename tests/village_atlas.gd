extends SceneTree
const Site = preload("res://scripts/env/village_site.gd")
const Collision = preload("res://scripts/env/village_collision.gd")
const Residents = preload("res://scripts/env/villagers.gd")
const Atlas = preload("res://scripts/ui/travel_atlas.gd")

var failed := false
func check(ok: bool, msg: String) -> void:
	if not ok:
		push_error(msg)
		failed = true

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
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
	for p in [Vector2(3.84,24.2),Vector2(-22.,6.),Vector2(-22.,8.2),Vector2(0.,1.95),Vector2(-25.65,4.8),Vector2(-8.5,3.35)]:
		check(not shape.contains(Vector3(p.x,.1,p.y)),"blocked "+str(p))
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
