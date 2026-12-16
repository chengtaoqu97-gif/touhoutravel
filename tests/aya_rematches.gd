extends SceneTree
## Godot 4.6.3 --headless --path godot --script ../tests/aya_rematches.gd
var failed := 0

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failed+=1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var w: Node = load("res://world.tscn").instantiate()
	root.add_child(w)
	w.set_process(false)
	var story: Node = w.aya_story
	var fight: Node = story.fight
	var home: Vector3 = story.home
	var field: Node = fight.field
	w._set_mount(true)
	w.pack.mark_quest_flag("aya_defeated")
	w.pack.mark_quest_flag("aya_rewarded")
	w.pack.begin_rest("aya")
	w.pilot.snap(home,home+Vector3.FORWARD)
	story.step(.03,w.pilot.position,false)
	check(not story.visible and not story.can_rematch() and not fight.active,"resting Aya cannot rematch")
	w.pack.rest_seconds.erase("aya")
	story._patrol_rng.seed = 543929
	var total := 0.
	var bounded := true
	var previous: Vector3 = story.position
	for i in 680:
		story.step(.1,w.pilot.position,false)
		total+=previous.distance_to(story.position)
		previous=story.position
		var d: Vector3 = story.position-home
		bounded = bounded and Vector2(d.x,d.z).length()<=story.PATROL_RADIUS+.01
	check(total>60. and bounded and not fight.active and story.can_rematch(),"revived patrol moves throughout the ridge without surprise attacks")
	w.pilot.snap(home+Vector3.RIGHT*60.,home)
	story.begin_rematch(3)
	check(not fight.active,"distant challenge rejected")
	w.pilot.snap(story.position+Vector3.LEFT*7.,story.position)
	story.begin_rematch(1)
	check(fight.active and fight.hud_max_hp()==1680 and fight._density(14)==14,"first rematch tier preserves speed, density and HP")
	fight._end()
	w.pilot.snap(story.position+Vector3.LEFT*7.,story.position)
	story.begin_rematch(2)
	check(fight.active and fight.hud_max_hp()==3360 and fight._density(14)==21,"middle rematch tier scales health and volley")
	fight._end()
	w.low=true
	w.pilot.snap(story.position+Vector3.LEFT*7.,story.position)
	story.begin_rematch(3)
	check(fight.active and fight.hp==5040 and fight.hud_max_hp()==5040 and fight.rematch_difficulty==3,"top tier activates with exactly 3x health")
	var target: Vector3 = home+Vector3(-13.,4.,16.)
	w.pilot.snap(target, home)
	var peak := 0
	var at: Vector3 = w.combat.encounter.core()
	fight.prep = 0.
	fight._fan(home,at,7,.19,14.,1,0.)
	check(field.count==14,"ordinary seven-fan actually spawns fourteen")
	field.clear_enemy()
	fight._ring(home,at,16,.3,11.,3,0.)
	check(field.count==32,"special sixteen-ring actually spawns thirty-two")
	field.clear_enemy()
	for phase in range(1,7):
		var max_count := 0
		var ever_capped := false
		var cadence_first := -1.
		var second := -1.
		for _i in range(1200):
			var former: int = fight.cycle
			fight.immune = 1.
			fight.step(1./60.)
			ever_capped = ever_capped or field.count==field.budget
			max_count = maxi(max_count,field.count)
			if fight.cycle==1 and former==0: cadence_first=fight.age
			if fight.cycle==2 and former==1: second=fight.age
		peak=maxi(peak,max_count)
		check(fight.active and max_count>0 and not ever_capped,"phase %d survives mobile density budget (peak=%d, cap=%d)" % [phase,max_count,field.budget])
		if phase==2: check(fight.twisters.size()==8,"wind columns actually double")
		if phase==3: check(fight.lanes.size()==6,"crow paths actually double")
		if phase==4 and not fight.actor.visible:
			while not fight.actor.visible: fight.step(1./60.)
		if phase==4: check(absf(second-cadence_first-3.36*.75)<.025,"vanish cooldown shortened")
		if phase==5:
			check(fight.photo_centers.size()==2,"camera telegraphs two distinct photo frames")
			check(absf(second-cadence_first-3.65*.75)<.025,"camera cooldown shortened")
		if phase==6: check(fight._row_size()==2*clampi(ceili(fight.start.distance_to(fight.finish)/1.28),3,58) and is_equal_approx(fight._dash_cycle(),fight.CYCLE*.75) and fight._wake_warning()>=.30,"dash wake count doubles with safely shorter cycle")
		fight.damage(99999)
		check(fight.hp==840*(6-phase),"top tier phase health boundary stays exactly 840")
	check(not fight.active and fight.rematch_difficulty==0 and not story.can_rematch(),"win returns Aya to rest and clears difficulty")
	check(w.pack.feather_drops==0 and w.pack.camera_drop==Vector3.ZERO and not w.dialogue_active,"rematch does not repeat first rewards or story epilogue")
	print("Top ridge mobile budget peak: ",peak)
	w.queue_free()
	for _frame in 5: await process_frame
	quit(failed)
