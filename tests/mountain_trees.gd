extends SceneTree
const Forest = preload("res://scripts/env/regional_forest.gd")
const Volumes = preload("res://scripts/env/tree_volumes.gd")
class TestGrove extends Node3D:
	var land := Node3D.new()
	var nature := preload("res://scripts/env/nature.gd").new()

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
			var crown := model*Vector3(.16,.78,0.)
			var reach := model.basis.z*.16
			var fast := forest.tree_contact(crown-reach,crown+reach,.39)
			check(fast.w>1.,"fly through leaves away from the trunk for species %d"%p.species)
			w.pilot.mounted=true
			w.pilot.position=crown+reach
			w.limit_rider_motion(crown-reach)
			check(w.pilot.position.distance_to(crown+reach)<.001,"mounted flight crosses the upper canopy")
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
	var trace := preload("res://scripts/combat/combat_trace.gd").new()
	var mock := TestGrove.new()
	for kind in 7:
		mock.nature.add_tree(Vector3(kind*24.,0.,0.),10.,kind)
	trace.configure(mock)
	for kind in 7:
		var base:=Vector3(kind*24.,0.,0.)
		var side:=base+Vector3(2.3,6.,0.)
		check(trace.rider_contact(side-Vector3.BACK*4.,side+Vector3.BACK*4.,.39).w>1.,"open foliage for local species %d"%kind)
		check(trace.rider_contact(base+Vector3(-5.,.7,0.),base+Vector3(5.,.7,0.),.39).w<=1.,"solid trunk for local species %d"%kind)
	mock.nature.free()
	mock.land.free()
	mock.free()
	check(matched==2,"both tested mountain tree transforms match the live render buffer")
	check(Volumes.ellipsoid(Vector3(.9,0,0),Vector3.RIGHT,Vector3.ZERO,Vector3.ONE).w>1.,"can move out of an overlapping volume")
	w.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures else 0)
