extends SceneTree
const Geo=preload("res://scripts/env/landscape.gd")
const Site=Geo.Moon
const Precinct=preload("res://scripts/env/moon_precinct.gd")
const Circles=preload("res://scripts/env/teleport_shrines.gd")
var geo:=Geo.new()
var errors:=0

func check(ok:bool,label:String) -> void:
	if not ok:
		errors+=1
		push_error(label)

func _initialize() -> void:verify.call_deferred()

func _walk(site:Precinct,points:Array[Vector2],finish:float) -> void:
	var last:=points[0]
	var y:=0.
	var largest:=0.
	for end in points:
		var count:=maxi(1,ceili(last.distance_to(end)*10.))
		for i in count:
			var pt:=last.lerp(end,float(i+1)/count)
			var p:=site.to_global(Vector3(pt.x,y,pt.y))
			var h:=maxf(geo.height(Vector2(p.x,p.z)),site.walk_height(p))-site.position.y
			largest=maxf(largest,absf(h-y))
			if site.blocks(p) or absf(h-y)>.341:
				check(false,"%s blocked or step at %s %.3f -> %.3f"%[site.name,pt,y,h])
				return
			y=h
		last=end
	check(absf(y-finish)<.1,"route ends at wrong height %.3f / %.3f"%[y,finish])
	print(site.name," final height ",y,", highest step ",largest)

func verify() -> void:
	var cam:=Camera3D.new()
	root.add_child(cam)
	var home:=Precinct.new()
	var temple:=Precinct.new()
	for scene:Precinct in [home,temple]:
		root.add_child(scene)
		scene.place(cam,scene==temple,true)
		scene.name=scene.code
		scene.refresh(Vector3(0,2,32),true)
		check(scene.visible_meshes.size()>3 and scene.living.size()>5,"empty foreground")
		scene.refresh(Vector3(3400,1500,0),true)
		check(scene.visible_meshes.is_empty() and scene.living.is_empty(),"cells retained out of range")
	home.refresh(Vector3(0,2,67),true)
	temple.refresh(Vector3(0,2,30),true)
	var opposite:=(Geo.VILLAGE-Vector2(-5370,-4960)).normalized()
	check(opposite.dot((Site.BAMBOO-Geo.VILLAGE).normalized())>.995,"bamboo should face away from the mountain")
	check(Site.TEMPLE.distance_to(Geo.VILLAGE)<700 and Site.TEMPLE.y<Geo.VILLAGE.y,"temple outside north gate")
	check(geo.area(Site.ESTATE)=="eientei" and geo.area(Site.BAMBOO)=="bamboo" and geo.area(Site.TEMPLE)=="myouren","location names")
	check(Circles.DEFINITIONS.size()==31 and Circles.DEFINITIONS[25].id=="village_bridge","circle IDs")
	for c:Dictionary in Circles.DEFINITIONS.slice(26):
		var p:=geo.point(c.xz)
		check(p.y>0 and not home.blocks(p) and not temple.blocks(p),"circle inside a solid "+c.id)
		print(c.name," ",p," ",geo.area(c.xz))
	check(home.blocks(home.to_global(Vector3(0,2,-4))),"estate wall")
	check(temple.contact(temple.to_global(Vector3(4,2,40)),temple.to_global(Vector3(4,2,30)),.29).w<1.,"gate side")
	check(temple.contact(temple.to_global(Vector3(0,2,40)),temple.to_global(Vector3(0,2,30)),.29).w>1.,"gate opening")
	_walk(home,[Vector2(-14,124),Vector2(-9,110),Vector2(1,92),Vector2(-4,75),Vector2(-7,62),Vector2(-4,51),Vector2(6,38),Vector2(11,27),Vector2(11,22),Vector2(11,2),Vector2(11,-5)],.6)
	_walk(temple,[Vector2(0,76),Vector2(0,30),Vector2(0,2)],1.8)
	_walk(temple,[Vector2(15.22,73),Vector2(15.22,45.55),Vector2(29,45.55),Vector2(37.6,45.55)],19.2)
	var previous:=geo.point(Site.outside(Vector2(Site.forest_x(124.),124.)))
	for i in range(125,1803):
		var at:=geo.point(Site.outside(Vector2(Site.forest_x(i),i)))
		check(at.y>.1 and absf(at.y-previous.y)<1.45,"bamboo approach impassable "+str(at))
		previous=at
	check(geo.trail.get_closest_point(Vector2(previous.x,previous.z)).distance_to(Vector2(previous.x,previous.z))<6.,"trail does not connect")
	for n in [cam,home,temple]:n.queue_free()
	await process_frame
	print("Moon site errors ",errors)
	quit(1 if errors else 0)
