extends SceneTree
var errors := 0
var w: Node
var c: Node
var android_effects := "--android-effects" in OS.get_cmdline_user_args()
func _initialize() -> void: call_deferred("run")
func check(condition: bool, message: String) -> void:
	print("PASS " if condition else "FAIL ", message)
	if not condition: errors += 1
func tick(time: float, step: float = 1.0/60.0) -> void:
	while time > 0.0000001:
		var dt := minf(time,step)
		w._process(dt)
		time -= dt
func run() -> void:
	w = load("res://world.tscn").instantiate()
	w.combat.art._android_profile = android_effects
	w.audio_enabled = false
	root.add_child(w)
	w.set_process(false)
	w._configure({"device":"mobile","low":true,"scene":"forest","audio":false})
	c = w.combat
	check(c.targets.size()==10 and c.power==4.0,"five forest and five lakeside targets, full initial power")
	var target: Node = c.targets[0]
	w.pilot.snap(w.pilot.position,target.global_position)
	w._update_pilot_camera()
	c.power = 1.25
	var count: int = c.pool.shots_fired
	w._command(["combat","press"])
	w._command(["combat","release"])
	tick(.36)
	check(c.pool.shots_fired-count==1 and target.hp<100 and c.power>1.25,"single low-power shot from tapped input travels and earns power on contact")
	c.power = 2.15
	count = c.pool.shots_fired
	w._command(["combat","press"])
	tick(1.0)
	w._command(["combat","release"])
	check(c.pool.shots_fired-count==24,"held attack fires eight three-projectile volleys in the first second")
	w._command(["combat","laser"])
	var old_power: float = c.power
	tick(4.999)
	check(c.mode=="laser" and absf(c.age-4.999)<.0001,"laser is still firing at 4.999 seconds")
	tick(.001)
	check(c.mode=="idle" and absf(c.laser_cd-7.0)<.0001,"laser ends at 5.000 seconds and enters seven-second cooldown")
	var kills := 0
	for dummy: Node in c.targets:
		if not dummy.active(): kills += 1
	check(kills>=1 and c.pool.pickups_spawned>=3*kills and c.pool.pickups_spawned<=5*kills,"three to five pooled red P drops per target killed")
	check(kills>=1 and is_equal_approx(Engine.time_scale,1.0),"defeating a target leaves the game at normal speed")
	check(c.pool.pickups_collected>0 and c.power>old_power,"12 m magnetic pickup restores power")
	w._command(["combat","laser"])
	check(c.mode=="idle","laser cooldown blocks restart")
	tick(7.0,.05)
	check(target.active() or target.respawn_left<1.5,"target respawn follows its twelve-second clock")
	w._command(["combat","laser"])
	tick(.3)
	w._command(["combat","laser"])
	check(c.mode=="idle" and c.laser_cd==7.0,"laser can be cancelled")
	# A clear sky cast isolates exact energy accounting and recoil from target rewards.
	w._set_mount(true)
	var high: Vector3 = w.pilot.position+Vector3.UP*45.0
	w.pilot.snap(high,high+Vector3.FORWARD*100.)
	w._update_pilot_camera()
	c.power=4.
	var start: Vector3=w.pilot.position
	for i in 4:
		w._command(["combat","spark"])
		check(c.mode=="charge" and absf(c.power-(3.0-i))<.0001,"Spark charge consumes exactly one P")
		tick(.799,.017)
		check(c.mode=="charge","charge persists to 0.799 seconds")
		tick(.001)
		check(c.mode=="spark" and c.age<.0001,"Spark begins at 0.800 s")
		tick(1.6,.04)
		if i==0:
			var beam_visible: bool = c.art._android_column.is_visible_in_tree() if android_effects else c.art._column.is_visible_in_tree()
			check(c.fov_kick==8.0 and w.cam.fov>76.5 and c._field_live and beam_visible,"beam, field, camera kick and real rider pose active")
			if android_effects:
				check(not c.art._column.visible and c.art._light == null and c.art._waves == null,"Android Spark uses one column without a dynamic light or separate rings")
			check(c.muzzle.origin.distance_to(w.pilot.rider_visual.combat_palm()) < .24,"beam anchored to moving hand")
		tick(1.6,.04)
		check(c.mode=="idle" and c.spark_cd<.00001 and not c._field_live,"3.2 s burst ends cleanly and four-second cast interval completes")
	check(w.pilot.position.distance_to(start)>10.0,"four aerial casts each impart several metres of recoil")
	w._command(["combat","spark"])
	check(c.mode=="idle" and c.power<.00001,"fifth cast blocked at zero P")
	tick(7.5,.1)
	check(absf(c.power-.20)<.003 and not c.art.visible,"peaceful regeneration 0.08 P/s and Hakkero fades")
	w._configure({"device":"desktop","scene":"lake","low":false,"audio":false})
	check(c.power==4.0 and c.pool.pickup_count==0 and c.targets[0].hp==100,"re-entry resets combat cleanly")
	var water: Dictionary=c.terrain.solid_hit(Vector3(0,10,0),Vector3(0,-10,0))
	check(not water.is_empty() and water.water and absf(water.position.y)<.04,"lake hit returns waterline for splash")
	w._command(["combat","laser"])
	tick(.1)
	w._command(["pause",true])
	check(not c.held and c.mode=="idle" and not c._field_live,"pause clears casts, hold and environment field")
	w.queue_free()
	await process_frame
	await process_frame
	print("Combat failures ",errors)
	quit(1 if errors else 0)
