extends SceneTree
var w: Node3D
var failures := 0
func _initialize() -> void:
	call_deferred("run")
func expect(value: bool, title: String) -> void:
	if value:print("PASS ",title)
	else:
		failures+=1
		printerr("FAIL ",title)
func run() -> void:
	w=load("res://world.tscn").instantiate() as Node3D
	w.audio_enabled = false
	root.add_child(w)
	w.set_process(false)
	var pilot: Node3D = w.pilot
	var avatar:Node3D=pilot.rider_visual
	var rig:Skeleton3D=avatar.find_children("*","Skeleton3D",true,false)[0]
	var is_new_marisa := rig.find_bone("Swing_Skirt_00_1") >= 0
	if is_new_marisa:
		expect(rig.get_bone_count() >= 120 and rig.find_bone("Swing_Braid_1") >= 0 and rig.find_bone("DEF-spine.005") >= 0, "new Marisa humanoid + spring rig loads")
	else:
		expect(rig.get_bone_count()==310 and rig.find_bone("Cuff.L")>=298,"298 original joints and 12 weighted soft attachments load")
	expect(not ResourceLoader.exists("res://rider/sketch_rider.tscn"),"sketch rider removed")
	expect(is_instance_valid(pilot.broom_visual) and not pilot.broom_visual.visible and pilot.grounded,"on-ground start, authored broom hidden")
	var body:GeometryInstance3D=avatar.find_child("Body" if is_new_marisa else "身",true,false)
	var head:GeometryInstance3D=avatar.find_child("Head" if is_new_marisa else "脸",true,false)
	var shoes:GeometryInstance3D=avatar.find_child("Spring_05_skirt" if is_new_marisa else "鞋",true,false)
	expect(body!=null and shoes!=null and (body.layers&1)!=0 and (shoes.layers&1)!=0 and head.layers==8,"first-person visibility only hides head geometry")
	w._command(["camera",true])
	expect(pilot.first_person and not w.cam.get_cull_mask_value(4),"first person camera culls head layer")
	w._command(["camera",false])
	var at:Vector3=pilot.position
	w._command(["camera_distance",2.0])
	var near:float=w.cam.position.distance_to(pilot.eye_anchor())
	w._command(["camera_distance",6.0])
	expect(w.cam.position.distance_to(pilot.eye_anchor())>near+2.5 and pilot.position==at,"distance slider moves camera and leaves player in place")
	w._command(["camera_distance",4.35])

	w.mobile=true
	w._command(["touch",0.0,-1.0,0.0,0.0,0.0])
	for i in 40:w._process(.02)
	var walking:float=Vector2(pilot.velocity.x,pilot.velocity.z).length()
	var walking_leg:Quaternion=rig.get_bone_pose_rotation(rig.find_bone("DEF-thigh.L"))
	expect(walking>1.5 and walking<1.8 and pilot.position.distance_to(at)>1.0,"real ground walk at 1.7 m/s")
	w._command(["run",true])
	for i in 42:w._process(.02)
	var running:float=Vector2(pilot.velocity.x,pilot.velocity.z).length()
	var running_leg:Quaternion=rig.get_bone_pose_rotation(rig.find_bone("DEF-thigh.L"))
	expect(running>3.5 and running<3.8 and not running_leg.is_equal_approx(walking_leg),"3.65 m/s short-step run drives the original leg bones")
	w._command(["jump",0])
	w._process(.02)
	expect(not pilot.grounded and pilot.velocity.y>4.0,"ground jump lifts into air")
	var first_vertical:float=pilot.velocity.y
	w._command(["jump",0])
	w._process(.02)
	expect(pilot.velocity.y<first_vertical,"an airborne jump cannot restart velocity")
	var max_clearance:=0.0
	for i in 40:
		w._process(.02)
		max_clearance=maxf(max_clearance,pilot.position.y-w._camera_floor(pilot.position))
	expect(max_clearance>.5 and pilot.grounded and absf(pilot.position.y-w._camera_floor(pilot.position))<.01,"land safely after a visibly raised jump")

	var face:MeshInstance3D=head
	var blink_index:=face.find_blend_shape_by_name(&"まばたき")
	w.face._elapsed=0.0
	w.face.tick(4.70,0.0,0.0,0.0,false)
	expect(face.get_blend_shape_value(blink_index)<.04,"original eyelids remain open between blinks")
	w.face.tick(.30,0.0,0.0,0.0,false)
	expect(face.get_blend_shape_value(blink_index)>.98,"blink fully closes the original eyelids at 5 seconds")
	w.face.tick(.3,0.0,0.0,0.0,false)
	expect(face.get_blend_shape_value(blink_index)<.04,"eyelids reopen")
	w.face.tick(4.7,0.0,0.0,0.0,false)
	expect(face.get_blend_shape_value(blink_index)>.98,"blink repeats at 10 seconds")

	w._command(["touch",0.0,0.0,0.0,0.0,0.0])
	w._command(["mount",0])
	expect(pilot.mounted and pilot.is_summoning() and not pilot.broom_visual.visible,
		"interactive mount starts with the broom concealed")
	for i in 16:
		w._process(.02)
	expect(pilot.broom_visual.visible and pilot.summon_smile>.5 and pilot.is_summoning(),
		"broom materializes while Marisa smiles before sitting")
	for i in 38:
		w._process(.02)
	expect(not pilot.is_summoning() and pilot.launch_impact>.80 and pilot.velocity.y>1.0,
		"summon completes with a launch impulse")

	w._command(["speed",1])
	var pre_ascent: float = pilot.position.y
	w._command(["touch",.20,-.8,1.0,.07,.04])
	for i in 36:
		w._process(.02)
	expect(pilot.position.y > pre_ascent + 2.6, "broom ascends while turning")
	w._command(["mount",0])
	expect(pilot.mounted, "airborne dismount stays blocked")
	pilot.position.y = w._camera_floor(pilot.position) + .7
	w._command(["mount",0])
	expect(not pilot.mounted and pilot.grounded and not pilot.broom_visual.visible,
		"dismount restores grounded walking")

	w._configure({"device":"mobile","low":true,"scene":"lake","audio":false})
	w._set_mount(true)
	pilot.snap(Vector3(0.0,1.1,0.0), Vector3(0.0,1.85,-100.0))
	w._command(["touch",0.0,-1.0,0.0,0.0,0.0])
	for i in 45:
		w._process(.02)
	var cruise_speed: float = pilot.velocity.length()
	var contact: float = w.FlightAtmosphere.water_contact(w.geo,pilot.position)
	expect(contact>.5 and w.flight_spray.multimesh.visible_instance_count>0,
		"low cruise over actual lake generates wake contact and visible spray")
	w._command(["run",true])
	for i in 40:
		w._process(.02)
	expect(pilot.boost_weight>.85 and pilot.velocity.length()>cruise_speed * 1.18,
		"mobile boost changes both speed and expressive flight pose")
	pilot.look(Vector2(-.44,-.33))
	for i in 12:
		w._process(.02)
	expect(pilot.velocity.y>3.0 and absf(pilot.bank)>.017,
		"forward input climbs with pitch and banks with turning")
	expect(w.FlightAtmosphere.water_contact(w.geo,Vector3(0.0,8.0,0.0))==0.0,
		"water contact vanishes above the wake height")
	pilot.position.y=15.0
	w._command(["touch",0.0,0.0,0.0,0.0,0.0])
	for i in 35:
		w._process(.02)
	expect(w.flight_spray.multimesh.visible_instance_count==0,"water droplets clear after departure")
	w._set_mount(false)
	w._build("forest")
	var inventory: RefCounted = w.pack
	inventory.store_item(0);inventory.store_item(0);inventory.store_item(0)
	var pot:Dictionary=w.places.filter(func(p):return p.action=="hotpot")[0]
	var at_pot:Vector3=pot.pos+Vector3(0,-.6,1.5)
	pilot.snap(at_pot,pot.pos)
	w._command(["craft",6])
	expect(inventory.completed.hotpot and inventory.amounts[6]==1,"v5 camp crafting still works")
	var visit:Dictionary=w.places.filter(func(p):return p.action=="visit")[0]
	pilot.snap(visit.pos+Vector3(0,-.76,1.1),visit.pos)
	w._interact()
	expect(inventory.completed.visit,"Reimu visit still works")
	w.queue_free()
	await create_timer(.18).timeout
	print("ERROR COUNT ",failures)
	quit(1 if failures else 0)
