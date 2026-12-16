extends SceneTree
## Run from the checkout: Godot 4.6.3 --headless --path godot --script ../tests/patchouli.gd
## GLES screenshots: use a graphical display and append -- --capture=<absolute-directory>.
const Visit = preload("res://scripts/interior/scarlet_visit.gd")
const Inventory = preload("res://scripts/player/flight_inventory.gd")
const Marisa = preload("res://scripts/combat/marisa_combat.gd")
const Pool = preload("res://scripts/patchouli/orb_pool.gd")

class Host:
	extends Node
	var pack := Inventory.new()
	var combat := Marisa.new()
	var world_time := 251.0
	var world_day := 0
	var api: Variant = null
	var low := false
	var mobile := false
	var audio_enabled := false
	var prompt := ""
	var saves := 0
	var paused := false
	var suspended := false
	var dialogue_active := false
	var overview := false
	var cinematic := 0.0
	var mansion_visit: Node
	var respawns := 0
	func _set_hint(s: String) -> void: prompt=s
	func _sync_journal() -> void: saves += 1
	func _leave_mansion(_save: bool) -> void: pass
	func respawn_at_last_circle(_s: String) -> void: respawns += 1

var host := Host.new()
var visit := Visit.new()
var e: Node
var total := 0
var failed := 0
var directory := ""
var incoming := 0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="): directory = arg.trim_prefix("--capture=")
		if arg=="--mobile": host.mobile=true
	call_deferred("_run")

func check(ok: bool, note: String) -> void:
	total += 1
	if not ok:
		failed += 1
		printerr("FAIL ",note)
	else: print("OK ",note)

func capture(id: String) -> void:
	if directory.is_empty(): return
	e.hud.queue_redraw()
	for i in 2: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img.save_png(directory.path_join(id+".png"))==OK, "render "+id)

func _set_core(pos: Vector3) -> void:
	visit.walker.position = pos
	visit.aim_at(e.center + Vector3.UP*1.22)
	visit.room_root.focus(pos)

func _ledger() -> void:
	var inv := Inventory.new()
	inv.restore({})
	var book := inv.study
	check(book.tier()==1 and book.selected==-1 and book.learned==0, "legacy slot migrates to empty ledger")
	inv.amounts[inv.COIN]=80
	check(not book.borrow(inv,0), "pre-victory lock")
	inv.mark_quest_flag("patchouli_defeated")
	check(not book.borrow(inv,-1) and not book.borrow(inv,15), "invalid ids")
	check(not book.borrow(inv,5) and inv.amounts[inv.COIN]==80, "tier lock is fail-closed")
	for j in 3:
		check(book.tier()==j+1, "tier "+str(j+1))
		for k in 5:
			var id := 5*j+k
			var old := inv.amounts[inv.COIN]
			check(book.borrow(inv,id) and book.borrow(inv,id) and book.has_book(id) and inv.amounts[inv.COIN]==old-book.PRICES[id], "paid once "+book.BOOKS[id])
		if j==2: break
		for d in [2*j,2*j+1]:
			for i in 3: check(book.chat(d)==10,"chat +10")
			var slot := Inventory.new()
			slot.restore(JSON.parse_string(JSON.stringify(inv.snapshot())))
			check(slot.study.chat(d)==0 and slot.study.today==30, "daily cap survives reload")
			check(slot.study.learned==book.learned and slot.study.selected==book.selected,"books restored")
			check(book.chat(d)==0,"daily cap")
	check(book.learned==32767 and book.trust==120 and book.chat(99)==0,"tier 3 max, all 15")
	var empty := Inventory.new()
	empty.mark_quest_flag("patchouli_defeated")
	check(not empty.study.borrow(empty,0) and empty.amounts[empty.COIN]==0,"low balance cannot learn")

