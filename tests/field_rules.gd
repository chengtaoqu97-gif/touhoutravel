extends SceneTree
## Godot 4.6.3 --headless --path godot --script ../tests/field_rules.gd
const Meadow = preload("res://scripts/env/meadow_state.gd")
const Grass = preload("res://scripts/env/flight_grass.gd")
const Clouds = preload("res://scripts/env/cloud_banks.gd")
const Pilot = preload("res://scripts/player/broom_flight.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var geo := Meadow.Geography.new()
	var pilot := Pilot.new()
	stage.add_child(pilot)
	var rider := preload("res://rider/marisa_rider.tscn").instantiate()
	pilot.equip_broom(Node3D.new())
	pilot.equip_rider(rider)
	var knee: float = rider.standing_knee_height()
	var grass := Grass.new()
	stage.add_child(grass)
	grass.setup(geo,true,knee)
	var key := Vector2i((geo.forest_entry/Grass.TILE).floor())
	var total := 0
	var roads := 0
	var tall := 0
	var flowers := 0
	for z in range(-1,2):
		for x in range(-1,2):
			var tile := key+Vector2i(x,z)
			var data := grass.layout(tile)
			flowers += data.flowers.size()
			total += data.grass.size()+data.flowers.size()
			for t: Transform3D in data.grass+data.flowers:
				var p := t.origin+data.origin
				if geo.road_clearance(Vector2(p.x,p.z))<4.349: roads+=1
			for t in data.grass:
				if absf(t.basis.y.y*grass.mesh.get_aabb().end.y-.014-knee)<.001: tall+=1
	check(total>0 and flowers*5==total and tall==flowers*2,"2:2:1 and knee height %.3f m, %d tufts" % [knee,total])
	check(roads==0,"no road roots")
	var sky := Clouds.new()
	stage.add_child(sky)
	sky.setup(true,24500.,599.)
	sky.roll(.119)
	sky.advance(599.9,20.)
	check(sky.batches[0].visible_instance_count==0,"clear sky")
	sky.roll(.8)
	sky.advance(599.95,20.)
	check(sky.batches.size()==4 and sky.batches[0].visible_instance_count>0,"four clouds")
	sky.advance(.1,.15)
	check(sky.cover!=.8,"day wrap rolls density")
	var rules := Meadow.new()
	rules.bind(stage,geo,grass.material,ShaderMaterial.new(),true)
	var cell := Vector2i((geo.forest_entry+Vector2(7,0)).floor())
	var at := geo.point(Vector2(cell)+Vector2(.5,.5))
	var above := at+Vector3.UP*2.
	for i in 49:
		rules.advance(.1,at,0.)
		rules.beam(above,at,false,.1)
	check(rules.cells[cell].fire==0.,"4.9s does not ignite")
	rules.beam(above+Vector3.RIGHT*7.,at+Vector3.RIGHT*7.,false,.1)
	check(rules.cells[cell].heat==0.,"moving off breaks continuity")
	for i in 300:
		rules.advance(1./60.,at,0.)
		rules.beam(above,at,false,1./60.)
	rules.stop_laser()
	check(rules.cells[cell].fire==10.,"5s continuous exposure")
	rules.advance(2.51,at,0.)
	check(rules.cells.size()>1,"spread to adjacent cells")
	rules.advance(7.50,at,0.)
	check(rules.cells[cell].fire==0. and rules.cells[cell].scar>599.,"10s burn then char")
	rules.advance(600.,at,0.)
	check(not rules.cells.has(cell),"one day char recovery")
	rules.beam(above,at,true,.01)
	rules.advance(.01,at,0.)
	check(rules.field.get_pixelv(cell-rules.corner).b==1.,"spark clears instantly")
	rules.advance(580.,at+Vector3.LEFT*300.,0.)
	rules.advance(1.,at,0.)
	var regrow := rules.field.get_pixelv(cell-rules.corner).b
	check(regrow>0. and regrow<1.,"regrowth after streaming back")
	rules.advance(19.,at,0.)
	check(not rules.cells.has(cell),"one day bare soil recovery")
	pilot.set_mounted(true)
	pilot.side_saddle=true
	for i in 120: pilot.step(1./60.,Vector2.UP,0.,1,true,1.,1.)
	check(absf(pilot.velocity.length()-21.2)<.02 and pilot.boost_weight==0. and rider.side_weight==1.,"40% cruise with boost blocked")
	pilot.set_mounted(false)
	check(not pilot.side_saddle and rider.side_weight==0.,"dismount reset")
	stage.queue_free()
	await process_frame
	quit(failures)
