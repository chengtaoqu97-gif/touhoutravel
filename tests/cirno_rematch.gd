extends SceneTree
## godot --headless --path godot --script ../tests/cirno_rematch.gd
var issues := 0
func _initialize() -> void: run.call_deferred()
func verify(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: issues += 1
func run() -> void:
	var w: Node = load("res://world.tscn").instantiate()
	w.audio_enabled = false
	root.add_child(w)
	w.set_process(false)
	var boss: Node = w.combat.encounter
	var f: Node = boss.field
	var at: Vector3 = boss.home
	var player := at+Vector3(5.,4.,-21.)
	w.pilot.position = at+Vector3(0.,0.,21.)
	boss.step(.016)
	verify(boss.active and boss.hp==1320 and boss.rematch_difficulty==0,"original proximity quest battle")
	for phase in range(1,7):
		boss.prep = 0.
		boss.damage(9999)
	verify(not boss.active and boss.reward.visible and w.pack.pending_crystals==1 and w.pack.quest_flags.has("cirno_defeated"),"original crystal and quest reward retained")
	verify(not boss.can_rematch() and not boss.actor.visible,"resting is not challengeable")
	w._command(["revive","cirno"])
	verify(boss.can_rematch() and boss.actor.visible and not boss.active,"manual revive is calm")
	var p0: Vector3 = boss.actor.position
	var wandered := false
	var safe := true
	var no_combat := true
	for i in 240:
		w.pilot.position = boss.actor.position+Vector3(8,0,0)
		boss.step(.1)
		wandered = wandered or boss.actor.position.distance_to(p0)>15.
		var p: Vector3 = boss.actor.position
		safe = safe and p.distance_to(at)<boss.PATROL_RADIUS+1. and w.geo.area(Vector2(p.x,p.z))=="lake"
		no_combat = no_combat and not boss.active and not w.dialogue_active and f.enemy.count==0 and not boss.barrier.visible
	verify(wandered and safe and no_combat,"bounded Misty Lake patrol never starts combat or dialogue")
	boss.begin()
	verify(not boss.active,"legacy intro callback cannot make revived Cirno hostile")
	var common := [.24,.24,.24,.01,.24,.24]
	for phase in range(1,7):
		var base: int
		var original_period: float
		for tier in [0,3]:
			boss.patterns.difficulty = tier
			boss.patterns.reset()
			boss.patterns.advance(common[phase-1]+.001,phase,at,player)
			if tier==0:
				base = f.enemy.count
				original_period = boss.patterns.next-boss.patterns.clock
			else:
				verify(base>0 and f.enemy.count==2*base,"phase %d: doubles the initial barrage (%d → %d)" % [phase,base,f.enemy.count])
				if phase!=4:
					var rate: float = .75 if phase%2==0 else 1.
					verify(is_equal_approx(boss.patterns.next-boss.patterns.clock,original_period*rate),"phase %d cadence remains controlled" % phase)
	var base_pulses: int
	for tier in [0,3]:
		boss.patterns.difficulty = tier
		boss.patterns.reset()
		boss.patterns.advance(3.,4,at,player)
		if tier==0: base_pulses = f.enemy.count
		else: verify(f.enemy.count==2*base_pulses,"perfect freeze doubles subsequent special projectiles")
		boss.patterns.advance(1.5,4,at,player)
		verify(boss.patterns.freeze_step==(0 if tier==3 else 4),"perfect freeze shortened to 75%% of old period at tier %d" % tier)
	var pending: int = w.pack.pending_crystals
	var crystals: int = w.pack.amounts[10]
	boss.begin_rematch(0)
	verify(not boss.active,"invalid tier fails closed")
	boss.begin_rematch(3)
	verify(boss.active and boss.max_hp()==3960 and boss.hp==3960,"rank 3 max HP exactly 3×")
	boss.step(.1)
	verify(boss.barrier.visible,"barrier starts only once rematch starts")
	# Stay outside the beam and verify both full telegraphs and the accelerated repeat.
	boss.phase = 3
	boss.freeze_ray_cd = .01
	boss._step_freeze_ray(.02,player)
	verify(boss.freeze_ray_age==0. and boss.freeze_ray_pass==0,"max freeze ray begins with a warning")
	boss._step_freeze_ray(.18,player)
	verify(boss.freeze_beam.visible,"first freeze ray telegraph is visible")
	boss._step_freeze_ray(1.65,player)
	verify(boss.freeze_ray_age<0. and boss.freeze_ray_pass==1 and boss.freeze_ray_cd<.5,"max difficulty schedules a second distinct beam")
	boss._step_freeze_ray(.45,player)
	verify(boss.freeze_ray_age==0. and boss.freeze_ray_pass==1,"second ray has its own full warning")
	boss._step_freeze_ray(1.82,player)
	verify(boss.freeze_ray_age<0. and boss.freeze_ray_pass==0 and is_equal_approx(boss.freeze_ray_cd,8.2*.75),"paired ray cooldown shortened")
	boss.phase = 1
	for i in 6:
		boss.prep = 0.
		boss.damage(9999)
		verify(boss.hp==3960-660*(i+1),"phase %d max damage stops on tripled segment threshold" % (i+1))
	verify(w.pack.pending_crystals+w.pack.amounts[10]==pending+crystals and w.pack.rest_seconds.has("cirno") and not w.dialogue_active,"rematch restarts cooldown without repeating loot or cutscene")
	w._command(["revive","cirno"])
	for tier in [1,2]:
		boss.begin_rematch(tier)
		verify(boss.hp==1320*tier and boss.active and boss.rematch_difficulty==tier,"tier %d HP scaled" % tier)
		boss.reset_fight()
	verify(boss.can_rematch() and boss.max_hp()==1320 and boss.patterns.difficulty==0,"reset clears difficulty without deleting unlock")
	w.queue_free()
	await process_frame
	quit(issues)