func _physics() -> void:
	var field := Pool.new()
	root.add_child(field)
	field.init_pool(2)
	field.launch(Vector3(-4,0,0),Vector3.RIGHT*120,Color.WHITE,0.5,0.16)
	field.advance(0.07,Vector3.ZERO,Vector3.ZERO)
	check(field.hit and field.count==0,"swept damage")
	field.launch(Vector3(-0.2,0.66,0),Vector3.RIGHT*0.1,Color.WHITE,1,0.16)
	field.advance(0.1,Vector3.ZERO,Vector3.ZERO)
	check(not field.hit and field.grazes==1,"graze")
	field.advance(0.1,Vector3.ZERO,Vector3.ZERO)
	check(not field.hit and field.grazes==0,"graze once")
	field.clear()
	field.launch(Vector3.ZERO,Vector3.RIGHT*0.1,Color.WHITE,1,0.16)
	field.advance(0.01,Vector3(-2,0,0),Vector3(2,0,0))
	check(field.hit,"moving player sweep")
	field.free()

func _strike(_a:Vector3,_b:Vector3,_r:float,dmg:int) -> bool:
	incoming += dmg
	return true

func _books() -> void:
	var book: RefCounted = host.pack.study
	var caster: Node = e.battle.folio
	host.pack.amounts[13]=100
	for day in range(4):
		for k in 3: book.chat(day)
	for i in 15:
		host.combat.power = 9
		book.cooldown = 0.0
		book.borrow(host.pack,i)
		check(book.cost()==10 and not book.pay(host.combat) and host.combat.power==9 and book.cooldown==0.,"9 P rejected, no cooldown "+str(i))
		host.combat.power = 10
		check(book.pay(host.combat) and host.combat.power==0,"10 P spent once "+str(i))
		host.combat.power = 10
		check(not book.pay(host.combat) and host.combat.power==10 and book.cooldown==book.COOLDOWNS[i],"no debit on cooldown "+str(i))
		incoming=0
		caster.start(i,Vector3(0,0,9),Vector3.UP,true)
		for t in 73: caster.advance(1.0/60.0,_strike)
		check(incoming==caster.WAVES[i]*caster.LANES[i]*caster.STRENGTH[i] and caster.field.count==0,"volley "+str(i))
	book.cooldown=0

func _pressure() -> void:
	var b: Node = e.battle
	b.enemy.enabled=false
	host.combat.auto_fire=false
	for k in 6:
		b.begin(Vector3(0,1,9),3)
		b.change(k)
		b.enemy.peak=0
		b.enemy.lost=0
		for i in 300:
			b.invincible=1.
			b.advance(1.0/30., Vector3(0,1,9))
		check(b.enemy.peak>100 and b.enemy.lost==0,"max density %d peak=%d lost=%d" % [k+1,b.enemy.peak,b.enemy.lost])
	b.enemy.enabled=true
	b.end()

