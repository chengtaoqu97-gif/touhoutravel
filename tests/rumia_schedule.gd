extends SceneTree
## Run with godot --headless --path godot --script ../tests/rumia_schedule.gd
var errors := 0

func verify(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: errors+=1

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var w: Node=load("res://world.tscn").instantiate()
	w.audio_enabled=false
	root.add_child(w)
	w.set_process(false)
	w._configure({"device":"mobile","low":true,"scene":"lake","audio":false})
	var b: Node=w.combat.rumia
	var model: Node3D=b.actor.figure
	verify(model.scene_file_path=="res://boss/rumia/moto_rumia.glb" and b.actor.rig.get_bone_count()==56 and b.actor.face.get_blend_shape_count()==4,
		"shipped model starts with the moto rig and four facial shapes")
	var shore: Vector3=b.routine.shore
	verify(b.can_talk() and b.actor.position.distance_to(shore)<.1,"day starts with Rumia at the south shore")
	w.pilot.snap(shore+Vector3(0,-1.25,2.2),shore)
	w._nearby()
	verify(w.selected.get("action")=="rumia_talk","shore conversation uses the normal interaction button")
	w._interact()
	verify(b.routine.speaking>0 and not b.active,"speaking to Rumia remains peaceful")
	w._configure({"device":"mobile","low":true,"scene":"forest","audio":false})
	w._command(["lighting",2])
	for i in 540:b.step(1./60.)
	var eye: Vector3=w.pilot.eye_anchor()
	var toward: Vector3=b.actor.position-eye
	var horizontal:=Vector2(toward.x,toward.z).length()
	var elevation:=rad_to_deg(atan2(toward.y,horizontal))
	print("Forest entrance: %.1f m forward, %.1f m up, %.1f degrees" % [horizontal,toward.y,elevation])
	verify(not b.active and b.callout.visible and horizontal>=39. and horizontal<=53. and elevation>17. and elevation<35.,"night arrival is visible above the entrance and outside aggro")
	verify(w._tree_hit(eye,b.actor.position,.10).w>1.,"forest entrance has an unobstructed sightline")
	var start: Vector3=b.actor.position
	for i in 540:
		b.step(1./30.)
		var off: Vector3=b.actor.position-b.home
		if absf(Vector2(off.x,off.z).length()-b.routine.ORBIT_RADIUS)>.01 or absf(off.y)>.66:
			verify(false,"idle patrol escaped bounds")
			break
	verify(b.actor.position.distance_to(start)<.035 and not b.active,"one closed patrol leaves spawn peaceful")
	w.pilot.snap(b.home+Vector3(500,0,0),b.home)
	b.step(6.)
	var far_off: Vector3=b.actor.position-b.home
	verify(absf(Vector2(far_off.x,far_off.z).length()-5.5)<.01,"distant culling preserves the orbit")
	w.pilot.snap(b.home+Vector3(0,0,22.),b.home)
	b.step(.02)
	verify(b.active,"approaching the forest lookout at night starts the fight")
	for phase in range(1,7):
		b.phase=phase
		b.step(.05)
		var off: Vector3=b.actor.position-b.home
		verify(absf(Vector2(off.x,off.z).length()-5.5)<.01,"combat phase %d stays on its circle" % phase)
	w.world_time=.1
	w.lighting_preview=-1
	b.step(.02)
	verify(b.active and not b.actor.visible and w.pack.dusk_drops==0 and not w.pack.rest_seconds.has("rumia"),"dawn defers departure until the encounter has ended, preserving phase-six invisibility")
	b.reset()
	w.world_time=27.
	for i in 540:b.step(1./60.)
	verify(b.can_talk() and b.actor.position.distance_to(shore)<.8 and not b.dome.visible,"Rumia returns to the lake and releases the ward")
	w.pack.begin_rest("rumia")
	w._configure({"device":"mobile","low":true,"scene":"lake","audio":false})
	verify(not b.can_talk() and not b.actor.visible,"resting Rumia stays absent")
	w._command(["revive","rumia"])
	verify(b.can_talk() and b.actor.visible,"daytime revival returns her to the shore")
	w.free()
	quit(errors)
