extends SceneTree
## Validates the real World.tscn input path and outdoor book cast, not a mocked integration.
const World=preload("res://world.tscn")
var failures:=0
var passes:=0
func _initialize() -> void: _run.call_deferred()
func check(v:bool, label:String) -> void:
	if not v: failures+=1
	else: passes+=1
	print("OK " if v else "FAIL ",label)
func press(w:Node,k:int)->void:
	var e:=InputEventKey.new()
	e.keycode=k
	e.pressed=true
	w._input(e)
func _run() -> void:
	var w:Node=World.instantiate()
	w.audio_enabled=false
	root.add_child(w)
	w.set_process(false)
	w.pack.mark_quest_flag("meiling_defeated")
	w._enter_mansion()
	var room:Node=w.mansion_visit
	check(room!=null and not w.combat._enabled,"park exterior")
	room.set_physics_process(false)
	room.walker.position=room.point("LibraryPoint").global_position
	w._command(["interact"])
	check(room.threshold!=null,"mist gate")
	room._decide(true)
	var e:Node=room.encounter
	check(room.room_id=="library" and e.state=="comic","library modal")
	for i in 4: press(w,KEY_SPACE)
	check(e.state=="reading" and e.available,"camera release")
	room._arrival=0.0
	w._command(["run",true])
	w._command(["touch",0.0,1.0,0.,0.,0.])
	room._physics_process(1./60.)
	check(e.held_run>0. and e.state=="reading","mobile sprint flags")
	w._command(["combat","press"])
	check(e.trigger=="noise" and e.state=="talk","mobile attack alert")
	for i in 7: press(w,KEY_E)
	check(e.battle.live and e.state=="fight","keyboard to fight")
	var b:Node=e.battle
	var day:int=w.world_day
	w.world_time=599.9
	w._process(.2)
	check(w.world_day==day+1,"clock rolls in battle")
	# Test the actual library combat adapter and pool, not just the cost helper.
	var core: Vector3 = room.walker.position + Vector3.UP*1.1
	w.combat.auto_fire=false
	b.prep=0.
	b.wait=1000.
	for points in [0., 199.99, 200.]:
		w.combat.power=points
		b.stars.clear()
		b.fire_once=true
		b.fire_cd=0.
		b.advance(.01,core)
		check(b.stars.count==(5 if points==200. else 3),"library primary shot count on %.2f P" % points)
	b.stars.clear()
	b.enemy.clear()
	b.invincible=0.
	w.combat.power=0.
	b.enemy.launch(core+Vector3(-.2,.66,0),Vector3.RIGHT*.1,Color.WHITE,1.,.16)
	check(b.advance(.1,core)=="graze" and w.combat.power==5.,"successful indoor graze grants exactly +1 extra P")
	w.combat.power=9.
	w.combat.hp=2
	check(not b.special("heal") and not b.special("laser") and w.combat.power==9.,"library ordinary skills refuse <10 P")
	w.combat.power=49.
	check(not b.special("heal") and w.combat.hp==2 and w.combat.power==49.,"library heal cannot spend 49 P")
	w.combat.power=50.
	check(b.special("heal") and w.combat.hp==3 and w.combat.power==0.,"library heal charges exactly 50 P")
	w.combat.power=50.
	check(not b.special("heal") and w.combat.power==50.,"library full health cannot charge")
	w.combat.power=10.
	check(b.special("laser") and w.combat.power==0. and not b.special("laser"),"library laser costs 10 once")
	b.skill_cd=0.
	w.combat.power=99.
	press(w,KEY_Q)
	check(w.combat.power==99. and b.skill_cd==0.,"library keyboard Spark: 99 P rejected")
	w.combat.power=100.
	press(w,KEY_Q)
	check(w.combat.power==0. and b.skill_cd==4. and b.skill=="spark","library keyboard Spark: 100 P exactly")
	w.combat.power=100.
	press(w,KEY_Q)
	check(w.combat.power==100.,"library keyboard Spark: repeated key cannot double-charge")
	w.combat.power=200
	w.combat.auto_fire=true
	var limit:=0
	while e.state=="fight" and limit<5400:
		b.invincible=2.0
		e.tick(1./60.,false,false)
		limit+=1
	check(e.state=="after","auto fire defeats six phases in %d fixed frames (no damage to tester)" % limit)
	for i in 3: press(w,KEY_SPACE)
	check(e.state=="neutral" and w.pack.quest_flags.get("patchouli_defeated",false),"outro persistence")
	var tracked := [w.combat.rumia.actor, w.combat.encounter.actor, w.aya_story, w.meiling_story.actor]
	var outdoors := []
	for actor: Node3D in tracked: outdoors.push_back([actor.global_position,actor.visible])
	var indoors := true
	var parked := true
	for d in range(8):
		for t in [0.,60.,360.,450.,599.99]:
			w.world_time=t
			w._process(.005)
			e.tick(.005,false,false)
			indoors = indoors and is_instance_valid(e) and e.available and e.state=="neutral" and e.actor.visible
			for i in tracked.size():
				var other: Node3D = tracked[i]
				parked = parked and other.global_position==outdoors[i][0] and other.visible==outdoors[i][1]
		w._process(.01)
	check(indoors and w.world_day==day+9,"Patchouli remains at her desk through eight live day and night cycles")
	check(parked and w.combat.process_mode==Node.PROCESS_MODE_DISABLED,"outdoor NPC positions and visibility stay parked indoors while shared days advance")
	room.walker.position=e.center+Vector3(0,0,2.0)
	w._command(["interact"])
	check(e.state=="social","mobile visit")
	e.select("shop")
	w.pack.amounts[13]=5
	e.select("book0")
	e.select("borrow")
	e.select("back")
	e.select("leave")
	check(w.pack.study.selected==0 and w.pack.amounts[13]==4,"rental")
	room.leave_annex()
	check(room.room_id=="mansion" and room.encounter==null,"teardown annex")
	w._leave_mansion()
	w._process(0.016)
	w.combat.advance(0.016)
	var magic:Node=w.combat.library_magic
	check(w.combat._enabled and magic.overlay.visible,"outdoor grimoire visible")
	var key:=InputEventKey.new()
	key.pressed=true
	key.keycode=KEY_U
	w.pack.study.borrow(w.pack,1)
	magic._input(key)
	check(w.pack.study.selected==0,"U cycles learned magic")
	key.keycode=KEY_K
	w.combat.power=9.
	magic._input(key)
	check(w.combat.power==9. and w.pack.study.cooldown==0.,"outdoor book refuses <10 P")
	w.combat.power=10.
	magic._input(key)
	check(w.combat.power==0.,"outdoor book consumes 10 P")
	w.combat.advance(.02)
	check(w.pack.study.cooldown>1.5 and magic.caster.wave==1,"K starts learned magic in normal outdoor combat")
	for i in 150: w.combat.advance(.016)
	check(magic.caster.field.count==0 and w.pack.study.cooldown<=0.0,"outdoor shots recycle")
	# Exercise the touchscreen grimoire against real tier-3 unlocks and spell gates.
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = magic.card.get_global_rect().get_center()
	w.pack.study.trust = 120
	w.pack.amounts[13] = 20
	for i in range(10,15):
		check(w.pack.study.borrow(w.pack,i), "learn tier-3 book " + str(i))
		w.pack.study.cooldown=0.
		w.combat.power=9.
		magic._input(touch)
		check(w.combat.power==9. and w.pack.study.cooldown==0.,"touch advanced book at 9 P " + str(i))
		w.combat.power=10.
		magic._input(touch)
		check(w.combat.power==0. and w.pack.study.cooldown>0.,"touch advanced book at 10 P " + str(i))
		w.combat.power=10.
		magic._input(touch)
		check(w.combat.power==10.,"touch advanced book rejects duplicate " + str(i))
	w.queue_free()
	await process_frame
	print("WORLD PATCHOULI ",passes,"/",passes+failures," passed")
	quit(0 if failures==0 else 1)
