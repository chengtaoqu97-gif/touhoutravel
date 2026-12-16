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
	magic._input(key)
	w.combat.advance(.02)
	check(w.pack.study.cooldown>1.5 and magic.caster.wave==1,"K starts learned magic in normal outdoor combat")
	for i in 150: w.combat.advance(.016)
	check(magic.caster.field.count==0 and w.pack.study.cooldown<=0.0,"outdoor shots recycle")
	w.queue_free()
	await process_frame
	print("WORLD PATCHOULI ",passes,"/",passes+failures," passed")
	quit(0 if failures==0 else 1)
