extends SceneTree
const Face = preload("res://scripts/player/marisa_face.gd")
const Budget = preload("res://scripts/env/visual_budget.gd")
const World = preload("res://scripts/world.gd")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		errors += 1

func run() -> void:
	var rider := preload("res://rider/marisa_rider.tscn").instantiate()
	root.add_child(rider)
	var face := Face.new()
	face.bind(rider)
	for name in Face.SHAPE_NAMES:
		check(face._shapes[name] >= 0, str(name))
	for i in Face.PHOTO_MOODS.size():
		face.pose_photo(i)
		check(face._closed_weight() <= 1., "photo closure")
	face.end_photo()
	for fps in [20,30,60,120]:
		face.set_manual_mood(Face.Mood.DEADPAN)
		face._elapsed = 4.
		for i in fps: face.tick(1./fps,0.,0.,0.,false)
		check(face._closed_weight() > .98 and face._weights[&"じと目"] < .01,"blink masks lids")
		face.tick(.25,0.,0.,0.,false)
		check(face._weights[&"じと目"] > .94, "expression restored")
	face.pose_photo(1)
	check(face._skin_mat.get_shader_parameter("close_eye_l") == 1. and face._skin_mat.get_shader_parameter("close_eye_r") == 0.,"wink")
	face.end_photo()
	face.set_manual_mood(Face.Mood.AUTO)
	face.trigger_hit()
	face.tick(.1,0.,0.,0.,false)
	check(face._weights[&"はうっ"] > .8,"hit response")
	check(Budget.samples(0,2073600,false,false,false)==Viewport.MSAA_8X,"desktop 1080p")
	check(Budget.samples(0,8294400,false,false,false)==Viewport.MSAA_2X,"desktop 4K")
	check(Budget.samples(0,2073600,true,false,false)==Viewport.MSAA_DISABLED,"mobile")
	for t in 3:
		var size := Vector2i(2400,1080)
		var scale := World.android_safe_scale(t,size,Budget.scale_for(t,size,true,false))
		check(roundi(scale*1080)==[900,800,720][t],"ultrawide tiers")
		check(Budget.scale_for(t,Vector2i(1280,720),false,false)==1.,"keep native 720p")
	rider.queue_free()
	await process_frame
	print("Clarity failures: ",errors)
	quit(errors)
