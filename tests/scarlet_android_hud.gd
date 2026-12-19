extends SceneTree
## Godot 4.6.3: run with --script /absolute/path/tests/scarlet_android_hud.gd
## -- --native-ui in a disposable XDG_DATA_HOME; no Android hardware required.
const Prologue = preload("res://scripts/mobile/prologue_manga.gd")
var count := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	count += 1
	if not ok:
		failed += 1
		push_error(label)
	else: print("PASS ",label)

func touch(at: Vector2, down: bool,index := 2) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = down
	root.push_input(e,true)

func tap(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	touch(at,true)
	touch(at,false)

func settle() -> void:
	for i in 3: await process_frame

func capture(id: String) -> void:
	# Optional local GLES captures. Never touch a real player's screenshots.
	if DisplayServer.get_name()=="headless" or not "--capture-hud" in OS.get_cmdline_user_args(): return
	for frame in 3: await RenderingServer.frame_post_draw
	var target := OS.get_environment("XDG_DATA_HOME").path_join("native-"+id+".png")
	check(root.get_texture().get_image().save_png(target)==OK,"render "+id)

func run() -> void:
	var v := root.get_node("Voyage")
	if not "--native-ui" in OS.get_cmdline_user_args() or OS.get_environment("XDG_DATA_HOME").is_empty() or FileAccess.file_exists(v.CONFIG) or FileAccess.file_exists(v._path(1)):
		push_error("Requires -- --native-ui and unused XDG_DATA_HOME")
		quit(2)
		return
	root.size = Vector2i(1200,540)
	Prologue.mark_seen()
	var world: Node = load("res://world.tscn").instantiate()
	world.boot_render_pending = true
	root.disable_3d = true
	root.add_child(world)
	await world.android_ready
	world.set_process(false)
	world.audio_enabled = false
	world.cinematic = 0.
	var h: Node = world.api
	h.root.show()
	world.pilot.set_mounted(false)
	h.flightMode(false)
	world.pack.mark_quest_flag("meiling_defeated")
	world.pack.ice_unlocked = true
	world.pack.moon_unlocked = true
	world.pack.wind_unlocked = true
	world.pack.set_skill_equipped("moon",false)
	world.pack.set_skill_equipped("wind",false)
	world.pack.set_skill_equipped("ice",true)
	world.pack.unlock_rainbow()
	world.pack.amounts[27] = 1
	var c: Node = world.combat
	c.set_enabled(true)
	c.hp = 2
	c.power = 99.
	c.auto_fire = false
	c._notify()
	h.position(370.,-1859.,.5)
	h.radar("[[400,-1843,1]]")
	await settle()
	var shot: Button = h.shoot_button
	var shot_pos := shot.get_global_rect().get_center()
	var map: Control = h.minimap
	var controls := [h.stick,h.run_button,h.laser_button,h.spark_button,h.rainbow_button,h.pmeter,h.hp_meter,h.boss_strip]
	world._enter_mansion()
	world.finish_boot_render()
	var room: Node = world.mansion_visit
	room.set_physics_process(false)
	room._physics_process(.02)
	await settle()
	check(h.root.visible and h.minimap == map and map.visible and map.room=="mansion" and map.enemies.size()>=5 and h.place_label.text.contains("红魔馆"),"foyer reuses map with room pins")
	check(h.shoot_button==shot and shot.get_global_rect().get_center()==shot_pos and shot.disabled and not h.jump_button.disabled and not h.mount_button.disabled and not h.run_button.disabled,"same thumb cluster, indoor flight/jump/run enabled")
	check(h.hp_meter.hp==2 and h.pmeter.power==99. and not h.wind_button.visible and h.ice_button.visible and h.rainbow_button.visible and h.rainbow_button.disabled,"outdoor stats and equipped slots preserved")
	check(not h.interact_button.text.begins_with("采") and h.interact_button.visible,"door uses the same interaction pill without collection prefix")
	tap(h.minimap_toggle)
	check(not h.minimap.visible and not h.minimap_coord.visible,"collapse room radar")
	room.walker.position = room.point("FeastPoint").global_position
	room.update_hint()
	tap(h.interact_button)
	check(room.room_id=="feast" and h.minimap.room=="feast" and not map.visible and map.enemies.size()==1,"touch enters banquet hall with collapsed local radar")
	tap(h.minimap_toggle)
	room.shared_hud.refresh(room)
	check(map.visible and map.player_pos.y>40. and h.player_xz==Vector2(370.,-1859.),"local position does not replace outdoor coordinates")
	room._arrival = 0.
	room.update_hint()
	tap(h.interact_button)
	check(room.room_id=="mansion" and map.room=="mansion","return to foyer through real touch")
	room.set_clock(510.)
	room.shared_hud.refresh(room)
	check(h.place_label.text.contains("午夜"),"night clock follows the bedroom latch")
	room.walker.position = room.point("LibraryPoint").global_position
	room._arrival = 0.
	room.update_hint()
	tap(h.interact_button)
	await settle()
	check(room.threshold!=null and not h.root.visible,"fog prompt alone owns touch")
	await capture("fog")
	tap(room.threshold.enter_button)
	var e: Node = room.encounter
	await settle()
	check(e.state=="comic" and not h.root.visible,"comic covers HUD")
	for i in 4:
		for frame in 24: room._physics_process(1./60.)
		check(e.state=="comic" and e.panel==i,"single tap advances to panel "+str(i+1))
		if i==3: await capture("comic")
		touch(shot_pos,true)
		touch(shot_pos,false)
	for frame in 24: room._physics_process(1./60.)
	room.shared_hud.refresh(room)
	room.update_hint()
	await settle()
	check(e.state=="reading" and h.root.visible and h.indoor_mode=="reading" and not shot.disabled and e.hud.actions.is_empty(),"reading restores native shot, no duplicate action sheet")
	check(h.heal_button.disabled and h.autofire_button.disabled and not h.run_button.disabled,"reading only enables appropriate actions")
	tap(h.run_button)
	check(room.running,"sprint touch reaches walker")
	tap(h.run_button)
	await capture("reading")
	tap(shot)
	check(e.state=="talk" and e.trigger=="noise" and not h.root.visible and e.line==0,"normal shoot wakes reader, no dialogue skip")
	await capture("talk")
	for i in 7:
		touch(shot_pos,true)
		touch(shot_pos,false)
	room.shared_hud.refresh(room)
	await settle()
	var b: Node = e.battle
	check(e.state=="fight" and h.boss_strip.visible and h.boss_line.text.contains("帕秋莉") and h.boss_meter.fraction==1. and h.spark_button.disabled,"one outdoor boss strip during intro")
	check(h.shoot_button==shot and controls==[h.stick,h.run_button,h.laser_button,h.spark_button,h.rainbow_button,h.pmeter,h.hp_meter,h.boss_strip] and e.hud.actions.is_empty(),"same HUD instances in battle, no duplicate hit zones")
	await capture("boss-intro")
	for frame in 124: room._physics_process(1./60.)
	room.shared_hud.refresh(room)
	await capture("battle")
	touch(shot_pos,true)
	check(b.firing,"hold fires in the real encounter")
	touch(shot_pos,false)
	check(not b.firing,"release stops shooting")
	tap(h.autofire_button)
	check(c.auto_fire,"autofire toggle")
	tap(h.autofire_button)
	tap(h.spark_button)
	check(c.power==99. and b.skill_cd==0.,"Spark rejected at 99 P")
	c.power = 100.
	room.shared_hud.refresh(room)
	tap(h.spark_button)
	room.shared_hud.refresh(room)
	check(c.power==0. and h.pmeter.power==0. and b.skill_cd==4. and b.skill=="spark","Spark exactly 100 P")
	c.power = 100.
	room.shared_hud.refresh(room)
	tap(h.rainbow_button)
	check(c.power==100. and h.rainbow_button.disabled,"shared cooldown blocks second skill")
	tap(h.heal_button)
	room.shared_hud.refresh(room)
	check(c.hp==3 and c.power==50. and h.hp_meter.hp==3 and not h.heal_button.visible,"heal costs 50 P independently")
	b.skill_cd = 0.
	c.power = 10.
	room.shared_hud.refresh(room)
	tap(h.rainbow_button)
	check(b.skill=="rainbow" and b.skill_cd==4.5 and c.power==0.,"rainbow touch costs 10 P")
	world.pack.study.learned = 3
	world.pack.study.selected = 0
	c.power = 10.
	room.shared_hud.refresh(room)
	tap(h.cycle_button)
	room.shared_hud.refresh(room)
	check(world.pack.study.selected==1 and h.book_button.text.contains("水镜针"),"touch cycles learned books")
	tap(h.book_button)
	room.shared_hud.refresh(room)
	check(c.power==0. and h.book_button.disabled and world.pack.study.cooldown>0.,"book costs 10 P with separate cooldown")
	b.skill_cd = 0.
	room.shared_hud.refresh(room)
	tap(h.potion_button)
	room.shared_hud.refresh(room)
	check(world.pack.amounts[27]==0 and not h.potion_button.visible and b.skill=="potion","inventory-backed potion")
	b.change(5)
	b.health = 130
	b.prep = 0.
	room.shared_hud.refresh(room)
	root.size = Vector2i(960,540)
	c.hp = 2
	room.shared_hud.refresh(room)
	for skin in h.THEMES:
		h.ui_theme = skin
		h._rebuild()
		await settle()
		check(h.boss_caption.text==b.TITLES[5] and h.boss_status.text.begins_with("6/6") and h.minimap.room=="library" and not h.shoot_button.disabled and h.pmeter.power==0. and h.boss_meter.fraction<.1 and h.book_button.visible,"in-place theme switch "+skin)
		check(not h.status_column.get_global_rect().intersects(h.boss_strip.get_global_rect()) and not h.status_column.get_global_rect().intersects(h.stick.get_global_rect()),"narrow HUD clear of stick and boss "+skin)
	b.end()
	e._state("neutral")
	room.leave_annex()
	world._leave_mansion(false)
	c.set_enabled(true)
	c._notify()
	await settle()
	check(h.indoor_mode=="outside" and h.minimap.room.is_empty() and h.minimap.player_pos==Vector2(370.,-1859.) and h.minimap.enemies.size()==1 and not h.boss_strip.visible,"outdoor atlas and pins restored")
	check(not h.jump_button.disabled and not h.mount_button.disabled and not h.autofire_button.disabled and not h.book_button.visible and not h.potion_button.visible,"outdoor controls restored")
	world.music.stop()
	world.queue_free()
	for i in 6: await process_frame
	print("SCARLET NATIVE TOUCH ",count-failed,"/",count)
	quit(1 if failed else 0)
