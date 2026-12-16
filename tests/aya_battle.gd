extends SceneTree
## Godot 4.6.3 --path godot --audio-driver Dummy --script ../tests/aya_battle.gd
const Wind = preload("res://scripts/boss/aya_wind.gd")
var failures := 0

func check(condition: bool, label: String) -> void:
	print("PASS " if condition else "FAIL ",label)
	if not condition: failures+=1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var w := load("res://world.tscn").instantiate() as Node3D
	root.add_child(w)
	w.set_process(false)
	# Let queued texture uploads complete before fast-forwarding the encounter.
	for frame in 5: await process_frame
	var story: Node3D=w.aya_story
	var fight: Node3D=story.fight
	var combat: Node=w.combat
	var home: Vector3=story.home
	w._set_mount(true)
	w.pilot.snap(home+Vector3(-7.,4.,16.),home)
	story.step(.016, w.pilot.position,false)
	check(fight.active and combat.current_boss()==fight,"entry via intro")
	check(combat.MAX_HP==3 and combat.MAX_POWER==200. and combat.SPELL_COST==100.,"existing caps")
	var waist: Vector3=combat.encounter.core()
	var f: Node=fight.field
	combat.power=0.
	f.fire(waist+Vector3(-4.,1.4,0.),Vector3.RIGHT*40.,Wind.JADE)
	f.simulate(.10,waist,waist)
	f.simulate(.03,waist,waist)
	check(combat.hp==3 and combat.power==combat.graze_gain() and fight.grazes==1,"one graze for a close pass")
	f.fire(waist-Vector3.RIGHT*4.,Vector3.RIGHT*80.,Wind.JADE)
	f.simulate(.10,waist,waist)
	check(combat.hp==2,"continuous waist sweep")
	fight.strike()
	check(combat.hp==2,"hit grace")
	check(Wind.blade_distance(Vector3(0.,.21,2.),Vector3(0.,.21,-2.))<.01 and Wind.blade_distance(Vector3(0.,1.,2.),Vector3(0.,1.,-2.))>.4,"visible blade vs empty arc")
	fight.focus=waist
	fight.view=Wind.frame(Vector3(1.,.3,1.))
	check(fight.in_shot(waist+fight.view.x*3.58) and not fight.in_shot(waist+fight.view.x*3.62) and not fight.in_shot(waist+fight.view.z*5.1),"oriented photo edges")
	check(Wind.sweep(Vector3(-6.,.2,0.),Vector3(7.,.2,0.))<.21 and Wind.sweep(Vector3(-6.,1.,0.),Vector3(7.,1.,0.))>.9,"dash crosses or misses between frames")
	w.pilot.position=home+Vector3(-44.,5.,0.)
	fight.constrain(1./30.)
	check(absf(w.pilot.position.x-home.x)<=fight.RADIUS,"wind barrier")
	w.pilot.snap(home+Vector3(-7.,4.,16.),home)
	var peak := 0
	for phase in range(1,7):
		var hidden:=false
		var snaps:=0
		var passes:=0
		var max_count:=0
		for i in (500 if phase==6 else 232):
			fight.immune=1.
			var former: int=fight.state
			fight.step(1./30.)
			if phase==4 and not fight.actor.visible:
				hidden=true
				var hp: int=fight.hp
				fight.damage(100)
				if fight.hp!=hp or fight.actor in combat.ice_targets():failures+=1
			if phase==5 and fight.state==1 and former==0:snaps+=1
			if phase==6 and fight.state==1 and former==0:passes+=1
			max_count=maxi(max_count,f.count)
		peak=maxi(peak,max_count)
		check(fight.active and phase==fight.phase and max_count>0 and max_count<f.budget,"phase %d live bullets %d"%[phase,max_count])
		if phase==2: check(fight.twisters.size()==4,"four wind columns")
		if phase==4: check(hidden and fight.actor.visible,"hide, release lock, return")
		if phase==5: check(snaps>=2,"camera locks")
		if phase==6: check(passes==5,"five complete dashes")
		if phase==4 and hidden and not fight.actor.visible:break
		fight.damage(9999)
		check(f.count==0 and fight.hp==fight.SEGMENT*(6-phase),"phase clear %d"%phase)
	check(not fight.active and w.pack.quest_flags.get("aya_defeated",false) and not w.dialogue_active,"victory and outro")
	check(not combat.encounter.active and not combat.rumia.active,"other bosses unchanged")
	w.pack.rest_seconds.erase("aya")
	fight.begin()
	combat.hp=1
	fight.immune=0.
	fight.strike()
	check(not fight.active and combat.hp==3 and w.pilot.position.distance_to(home)>40.,"defeat, last circle and reset")
	check_gale(w,combat)
	print("Peak ",peak,", failures ",failures)
	for frame in 3: await process_frame
	w.queue_free()
	for frame in 5: await process_frame
	quit(1 if failures else 0)