func _run() -> void:
	_ledger()
	_physics()
	root.add_child(host)
	host.combat.stage=host
	host.add_child(host.combat)
	host.add_child(visit)
	host.mansion_visit=visit
	check(visit.build(load(Visit.SCENE_PATH),host),"mansion host")
	visit.set_physics_process(false)
	check(visit.enter_annex("library"),"walk into library")
	e=visit.encounter
	check(e != null and e.available and e.seated,"reading asset")
	check(e.state=="comic" and e.blocks_move(),"entry modal")
	for i in 4:
		e.tick(.4,false,false)
		check(e.panel==i and e.flash>=1,"panel "+str(i+1))
		if i==3: await capture("00-opening")
		var tap:=InputEventScreenTouch.new()
		tap.pressed=true
		tap.position=Vector2(220,180)
		visit.handle(tap)
	check(e.state=="reading" and host.pack.quest_flags.get("patchouli_comic",false),"four taps -> reading")
	_set_core(Vector3(0.6,.02,3.16))
	await capture("01-reading")
	visit._arrival=0
	e.tick(1.5,true,true)
	e.tick(0.1,false,true)
	e.tick(2.0,true,true)
	check(e.state=="reading","run timer resets and strict 2.0 threshold")
	e.tick(.005,true,true)
	check(e.state=="talk" and e.trigger=="noise" and e.story.size()==7,"run triggers")
	e._state("reading")
	visit.attack("spark")
	check(e.state=="talk" and e.trigger=="noise","attack triggers")
	e._state("reading")
	_set_core(Vector3(0,.01,-2))
	e.tick(.04,true,false)
	check(e.state=="reading","behind doesn't count")
	_set_core(Vector3(0,.01,2.31))
	e.tick(.04,true,false)
	check(e.trigger=="near" and e.state=="talk","approach triggers")
	e.tick(.32,false,false)
	await capture("02-startle")
	for i in 7: e.select("next")
	var b: Node=e.battle
	check(e.state=="fight" and not e.seated and b.live,"six dialogue lines -> fight")
	host.combat.auto_fire=false
	host.combat.power=200
	for i in 6:
		check(b.phase==i and b.enemy.count==0,"phase %d clears" % (i+1))
		b.invincible=8.
		for j in 102: e.tick(1.0/30.0,false,false)
		check(b.enemy.count>0 and b.enemy.count==b.enemy.batch.visible_instance_count,"volumes "+str(i+1))
		await capture("03-phase-"+str(i+1))
		if i==0:
			check(b.special("spark") and host.combat.power==100 and not b.special("spark") and host.combat.power==100, "special cost and cooldown")
		b._hit(b.origin,b.origin,0.16,2000)
		e.tick(.017,false,false)
	check(e.state=="after" and e.story.size()==3, "victory dialogue")
	for i in 3: e.select("next")
	check(e.state=="neutral" and e.seated and host.pack.quest_flags.get("patchouli_defeated",false),"neutral")
	_set_core(Vector3(0,.01,2.31))
	visit.interact()
	await capture("04-social")
	e.select("chat")
	e.select("next")
	e.select("next")
	check(e.state=="social" and host.pack.study.trust==10,"social chat")
	host.pack.amounts[13]=15
	e.select("shop")
	e.select("book3")
	e.select("borrow")
	check(host.pack.study.has_book(3) and host.pack.amounts[13]==14,"shop debit")
	await capture("04-shelf")
	_books()
	host.world_day=4
	e.select("page2")
	e.select("book14")
	e.tick(2.0,false,false)
	await capture("05-spells")
	e.select("back")
	e.select("rematch")
	e.select("3")
	check(e.state=="fight" and b.tier==3 and b.max_health==780,"rematch")
	host.combat.auto_fire=false
	host.combat.hp=3
	b.prep=0.0
	b.wait=10.
	b.invincible=0.0
	var core:Vector3=b.previous
	b.enemy.launch(core,Vector3.RIGHT,Color.WHITE,0.5,0.1)
	check(b.advance(.016,core)=="hit" and host.combat.hp==2,"single life hit")
	b.enemy.launch(core,Vector3.RIGHT,Color.WHITE,0.5,0.1)
	b.advance(.016,core)
	check(host.combat.hp==2,"hit grace")
	b.invincible=0.
	host.combat.wild.buffs.start_shield()
	b.enemy.launch(core,Vector3.RIGHT,Color.WHITE,0.5,0.1)
	check(b.advance(.016,core)=="shield" and host.combat.hp==2,"shield absorbs once")
	b.invincible=0.
	host.combat.hp=1
	host.combat.power=160
	b.enemy.launch(core,Vector3.RIGHT,Color.WHITE,0.5,0.1)
	check(b.advance(.016,core)=="lost" and host.combat.hp==0 and host.combat.power==110, "KO spends 50 P")
	_pressure()
	visit.queue_free()
	await process_frame
	host.queue_free()
	await process_frame
	print("PATCHOULI ", total-failed,"/",total," passed")
	quit(1 if failed else 0)
