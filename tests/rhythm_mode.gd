extends SceneTree
## World integration, audio transport, simultaneous touches and safe exit.
## Add -- --full-song for a real-time autoplay pass over the streamed Ogg.
const Mode = preload("res://scripts/rhythm/mode.gd")
const Hud = preload("res://scripts/rhythm/hud.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if ok: print("PASS ",label)
	else:
		printerr("FAIL ",label)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := load("res://world.tscn").instantiate() as Node3D
	root.add_child(world)
	var before: Dictionary = world.pack.snapshot().duplicate(true)
	world._command(["rhythm"])
	check(not world.rhythm and not world.paused,"no remote start in forest")
	var drum: Vector3 = world.shrine.to_global(world.shrine.DRUM)
	world.pilot.snap(drum+Vector3(0,-1.15,2.5), drum)
	world._nearby()
	check(world.selected.get("action")=="rhythm" and world.prompt=="神乐之夜","shrine drum interaction")
	var hero: Vector3 = world.pilot.position
	var time: float = world.world_time
	var look: Transform3D = world.cam.transform
	var fov: float = world.cam.fov
	var mounted: bool = world.pilot.mounted
	var terrain: Node = world.land
	world.dialogue_active = true
	world._command(["rhythm"])
	check(not world.rhythm,"no dialogue interruption")
	world.dialogue_active = false
	world._command(["interact",0])
	var mode: Mode = world.rhythm
	check(mode != null and world.paused and mode.stage.camera==world.cam and world.cam.current,"use current exploration camera")
	world._command(["rhythm"])
	check(mode==world.rhythm,"no duplicate mode")
	mode.action("song2")
	await create_timer(.24).timeout
	check(mode.music.playing and mode.music.get_playback_position()>=6.,"preview")
	check(not mode.music.stream.loop and Hud.Chart.SONGS[2].stream.loop,"local loop flags")
	mode.action("reroll")
	mode.action("start")
	await create_timer(.3).timeout
	var start: Vector3 = world.pilot.position
	check(world.land==terrain and world.pilot.mounted and world.geo.area(Vector2(start.x,start.z))=="lake","fly over original lake")
	mode._point(1,Vector2(300,220),true)
	mode._drag(1,Vector2(420,220))
	await create_timer(.17).timeout
	var d := mode.hud.duel
	check(d.beat>0. and d.player.x>0.,"audio clock and relative touch")
	check(world.pilot.position.distance_to(start)>1.,"pilot moves with song")
	check(world.cam.position.distance_to(world.pilot.position)<17.,"chase camera")
	d.charge = 100.
	mode._press(KEY_X)
	check(d.charge==0. and mode.finger==1,"cast without losing movement")
	world._command(["pause",true])
	world._command(["pause",false])
	var frozen := d.beat
	var stop: Vector3 = world.pilot.position
	await create_timer(.20).timeout
	check(world.pilot.position==stop and d.beat==frozen and mode.music.stream_paused and world.paused,"focus loss requires explicit resume")
	mode.back()
	await create_timer(.32).timeout
	check(d.beat>frozen and mode.finger==Mode.NO_POINTER,"resume with fresh input")
	var variant := d.chart.seed_id
	mode.action("start")
	check(mode.hud.duel.chart.seed_id==variant and mode.hud.duel.beat==0.,"retry same seed")
	if "--full-song" in OS.get_cmdline_user_args():
		await _play(mode)
	else:
		mode.music.seek(26.25)
		await create_timer(.90).timeout
	check(mode.hud.page==Hud.Page.RESULT,"one loop ends on results")
	mode.action("select")
	check(not mode.music.playing and mode.hud.duel==null,"return to selection")
	check(world.pack.snapshot()==before and world.pilot.position==hero and world.world_time==time,"world state isolated")
	mode.action("close")
	check(not world.paused and world.cam.current and not world.rhythm,"exploration restored")
	check(world.cam.transform.is_equal_approx(look) and is_equal_approx(world.cam.fov,fov) and world.pilot.mounted==mounted,"view and mount restored")
	await process_frame
	check(not is_instance_valid(mode),"mode freed")
	# Leave from a paused flight with a first-person broom already equipped.
	world.pilot.set_mounted(true)
	world.pilot.snap(hero,drum)
	world.pilot.first_person = true
	world._update_pilot_camera()
	var mask: int = world.cam.cull_mask
	var heading: float = world.pilot.yaw
	world._command(["rhythm"])
	world.rhythm.action("start")
	world.rhythm.pause()
	world.rhythm.action("close")
	check(world.pilot.position==hero and world.pilot.mounted and world.pilot.yaw==heading,"early exit restores rider")
	check(world.pilot.first_person and world.cam.cull_mask==mask,"first person restored")
	world.queue_free()
	await create_timer(.3).timeout
	quit(1 if failures else 0)

func _play(mode: Mode) -> void:
	var d := mode.hud.duel
	var until := Time.get_ticks_msec()+34000
	mode.finger = 2
	while mode.hud.page==Hud.Page.PLAY and Time.get_ticks_msec()<until:
		await process_frame
		mode.goal = d.opening(d.beat+.02)
		if d.next_note<d.chart.notes.size() and d.beat>=d.chart.notes[d.next_note]:
			mode.action("tap")
		if d.charge>=100.: mode.action("cast")
	check(d.cleared() and d.missed==0,"complete real-time song with no missed notes")