func check_gale(w: Node, combat: Node) -> void:
	var pack: RefCounted=w.pack
	var gale: Node=combat.gale
	check(pack.feather_drops==1 and pack.amounts[20]==0,"saved feather after outro")
	check(pack.camera_drop!=Vector3.ZERO and pack.amounts[31]==0,"camera drops separately on real victory")
	var old:=preload("res://scripts/player/flight_inventory.gd").new()
	old.restore(JSON.parse_string(JSON.stringify(pack.snapshot())))
	check(old.camera_drop.distance_to(pack.camera_drop)<.02 and old.amounts[31]==0,"pending camera round trip")
	old.restore({"quest_flags":{"aya_defeated":true}})
	old.restore(JSON.parse_string(JSON.stringify(old.snapshot())))
	check(old.amounts[20]==1 and old.seen.has(20),"step 3 migration exactly once")
	w.pilot.snap(pack.feather_pos+Vector3.LEFT*8.,pack.feather_pos)
	pack.amounts[0]=24
	for i in 30:gale.advance(1./30.)
	check(pack.feather_drops==0 and pack.amounts[20]==1 and not pack.can_discard(20),"unlimited bag collects magnetic feather immediately even above 24 items, last feather protected")
	w.pilot.snap(pack.camera_drop+Vector3.LEFT*2.,pack.camera_drop)
	for i in 30: gale.advance(1./30.)
	check(pack.amounts[31]==1 and pack.camera_drop==Vector3.ZERO,"camera pickup does not consume feather")
	w._craft(21)
	check(not pack.wind_unlocked and pack.amounts[20]==1,"no crafting outside circle")
	var first: Dictionary=w.shrines.metadata_list()[0]
	var loc: Vector3=w.shrines.get_circle(str(first.id)).pos
	w.pilot.snap(loc+Vector3.UP*.2,loc+Vector3.FORWARD*6.)
	w.shrines.begin_activation(str(first.id))
	for step in 22:w.shrines.step(.10,w.pilot.position)
	check(w.shrines.near_activated(w.pilot.position),"real activation completed")
	w._craft(21)
	check(pack.wind_unlocked and pack.amounts[20]==0 and pack.seen.has(20),"activated circle consumes exactly one feather")
	w._command(["toggle_skill","wind"])
	old.restore(JSON.parse_string(JSON.stringify(pack.snapshot())))
	check(not gale.ready_to_cast() and old.wind_unlocked and not old.is_skill_equipped("wind"),"unequip and save round trip")
	w._command(["toggle_skill","wind"])
	check(gale.ready_to_cast(),"re-equip")
	w._update_pilot_camera()
	combat.power=0.
	combat.set_enabled(true)
	combat.command("wind")
	check(gale.cooldown==0. and not gale.active,"wind cannot start without P")
	combat.power=10.
	combat.command("wind")
	check(gale.cooldown==4. and combat.power==0. and gale.active,"10 P, 4s cooldown")
	var from: Vector3=loc+Vector3.UP*55.
	gale.at=from
	gale.facing=Basis.IDENTITY
	for i in 2:
		combat.targets[i].global_position=from+Vector3.FORWARD*(4.+5.*i)+Vector3.UP*.4
	gale.prior.clear()
	gale.advance(.17)
	check(gale.struck.size()==2,"one swept blade pierces two targets")
	gale.advance(3.80)
	check(not gale.ready_to_cast(),"cooldown blocks recast before 4s")
	gale.advance(.035)
	check(gale.ready_to_cast(),"ready after 4s")
