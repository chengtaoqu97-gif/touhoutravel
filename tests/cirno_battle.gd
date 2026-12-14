extends SceneTree
const Inv = preload("res://scripts/player/flight_inventory.gd")
const Ice = preload("res://scripts/boss/ice_field.gd")
var errors := 0
var w: Node
func check(ok: bool, msg: String) -> void:
	print("PASS " if ok else "FAIL ",msg)
	if not ok:errors+=1
func _initialize() -> void:call_deferred("run")
func run() -> void:
	w=load("res://world.tscn").instantiate()
	w.audio_enabled=false
	root.add_child(w)
	w.set_process(false)
	w._configure({"device":"mobile","low":true,"scene":"lake","audio":false})
	var c: Node = w.combat
	var b: Node = c.encounter
	var f: Node = b.field
	check(not b.active and b.actor.visible and b.actor.rig.get_bone_count()>100 and b.actor.wings.size()==6,"lake shore safe; rigged Cirno and six wings")
	w.pilot.position=b.home+Vector3(0,0,24)
	b.step(.016)
	check(b.active and b.phase==1 and b.barrier.radii.size()==96,"proximity starts single bar and lake perimeter")
	var home: Vector3 = b.actor.position
	var impact: Dictionary = c.trace_shot(home+Vector3.RIGHT*3.,home-Vector3.RIGHT*3.)
	c._hit(impact,7)
	check(impact.get("boss",false) and b.hp==713,"real shot sweeps hit Cirno")
	c.muzzle.origin=home+Vector3.RIGHT*3.
	c.direction=Vector3.LEFT
	c.mode="laser"
	c._beam_tick(.01)
	check(b.hp==709,"standard laser damages boss")
	c.cancel()
	# Real swept volumes: a near miss must pay once, and a hit must never also graze.
	c.power=1.
	f.clear_enemy()
	var core: Vector3 = b.core()
	f.emit(core+Vector3.LEFT+Vector3.FORWARD*.2,Vector3.BACK,8.,Ice.Kind.LANCE)
	f.step_enemy(.035,core,core,b)
	f.step_enemy(.035,core,core,b)
	check(b.grazes==1 and absf(c.power-1.08)<.00001,"one near miss earns exactly +0.08 P")
	for j in 2:
		f.emit(core-Vector3.RIGHT,Vector3.RIGHT,14.,Ice.Kind.LANCE)
		f.step_enemy(.14,core,core,b)
	check(b.life==2 and b.immune==1.5 and b.grazes==1,"core takes precedence and 1.5 s immunity blocks repeat hit")
	check(is_equal_approx(Engine.time_scale,1.0),"enemy attacks leave the game at normal speed")
	var outside := Vector3(1900,400,-500)
	check(b.barrier.confine(outside,.1).distance_to(outside)>100.,"dome also constrains diagonal and vertical escape")
	for p in range(1,7):
		b.prep=0.
		b.patterns.advance(.01 if p==4 else .25,p,b.actor.position,core)
		var count: int = f.enemy.count
		var valid := count>0
		for i in count:
			var speed: float=f.enemy.velocities[i].length()
			valid=valid and speed>=7.999 and speed<=14.001
		check(valid,"phase %d readable pooled pattern, 8–14 m/s" % p)
		if p==4:
			b.patterns.advance(1.78,p,b.actor.position,core)
			check(f.enemy.kinds[0]==Ice.Kind.ORB,"1.79 s moving rainbow orbs")
			b.patterns.advance(.011,p,b.actor.position,core)
			check(f.enemy.kinds[0]==Ice.Kind.FROZEN and f.enemy.velocities[0]==Vector3.ZERO and f.enemy.kinds[f.enemy.count-1]==Ice.Kind.LANCE,"1.8 s frozen with targeted volley")
			b.patterns.advance(1.49,p,b.actor.position,core)
			check(f.enemy.velocities[0]==Vector3.ZERO,"white orbs remain frozen through 3.29 s")
			b.patterns.advance(.02,p,b.actor.position,core)
			check(f.enemy.kinds[0]==Ice.Kind.ORB and is_equal_approx(f.enemy.velocities[0].length(),9.),"after 1.5 s thaw into new directions")
		b.damage(1000)
		check(f.enemy.count==0 and b.hp==720-p*120 and (b.phase==p+1 if p<6 else not b.active),"phase %d cannot skip segments and clears outgoing bullets" % p)
		check(is_equal_approx(Engine.time_scale,1.0),"phase %d clears without slowing the game" % p)
		if p<6 and b.phase%2==0:
			var hp_before: int=b.hp
			b.damage(120)
			check(b.hp==hp_before and is_equal_approx(b.prep,.7),"spell charge protected for 0.7 s")
	check(w.pack.crystal_pending and b.reward.visible and not b.actor.visible,"victory opens barrier and drops one crystal")
	check(w.pack.rest_seconds.cirno==600.,"defeated fairy rests one whole world day")
	w._command(["revive","unknown"])
	check(not b.actor.visible and b.reward.visible,"unknown boss cannot revive Cirno")
	w._command(["pause",true])
	w._process(12.)
	w._command(["pause",false])
	check(w.pack.rest_seconds.cirno==600.,"paused time does not count")
	w.pack.advance_rest(599.5)
	b.configure(w,c)
	check(not b.actor.visible and w.pack.rest_seconds.cirno==.5,"changing region does not revive early")
	w._process(.49)
	check(not b.actor.visible,"remains at rest until the last instant")
	w._process(.011)
	check(b.actor.visible and b.hp==720 and b.reward.visible and w.pack.rest_seconds.is_empty(),"returns at 600 seconds with pending loot intact")
	b.begin()
	for segment in 6:
		b.prep=0.
		b.damage(1000)
	check(w.pack.pending_crystals==2,"second victory banks another unclaimed crystal")
	w.pack.amounts[0]=24
	w.pilot.position=b.reward.position-Vector3.UP*.81
	b.step(.05)
	check(w.pack.pending_crystals==1 and w.pack.amounts[10]==1 and b.reward.visible,"unlimited bag collects magnetic crystal even above 24 items")
	var snap: Dictionary=w.pack.snapshot()
	var restored:=Inv.new()
	restored.restore(snap)
	check(restored.pending_crystals==1 and restored.rest_seconds.cirno==600. and restored.crystal_pos==w.pack.crystal_pos,"save/load preserves remaining drop")
	b.step(.05)
	check(w.pack.pending_crystals==0 and w.pack.amounts[10]==2 and not b.reward.visible,"second unclaimed crystal also collected seamlessly")
	w._command(["craft",11])
	check(w.pack.amounts[10]==1 and not w.pack.ice_unlocked,"lake cannot forge the spell remotely")
	for place: Dictionary in w.places:
		if place.action=="alchemy":w.pilot.position=place.pos
	w._command(["craft",11])
	check(w.pack.ice_unlocked and w.pack.amounts[10]==0,"real forest cauldron consumes one crystal for permanent magic")
	restored=Inv.new()
	restored.restore(w.pack.snapshot())
	check(restored.ice_unlocked and not restored.craft(11,"alchemy"),"unlock survives save/load and cannot be double crafted")
	w._update_pilot_camera()
	c.command("ice")
	c.command("ice")
	check(f.friendly.count==5 and b.ice_cd==3.5,"five homing ice shots share one 3.5 s cooldown")
	var tgt: Node=c.targets[0]
	f.friendly.count=0
	f.volley(tgt.global_position+Vector3.BACK*1.7,Vector3.FORWARD,Vector3.UP)
	f.step_friendly(.06,c)
	check(tgt.hp<100,"new ice volley hits actual practice target")
	c.configure(w)
	check(not b.actor.visible,"reloading the arena preserves rest after ice magic unlock")
	w._command(["revive","cirno"])
	check(b.actor.visible and b.phase==1 and w.pack.ice_unlocked and w.pack.pending_crystals==1,"settings revives only Cirno without resetting progress")
	w._command(["revive","cirno"])
	w.pilot.position=b.home
	b.step(.01)
	for j in 3:
		b.immune=0.
		b.strike()
	check(not b.active and b.hp==720 and b.life==3 and f.enemy.count==0 and b.core().distance_to(b.home)>35.,"defeat resets at shore with full health and clear arena")
	print("Cirno checks: ",errors," failures")
	w.queue_free()
	await process_frame
	await process_frame
	quit(1 if errors else 0)
