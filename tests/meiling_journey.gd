extends SceneTree
## Godot 4.6.3: godot --headless --path godot --script ../tests/meiling_journey.gd
const WorldScene := preload("res://world.tscn")
const Story := preload("res://scripts/boss/meiling_story.gd")
const Site := preload("res://scripts/env/scarlet_site.gd")
const Visits := preload("res://scripts/ui/boss_visit.gd")
const Inventory := preload("res://scripts/player/flight_inventory.gd")
var checks := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok: failed+=1
	print("PASS " if ok else "FAIL ",label)

func perch(w:Node,where:Vector3) -> void:
	w.pilot.set_mounted(false)
	w.pilot.snap(where,w.meiling_story.home+Vector3.UP*.9)
	w.pilot.grounded=true
	w._update_pilot_camera()

func take_a_turn(w:Node,dt:float,count:int) -> void:
	for _i in count:
		w.meiling_story.step(dt,w.pilot.position)

func run() -> void:
	var w := WorldScene.instantiate()
	root.add_child(w)
	await process_frame
	w.set_process(false)
	w.low=true
	var s:Node=w.meiling_story
	var f:Node=s.fight
	check(s.home.z>Site.ORIGIN.y+Site.FRONT and s.home.y>5.,"gatekeeper stands by the exterior gate on dry ground")
	check(not w._walk_blocked(s.home),"guard point outside rendered masonry")
	check(not w.shrines.near_activated(s.home),"not inside magic-circle safety area")
	check(not w._walk_blocked(s.arena_center) and s.arena_center.y>5.,"battle arena uses the exterior dry apron")
	check(s.arena_center.z-f.RADIUS>Site.ORIGIN.y+Site.FRONT,"battle radius stays outside the wall")
	check(not f.active and not w.pack.rainbow_unlocked,"fresh save starts no boss and no reward")
	s.trigger_intro()
	check(not w.dialogue_active,"distant player cannot initiate gate story")
	perch(w,s.home+Vector3(0.,0.,4.2))
	take_a_turn(w,1./60.,60)
	check(not f.active,"loitering in talk range does not auto-fight")
	w._nearby()
	check(w.selected.get("action","")=="meiling_talk","normal nearby action selects guard")
	w._interact()
	check(w._dialogue_id=="meiling_intro" and w.dialogue_active,"interact opens wake-up dialogue")
	w._command(["dialogue_done","meiling_accept"])
	check(w._dialogue_id=="meiling_intro" and not f.active,"unoffered response cannot jump into combat")
	w._command(["dialogue_done","meiling_leave"])
	check(not w.dialogue_active and not f.active and s.can_talk(),"decline exits safely and allows another talk")
	w._interact()
	w._command(["dialogue_done","meiling_fight"])
	check(f.active and w.combat.current_boss()==f,"accept branch starts the selected boss only")
	check(not w.aya_story.fight.active and not w.combat.encounter.active and not w.combat.rumia.active,"other bosses unaffected")
	check(w.combat.MAX_HP==3 and is_equal_approx(w.combat.MAX_POWER,200.) and is_equal_approx(w.combat.SPELL_COST,100.),"3 HP / 200 P / 100 P Spark")
	w.combat.power=199.99
	var grazes:int=f.grazes
	f.graze()
	check(is_equal_approx(w.combat.power,200.) and f.grazes==grazes+1,"rainbow grazes award P and clamp at 200")
	w.combat.hp=3
	f.immune=0.
	f.strike()
	f.strike()
	check(w.combat.hp==2,"melee contact costs one heart, repeat contact respects invulnerability")
	var stages: Array[int]=[]
	perch(w,s.arena_center+Vector3.BACK*17.)
	# Start from the real gate interaction, then exercise each phase while
	# walking the dry apron. Preserve the earlier one-life loss for victory.
	f.immune=999.
	var fpool: Node = f.field
	for i in range(1,7):
		var before: int = fpool.emitted
		var peak := 0
		for frame in 156:
			var rotation := float(frame)/30.*.31+float(i)*.51
			var at: Vector3 = s.arena_center+Vector3(sin(rotation),0.,cos(rotation))*17.
			at.y = w._camera_floor(at)
			w.pilot.position = at
			take_a_turn(w,1./30.,1)
			peak=maxi(peak,fpool.count)
		stages.append(f.phase)
		print("world phase %d: %d 3D projectiles, peak %d/%d" % [i,fpool.emitted-before,peak,fpool.budget])
		check(fpool.emitted>before and peak>0 and peak<fpool.budget-22 and fpool.dropped==0,
			"real ground-level phase %d stays inside low-quality pool" % i)
		f.damage(f.hud_max_hp()+1)
	check(stages==[1,2,3,4,5,6] and not f.active,"all six parts visited in order and end cleanly")
	check(f.field.count==0 and s.can_rematch() and w.pack.rainbow_unlocked,"first clear grants skill, clears shots and makes the guard neutral")
	check(w.combat.hp==2,"victory does not automatically heal a lost heart")
	var data:Dictionary=w.pack.snapshot()
	var restored:=Inventory.new()
	restored.restore(data,null)
	check(restored.rainbow_unlocked and restored.quest_flags.get("meiling_defeated",false)==true,"new clear and skill survive storage roundtrip")
	w._command(["toggle_skill","rainbow"])
	check(w.pack.is_skill_equipped("rainbow"),"can't change gear outside activated circle")
	var hp_before:int=w.combat.hp
	var p_before:float=w.combat.power
	w.combat.command("rainbow")
	check(w.combat.rainbow.casting and is_equal_approx(w.combat.rainbow.cooldown,4.5),"equipped skill starts with dedicated 4.5 s cooldown")
	check(is_equal_approx(w.combat.power,p_before-10.) and w.combat.hp==hp_before,"release consumes 10 P, no HP")
	w.combat.rainbow.cancel()
	perch(w,s.home+Vector3(0.,0.,4.2))
	var chats := Visits.chat_lines("meiling",0)
	check(chats.size()==3 and chats[0].char=="meiling","gatekeeper has neutral small talk")
	s.begin_rematch(3)
	check(f.active and f.hud_max_hp()==3*f.MAX_HP,"rematch using highest difficulty")
	f._end()
	check(s.can_rematch() and not w.pack.unlock_rainbow(),"reset allows rematch with no duplicate unlock")
	print("Meiling integration: %d checks, %d failed"%[checks,failed])
	w.queue_free()
	for _frame in 5: await process_frame
	quit(failed)
