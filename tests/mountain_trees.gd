extends SceneTree
const Forest = preload("res://scripts/env/regional_forest.gd")
const Volumes = preload("res://scripts/env/tree_volumes.gd")
var failures := 0

func check(value: bool, label: String) -> void:
	if not value: failures += 1
	print("PASS " if value else "FAIL ",label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var w := load("res://world.tscn").instantiate() as Node3D
	w.audio_enabled=false
	root.add_child(w)
	w.set_process(false)
	var forest: Forest = w.regional
	var tested := [false,false]
	var matched := 0
	for iz in range(105,265):
		for ix in range(155,325):
			var p := forest.nearby_tree(Vector2i(ix,iz))
			if not p or p.origin.y<230. or tested[p.species]: continue
			var level_key := Vector3i(floori(ix/8.),floori(iz/8.),0)
			forest._clear_work()
			forest._scatter_row(level_key,iz%8)
			var buffer := forest.instance_data[p.species]
			for instance in forest.counts[p.species]:
				var off := instance*16
				var tile := Forest.WORLD_MIN+Vector2(level_key.x,level_key.y)*forest._size(0)
				var pos := Vector3(tile.x+buffer[off+3],buffer[off+7],tile.y+buffer[off+11])
				if pos.distance_to(p.origin)<.001: matched+=1
			var model: Transform3D = Transform3D(Basis(Vector3.UP,p.angle).scaled_local(p.scale3),p.origin)
			var foot := model*Vector3(-.014,.12,.009)
			var a := foot+Vector3.LEFT*2.8
			var b := foot+Vector3.RIGHT*2.8
			var contact := forest.tree_contact(a,b,.36)
			check(contact.w>0. and contact.w<.5,"trunk blocks a walking body for species %d"%p.species)
			var crown := model*forest.templates[p.species].crowns[0]
			var fast := forest.tree_contact(crown+Vector3.FORWARD*19.,crown+Vector3.BACK*19.,.4)
			check(fast.w<=1.,"fast flight hits the visible crown for species %d"%p.species)
			var body_start := a-Vector3.UP*.18
			w.pilot.mounted=true
			w.pilot.position=b-Vector3.UP*.18
			w.pilot.velocity=Vector3.RIGHT*60.
			w.limit_rider_motion(body_start)
			check(w.pilot.position.x<foot.x-.15,"actual mounted motion cannot pass through the trunk")
			w.pilot.mounted=false
			w.pilot.grounded=true
			w.pilot.position=b-Vector3.UP*.43
			w.limit_rider_motion(a-Vector3.UP*.43)
			check(w.pilot.position.x<foot.x-.15,"actual walking motion stops on the approach side")
			var high := p.origin+Vector3.UP*60.
			check(forest.tree_contact(high-Vector3.RIGHT*6.,high+Vector3.RIGHT*6.,.39).w>1.,"flight above the crown stays free")
			tested[p.species]=true
			if tested.all(func(ok: bool):return ok): break
		if tested.all(func(ok: bool):return ok): break
	check(matched==2,"both tested mountain tree transforms match the live render buffer")
	check(Volumes.ellipsoid(Vector3(.9,0,0),Vector3.RIGHT,Vector3.ZERO,Vector3.ONE).w>1.,"can move out of an overlapping volume")
	w.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures else 0)
