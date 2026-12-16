extends SceneTree
## Godot 4.6.3 --headless --path godot --script ../tests/character_schedule.gd
const World := preload("res://world.tscn")
const Schedule := preload("res://scripts/boss/character_schedule.gd")
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failed += 1

func tick(w: Node, count: int, dt := .1) -> void:
	for i in count:
		w.combat.rumia.step(dt)
		w.combat.encounter.step(dt)
		w.aya_story.step(dt,w.pilot.position,false)
		w.meiling_story.step(dt,w.pilot.position)

func run() -> void:
	for day in range(8):
		var due := day % 2 == 0
		check(Schedule.is_due("rumia",day,0.) == due and Schedule.is_due("rumia",day,449.99) == due and Schedule.is_due("rumia",day,450.) and Schedule.is_due("rumia",day,599.9),"day %d: alternating shore, nightly forest" % day)
		check(Schedule.is_due("cirno",day,0.) == due and Schedule.is_due("cirno",day,449.99) == due and not Schedule.is_due("cirno",day,450.),"day %d: lake alternates, no midnight Cirno" % day)
		check(not Schedule.is_due("aya",day,59.99) and Schedule.is_due("aya",day,60.) and Schedule.is_due("aya",day,359.99) and not Schedule.is_due("aya",day,360.),"day %d: Aya at mountain only in daylight" % day)
		check(Schedule.is_due("meiling",day,449.99) and not Schedule.is_due("meiling",day,450.) and Schedule.is_due("meiling",day,0.),"day %d: Meiling only off at midnight" % day)
		var always := true
		for t in [0., 60., 360., 450., 599.99]:
			always = always and Schedule.is_due("patchouli",day,t)
		check(always,"day %d: librarian always available" % day)
	var w: Node = World.instantiate()
	w.audio_enabled = false
	root.add_child(w)
	w.set_process(false)
	w.combat.auto_fire = false
	var b: Node = w.combat.encounter
	var r: Node = w.combat.rumia
	var a: Node = w.aya_story
	var m: Node = w.meiling_story
	w.pilot.set_mounted(false)
	w.pilot.snap(m.home + Vector3.BACK*4.,m.home)
	w.world_time = 150.
	w.world_day = 0
	for key in ["cirno","aya","meiling"]:
		w.pack.mark_quest_flag(key+"_defeated")
	w.pack.unlock_rainbow()
	tick(w,1)
	check(b.can_rematch() and a.can_rematch() and m.can_rematch() and r.can_talk(),"normal day: settled bosses stay neutral; Rumia awaits introduction")
	w.world_time = 359.99
	tick(w,1)
	var a0: Vector3 = a.position
	w.world_time = 360.
	tick(w,5)
	check(a.visible and a.position.distance_to(a0) > .5 and not a.can_rematch() and a.radar_entries(a.home).is_empty(),"Aya moves off without allowing stale rematch/radar")
	var midway: Vector3 = a.position
	m.begin_rematch(2)
	check(m.fight.active,"another boss retry can start during a distant shift")
	for i in 10: a.step(.16,w.pilot.position,true)
	check(a.position==midway and a.duty.travelling(),"migration holds during a different boss retry")
	m.fight.active=false
	w.paused = true
	w._process(.1)
	w.paused = false
	check(a.position == midway and w.world_time == 360.,"journey overlay pause freezes migration and clock")
	w.dialogue_active = true
	w._process(.1)
	w.dialogue_active = false
	check(a.position == midway and w.world_time == 360.,"dialogue freezes migration and clock")
	w.world_time = 151.
	tick(w,1)
	check(a.visible and a.position.distance_to(midway)<5.,"time preview reverses flight without a teleport")
	tick(w,8)
	check(a.can_rematch(),"reversed departure settles")
	w.world_time = 450.
	var b0: Vector3 = b.actor.position
	var m0: Vector3 = m.actor.position
	tick(w,7)
	check(b.actor.visible and b.actor.position.distance_to(b0) > 1. and not b.can_rematch(),"Cirno leaves over water before hiding")
	check(m.actor.visible and m.actor.position.distance_to(m0) > 1. and not m.can_rematch() and not m.can_talk(),"Meiling leaves the gate in full view")
	m.begin_rematch(2)
	b.begin_rematch(2)
	check(not m.fight.active and not b.active,"stale retry cannot resurrect a departing boss")
	tick(w,46)
	check(not m.actor.visible and not b.actor.visible and not a.visible,"midnight departures end with no stranded actor")
	check(b.actor.position.distance_to(b0)>42. and m.actor.position.distance_to(m0)>34. and a.position.distance_to(a0)>54.,"all three travelled well outside the contact area")
	check(r.actor.visible and not w.pack.rumia_met_day and not r.active,"nightly forest appearance does not skip the first meeting")
	w.pilot.snap(r.home+Vector3.BACK*10.,r.home)
	r.step(.03)
	check(r.actor.visible and not r.active and not w.dialogue_active,"nighttime approach cannot bypass daytime introduction")
	w.pilot.snap(m.home + Vector3.BACK*4.,m.home)
	w.world_time = 599.98
	w._process(.04)
	check(w.world_day==1 and is_equal_approx(w.world_time,.02),"world tick crosses day boundary exactly once")
	var r0: Vector3 = r.actor.position
	tick(w,8)
	check(r.actor.visible and r.actor.position.distance_to(r0)>1. and not r.can_talk(),"Rumia physically leaves for an off-day")
	tick(w,46)
	check(not r.actor.visible and not b.actor.visible and m.can_rematch() and not a.visible,"odd dawn: Rumia/Cirno off, guard returned, reporter absent")
	w.world_time = 130.
	tick(w,46)
	check(a.can_rematch() and a.position.distance_to(a.home)<36. and not r.actor.visible and not b.actor.visible,"next day: reporter returns to original patrol, lake remains clear")
	var flags: Dictionary = w.pack.quest_flags.duplicate()
	w.api = RefCounted.new() # no UI, snapshot only
	w._sync_journal(false)
	var snap: Dictionary = JSON.parse_string(JSON.stringify(w.journal_snapshot))
	w.api = null
	w.world_day = 8
	w.progress_loaded = false
	w._configure({"flight_save":snap,"scene":"forest","audio":false})
	check(w.world_day==1 and is_equal_approx(w.world_time,130.) and not b.actor.visible and not r.actor.visible,"save round trip preserves day parity and no one-frame respawn")
	check(w.pack.quest_flags.get("cirno_defeated",false) and w.pack.quest_flags.get("meiling_defeated",false) and w.pack.rainbow_unlocked and flags.size() <= w.pack.quest_flags.size(),"visibility never rewrites defeat or reward state")
	w.world_time = 445.5
	for i in 46:
		r.step(.1)
		w.world_time += .1
	check(r.actor.visible and r.duty.present() and r.actor.position.distance_to(r.home)<8.,"on off-days Rumia flies back to the forest in time for midnight")
	w.pack.rumia_met_day=true
	w.pilot.snap(r.home+Vector3.BACK*10.,r.home)
	r.step(.03)
	check(r.active,"first meeting still starts the actual forest battle")
	w.world_day = 2
	w.world_time = 1.
	r.step(.03)
	check(r.active and r.actor.visible and r.actor.position.distance_to(r.home)<8.,"crossing dawn cannot cancel or move a live encounter")
	r.reset()
	w.world_time = 120.
	w.pilot.snap(b.home+Vector3.BACK*5.,b.home)
	tick(w,50)
	b.begin_rematch(3)
	var hp: int = b.hp
	w.world_time = 510.
	b.step(.03)
	check(b.active and b.actor.visible and b.hp==hp and b.rematch_difficulty==3,"midnight cannot interrupt the highest difficulty rematch")
	b.reset_fight()
	b.step(.03)
	check(b.duty.travelling() and not b.can_rematch(),"deferred departure starts only once rematch ends")
	w.pack.begin_rest("cirno")
	b.step(.1)
	w.world_time = 150.
	b.step(.1)
	check(not b.actor.visible and not b.can_rematch() and w.pack.rest_seconds.has("cirno"),"day change does not erase a defeat rest timer")
	w.world_time = 470.
	w._command(["revive","cirno"])
	check(not b.actor.visible and not b.can_rematch(),"manual recall clears rest only, not the schedule")
	w.world_time = 151.
	for i in 45: b.step(.1)
	check(b.actor.visible and b.can_rematch() and not b.active,"return restores neutral patrol, not forced combat")
	w.progress_loaded = false
	w._configure({"flight_save":{"quest_flags":{"cirno_defeated":true}},"scene":"forest","audio":false})
	check(w.world_day==0 and b.can_rematch(),"legacy save with no calendar starts on accessible day zero")
	w.queue_free()
	for i in 5: await process_frame
	quit(failed)
