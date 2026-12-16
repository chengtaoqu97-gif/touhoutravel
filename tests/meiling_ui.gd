extends SceneTree
## Godot 4.6.3: godot --headless --path godot --script ../tests/meiling_ui.gd
const Hud := preload("res://scripts/mobile/android_hud.gd")
const Story := preload("res://scripts/boss/meiling_story.gd")
const Battle := preload("res://scripts/boss/meiling_battle.gd")

class Endpoint extends Node:
	var pack := preload("res://scripts/player/flight_inventory.gd").new()
	var commands: Array = []
	func _command(args: Array) -> void:
		commands.append(args)
		if args[0]=="toggle_skill":
			pack.set_skill_equipped(args[1],not pack.is_skill_equipped(args[1]))

var failed := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)

func run() -> void:
	var world := Endpoint.new()
	var hud := Hud.new()
	hud.world = world
	root.add_child(world)
	root.add_child(hud)
	hud.root.show()
	await process_frame
	var gal := hud.galgame
	var intro := JSON.stringify({"id":"meiling_intro","lines":Story.lines(Story.INTRO),"choices":Story.OPTIONS})
	hud.dialogue(intro)
	check(gal._right_img.texture.resource_path.ends_with("sleep.webp"),"first line uses sleeping portrait")
	check(gal._left_img.material!=null and gal._right_img.material==null,"only the listening portrait is grey")
	gal._show_line(2)
	check(gal._left_img.material==null and gal._right_img.material!=null,"portrait focus follows speaker")
	gal._finish()
	await process_frame
	check(gal.is_open() and gal._choice_menu.visible and world.commands.is_empty(),"skip stops at mandatory choice")
	gal._advance()
	check(gal.is_open() and world.commands.is_empty(),"background clicks do not choose")
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = gal._choice_menu.get_child(1).get_global_rect().get_center()
	gal._input(touch)
	check(world.commands.back()==["dialogue_done","meiling_leave"],"touch decline is explicit")
	hud.dialogue(JSON.stringify({"id":"meiling_decline","lines":Story.lines(Story.DECLINE)}))
	gal._finish()
	await create_timer(.30).timeout
	check(not gal.is_open() and world.commands.back()==["dialogue_done","meiling_decline"],"decline finishes after fade")
	hud.dialogue(intro)
	for _i in range(Story.INTRO.size()*2): gal._advance()
	var key := InputEventKey.new()
	key.keycode = KEY_1
	key.pressed = true
	gal._input(key)
	check(world.commands.back()==["dialogue_done","meiling_fight"],"normal reading and keyboard accept")
	hud.dialogue(JSON.stringify({"id":"meiling_accept","lines":Story.lines(Story.ACCEPT)}))
	gal._show_line(1)
	check(gal._right_img.texture.resource_path.ends_with("angry.webp"),"serious is the martial stance")
	gal._finish()
	for i in [2,4,6]:
		hud.spellCutin("meiling",Battle.TITLES[i])
		check(gal._cutin_img.texture.resource_path.ends_with("meiling/serious_full.webp") and gal._cutin_spell.text==Battle.TITLES[i],"cut-in "+str(i))
	for theme in Hud.THEMES:
		hud.ui_theme = theme
		hud._rebuild()
		await process_frame
		hud.combatState(0.,0.,0.,0.,"idle",true)
		check(not hud.rainbow_button.visible,"legacy state hides skill")
		hud.combatState(0.,0.,0.,0.,"idle",true,3,3,true,"",0.,true,0.,-1.,true,4.5)
		check(hud.rainbow_button.visible and hud.rainbow_button.disabled,"cooldown blocks input")
		hud.combatState(0.,0.,0.,0.,"idle",true,3,3,true,"",0.,true,0.,-1.,true,0.)
		check(hud.rainbow_button.disabled and hud.spark_button.disabled,"0 P blocks skills")
		hud.combatState(9.,0.,0.,0.,"idle",true,2,3,true,"",0.,true,0.,-1.,true,0.)
		var command_count := world.commands.size()
		touch.position = hud.spark_button.get_global_rect().get_center()
		touch.pressed = true
		hud._input(touch)
		touch.pressed = false
		hud._input(touch)
		check(hud.spark_button.disabled and hud.rainbow_button.disabled and hud.heal_button.disabled and world.commands.size()==command_count,"9 P: native tap blocked "+theme)
		hud.combatState(10.,0.,0.,0.,"idle",true,2,3,true,"",0.,true,0.,-1.,true,0.)
		check(not hud.rainbow_button.disabled and hud.spark_button.disabled and hud.heal_button.disabled,"10 P Rainbow, not Spark or heal "+theme)
		hud.combatState(99.,0.,0.,0.,"idle",true,2,3,true,"",0.,true,0.,-1.,true,0.)
		touch.pressed = true
		hud._input(touch)
		touch.pressed = false
		hud._input(touch)
		check(hud.spark_button.disabled and world.commands.size()==command_count,"99 P: native Spark blocked "+theme)
		hud.combatState(100.,0.,0.,0.,"idle",true,2,3,true,"",0.,true,0.,-1.,true,0.)
		check(not hud.spark_button.disabled,"100 P enables Spark "+theme)
		touch.pressed = true
		hud._input(touch)
		touch.pressed = false
		hud._input(touch)
		check(world.commands.size()==command_count+1 and world.commands.back()==["combat","spark"],"100 P: native tap Spark once "+theme)
		hud.combatState(100.,0.,0.,4.,"charge",true,2,3,true,"",0.,true,0.,-1.,true,0.)
		check(hud.spark_button.disabled,"Spark cooldown still blocks touch "+theme)
		hud.combatState(49.,0.,0.,0.,"idle",true,2,3,true,"",0.,true,0.,-1.,true,0.)
		check(hud.heal_button.disabled and hud.heal_button.text.contains("50P"),"heal disabled at 49 P "+theme)
		hud.combatState(50.,0.,0.,0.,"idle",true,2,3,true,"",0.,true,0.,-1.,true,0.)
		check(not hud.heal_button.disabled,"heal enabled at 50 P "+theme)
		hud.bossState(true,250,600,4,3,9,Battle.TITLES[4],true,0.,"红美铃",true,0.)
		check(hud.boss_line.text=="红美铃  ★★☆" and is_equal_approx(hud.boss_meter.fraction,250./600.),"one bar, spent star visible")
		var rect := hud.rainbow_button.get_global_rect()
		for other in [hud.wind_button,hud.ice_button,hud.moon_button,hud.mount_button,hud.seat_button]:
			check(not rect.intersects(other.get_global_rect()),"%s: rainbow overlaps %s" % [theme, other.tooltip_text])
		touch.position = rect.get_center()
		touch.pressed = true
		hud._input(touch)
		touch.pressed = false
		hud._input(touch)
		check(world.commands.back()==["combat","rainbow"],"native touch "+theme)
		hud.bossState(true,600,600,1,3,0,"",false,0.,"琪露诺")
		check(hud.boss_line.text=="琪露诺  ★★★","older boss HUD reverts")
	world.pack.unlock_rainbow()
	hud.station("circle:lake")
	var toggled := false
	for btn: Button in hud.buttons.duplicate():
		if btn.text.contains("华彩乱战") and btn.text.contains("卸下"):
			btn.pressed.emit()
			toggled = true
			break
	check(toggled and not world.pack.is_skill_equipped("rainbow"),"equipment toggle")
	hud.queue_free()
	world.queue_free()
	await process_frame
	print("Meiling HUD: ",checks-failed,"/",checks)
	quit(1 if failed else 0)
