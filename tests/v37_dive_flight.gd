extends SceneTree
## Run normally and with -- --native-ui for both input paths.
var errors := 0
var w
var p

func _initialize() -> void:
	run.call_deferred()

func verify(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		printerr("FAIL ",message)
	else:
		print("PASS ",message)

func move(frames: int) -> void:
	for i in frames:
		w.elapsed += .05
		w._move_player(.05)
	w._lighting()

func run() -> void:
	w = load("res://world.tscn").instantiate()
	w.audio_enabled = false
	root.add_child(w)
	if w._native_ui: await w.android_ready
	w.set_process(false)
	p = w.pilot
	w.paused = false
	w.overview = false
	w.cinematic = 0.
	w.mobile = true
	var budget := preload("res://scripts/env/visual_budget.gd")
	verify(budget.scale_for(0, Vector2i(3840,2160),false,false,true)==1., "desktop high allows native 4K")
	verify(budget.scale_for(0, Vector2i(3840,2160),true,false,true)<=.5, "mobile cap retained")
	var shore: Vector3 = w.geo.point(Vector2(-30.,800.))
	p.snap(shore,shore+Vector3(0.,1.38,-10.))
	w.touch_move = Vector2.UP
	move(96)
	verify(not p.swim.active and p.position.y<0. and p.grounded,"wade across zero height without walking on water")
	move(150)
	verify(p.swim.active and not p.grounded and w.breath_meter.visible,"walk from beach into deep water")
	verify(absf(p.velocity.length()-1.42)<.02 and p.swim.oxygen==30.,"surface swim slower than walking with full breath")
	if w._native_ui:
		verify(w.api.up_button.visible and w.api.down_button.visible and not w.api.jump_button.visible,"touch controls")
	w.touch_move=Vector2.ZERO
	w.touch_rise=-1.
	move(58)
	verify(p.swim.submerged and p.swim.oxygen<29. and w.cam.position.y<0.,"submersion and oxygen")
	print("Lakebed ",w._land_floor(p.position)," / ",p.position)
	verify(is_equal_approx(p.position.y,w._land_floor(p.position)) and p.swim.submerged, "stop at lakebed")
	w._toggle_mount()
	verify(not p.mounted and p.swim.active,"cannot summon underwater")
	var breath: float = p.swim.oxygen
	w.paused=true
	w._process(.5)
	w.paused=false
	verify(p.swim.oxygen==breath,"pause freezes oxygen")
	w._set_perspective(true)
	move(1)
	verify(w.lighting.submersion>0. and w.cam.position.y<0.,"first-person diving")
	w._set_perspective(false)
	p.swim.oxygen=.03
	move(3)
	verify(p.swim.recovering,"empty meter overrides diving")
	move(19)
	verify(not p.swim.submerged and p.swim.recovering,"forced ascent with recovery lock")
	w.touch_rise=0.
	move(130)
	verify(p.swim.oxygen==30. and not p.swim.recovering,"refill on surface")
	w.touch_move=Vector2.DOWN
	move(260)
	verify(not p.swim.active and p.grounded and not w.breath_meter.visible and p.position.y>0., "walk back onto shore")
	w.touch_move=Vector2.ZERO
	w._set_mount(true)
	p.snap(Vector3(-30.,1.,700.),Vector3(-30.,1.75,620.))
	w._toggle_mount()
	move(2)
	verify(p.swim.active and not p.mounted, "dismount over water")
	var old: float = w._lake_surface.surface_height(p.position)
	move(11)
	verify(absf(old-w._lake_surface.surface_height(p.position))>.0005,"travelling waves")
	w._toggle_mount()
	move(25)
	verify(p.mounted and not p.swim.active and not w.breath_meter.visible,"remount at surface")
	w.speed_mode=2
	p.snap(Vector3(0.,260.,400.),Vector3(0.,260.75,300.))
	w.touch_move=Vector2.UP
	move(30)
	var level: float=p.velocity.length()
	p.look(Vector2(.72,.63))
	move(4)
	verify(p.bank<-.12 and absf(p.view_pivot.rotation.y-p.yaw)>.02,"bank with course lag")
	move(39)
	var dive: float=p.velocity.length()
	p.look(Vector2(0.,-1.26))
	move(48)
	print("Speeds ",level," / ",dive," / ",p.velocity.length())
	verify(dive>level and level>p.velocity.length(),"dive gains airspeed, climb spends it")
	w.touch_move=Vector2.ZERO
	move(55)
	verify(p.velocity.length()<.08,"hands-off return to hover")
	p.side_saddle=true
	w.touch_move=Vector2.UP
	move(50)
	verify(p.velocity.length()<=21.21,"side saddle cap")
	w._set_mount(false)
	w.resume_pose={"location":[-30.,-17.,250.],"mounted":false}
	w._restore_position()
	move(1)
	verify(p.swim.active and not p.swim.submerged and p.swim.oxygen==30.,"saved deep location reloads safely at surface")
	w.respawn_at_last_circle()
	move(1)
	verify(not p.swim.active and not w.breath_meter.visible and not w.lighting.water_rays.visible,"respawn clears water state")
	w.queue_free()
	await process_frame
	await process_frame
	print("TOTAL_ERRORS=",errors)
	quit(1 if errors else 0)
