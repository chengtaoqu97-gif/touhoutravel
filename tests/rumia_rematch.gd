extends SceneTree
## Godot 4.6.3 --headless --path godot --script ../tests/rumia_rematch.gd
var failures := 0

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world: Node = load("res://world.tscn").instantiate()
	world.audio_enabled = false
	root.add_child(world)
	world.set_process(false)
	world._configure({"device":"mobile","low":true,"scene":"lake","audio":false})
	var b: Node = world.combat.rumia
	var patt: Node = b.patterns
	check(not b.can_rematch(),"Cannot challenge before first encounter")
	b.begin_rematch(3)
	check(not b.active,"Direct rematch does not bypass the first encounter")
	world.pack.mark_quest_flag("rumia_defeated")
	world.pack.begin_rest("rumia")
	b.step(.02)
	check(not b.can_rematch() and not b.actor.visible,"Rumia remains absent while resting")
	world._command(["revive","rumia"])
	check(b.can_rematch() and not b.can_talk(),"Recovered Rumia is neutral and offers rematches instead of first-introduction text")
	var shore_start: Vector3 = b.actor.position
	var shore_ok := true
	for i in 120:
		b.step(.1)
		var offset: Vector3 = b.actor.position-b.routine.shore
		shore_ok = shore_ok and Vector2(offset.x,offset.z).length()<5.1
	check(shore_ok and shore_start.distance_to(b.actor.position)>2.,"Daytime patrol moves within the south shore")
	world.world_time=512.
	for i in 120: b.step(.1)
	world.pilot.snap(b.home-Vector3.FORWARD*7.,b.actor.position)
	var night_start: Vector3 = b.actor.position
	var night_ok := true
	for i in 100:
		b.step(.1)
		var offset: Vector3 = b.actor.position-b.home
		night_ok = night_ok and Vector2(offset.x,offset.z).length()<8.7
	check(night_ok and night_start.distance_to(b.actor.position)>2. and b.can_rematch() and not b.active and not world.dialogue_active,
		"Nighttime forest patrol remains peaceful even next to player (including legacy missing introduction)")
	b.begin_battle()
	check(not b.active,"Old intro callback cannot make a revived Rumia hostile")
	world.world_time=100.
	for i in 90: b.step(.1)
	world.pilot.snap(b.actor.position+Vector3.BACK*5.,b.actor.position)
	for tier in range(1, 4):
		b.begin_rematch(tier)
		check(b.active and b.hud_max_hp()==1380*tier and b.hp==b.hud_max_hp(),"Tier %d HP exactly %d" % [tier,1380*tier])
		b.reset()

	world.pilot.snap(b.actor.position+Vector3.BACK*5.,b.actor.position)
	var anchor: Vector3 = b.actor.position
	b.begin_rematch(3)
	b.step(.02)
	check(b.active and b.actor.position.distance_to(anchor)<.3,"Lake challenge stays local during daylight")
	b.damage(229)
	check(b.phase==1 and b.hp==4140-229,"Base health segment damage does not prematurely advance hardest phase")
	b.damage(460)
	check(b.phase==1 and b.hp==4140-689,"Hardest health segment still alive after 689 damage")
	b.damage(1)
	check(b.phase==2 and b.hp==4140-690,"Hardest health segment takes 690 damage, exactly three times baseline")

	for phase in range(1,7):
		patt.difficulty=0
		patt.reset()
		patt.advance(.12,phase,anchor,anchor+Vector3.FORWARD*100.,b)
		var standard: int = b.field.enemy.count
		var regular_interval: float = patt.next
		patt.difficulty=3
		patt.reset()
		patt.advance(.12,phase,anchor,anchor+Vector3.FORWARD*100.,b)
		var hard: int = b.field.enemy.count
		check(standard>0 and hard==standard*2,"Phase %d initial wave exactly doubled (%d → %d)" % [phase,standard,hard])
		if phase<6:
			check(is_equal_approx(patt.next,regular_interval*(.75 if phase%2==0 else 1.0)),
				"Phase %d interval changed only for spell cards" % phase)

	patt.reset()
	patt.advance(.12,2,anchor,anchor+Vector3.FORWARD*100.,b)
	var visible := 0
	for ray in patt.beams:
		if ray.visible: visible += 1
	check(visible==4 and patt.ray_cycle()<patt.RAY_CYCLE,"Moonlight Ray has four visible beams and shorter cycle")
	check(patt.spell_period(6.0)==4.5,"Demarcation still lasts 30 seconds, with more frequent cycles")
	check(patt.beams[0].basis.y.normalized().distance_to(patt.beams[2].basis.y.normalized())>.15,
		"Additional beams traverse different lanes rather than overlap originals")

	patt.reset()
	var peak := 0
	var high := anchor+Vector3.UP*80.
	var untouched := high+Vector3.FORWARD*500.
	for i in 540:
		patt.advance(1./60.,5,high,untouched,b)
		peak=maxi(peak,b.field.enemy.count)
		b.field.step_enemy(1./60.,untouched,untouched,b)
	check(peak>=800 and peak<b.field.enemy.mesh.instance_count,"Hardest dense ordinary wave stays inside the existing batch (%d/1024)" % peak)

	b.phase=2
	b.prep=0.
	patt.reset()
	b.pounce_cd=0.
	var cue_count := 0
	var in_cue := false
	for i in 740:
		b._step_pounce(.01,anchor+Vector3.BACK*5.)
		if b.pounce_state==1 and not in_cue: cue_count += 1
		in_cue = b.pounce_state==1
	check(cue_count==2,"Hardest pounce has two separate telegraphed lunges")

	b.hp=3450
	for phase in range(2,6):
		b.prep=0.
		b.damage(690)
	check(b.phase==6 and b.hud_max_hp()==300 and not b.is_targetable(),"Endurance remains a 30-second invulnerable final phase")
	b.prep=0.
	b.survival_left=.02
	world.pack.dusk_drops=1
	var pending: Vector3 = world.pack.dusk_pos
	b.step(.03)
	check(not b.active and not b.actor.visible and b.rematch_difficulty==0 and world.pack.rest_seconds.has("rumia"),
		"Victory sends Rumia to rest and resets settings")
	check(world.pack.dusk_drops==1 and world.pack.dusk_pos==pending and not world.dialogue_active,
		"Rematch victory does not duplicate first loot or restart story")
	world._command(["revive","rumia"])
	b.begin_rematch(3)
	world.combat.hp=1
	b.immune=0.
	b.strike()
	check(not b.active and b.rematch_difficulty==0 and b.can_rematch() and b.field.enemy.count==0 and not b.darkness_rect.visible,
		"Lost rematch clears attacks and returns Rumia to neutral")
	world.free()
	quit(failures)
