extends CanvasLayer
## Native touch controls use the same world commands as the browser HUD.

const Inventory = preload("res://scripts/player/flight_inventory.gd")
const SAVE_PATH := "user://flight-progress.json"
const REGIONS := {"forest":"魔法森林","lake":"雾之湖","shrine":"博丽神社","ridge":"妖怪之山"}
const GOAL_LABELS := {"hotpot":"做蘑菇火锅","alchemy":"炼制药剂","ridge":"飞越妖怪之山","visit":"拜访灵梦"}

var world: Node
var root: Control
var stats: Label
var toast: Label
var spell: Label
var revive_button: Button
var interact_button: Button
var mount_button: Button
var camera_button: Button
var laser_button: Button
var spark_button: Button
var up_button: Button
var ice_voice := AudioStreamPlayer.new()
var ice_tones: Dictionary = {}
var last_chime := -200
var ice_button: Button
var boss_strip := VBoxContainer.new()
var boss_line := Label.new()
var boss_caption := Label.new()
var boss_meter := preload("res://scripts/boss/health_meter.gd").new()
var down_button: Button
var jump_button: Button
var bag: PanelContainer
var bag_rows: VBoxContainer
var toast_timer: Timer
var spell_timer: Timer
var move_finger := -1
var look_finger := -1
var move_origin := Vector2.ZERO
var move_axis := Vector2.ZERO
var rise := 0.0
var buttons: Array[Button] = []
var touch_buttons: Dictionary = {}
var save_data: Dictionary = {}
var place := "forest"
var height_m := 0
var phase := "白昼"
var current_speed := 0

func _ready() -> void:
	layer = 10
	add_child(ice_voice)
	for sound in ["ice","shatter","graze"]:
		ice_tones[sound] = ice_chime(sound)
	Input.emulate_mouse_from_touch = false
	root = Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Theme.new()
	root.theme.default_font = preload("res://scripts/mobile/NativeHud.otf")
	root.hide()
	var header := VBoxContainer.new()
	header.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_pin(header,Vector2.ZERO,Vector2(16,14))
	stats = Label.new()
	stats.add_theme_font_size_override("font_size",20)
	header.add_child(stats)
	var menu := HBoxContainer.new()
	header.add_child(menu)
	camera_button = _button(menu,"视角",func(): world._command(["camera",not world.pilot.first_person]),false)
	_button(menu,"背包 / 手记",_toggle_bag,false)
	_button(menu,"设置",_show_settings,false)
	_button(menu,"返回起点",_toggle_starts,false)

	header.add_child(boss_strip)
	boss_strip.add_child(boss_line)
	boss_strip.add_child(boss_meter)
	boss_meter.custom_minimum_size = Vector2(265,6)
	boss_strip.add_child(boss_caption)
	boss_strip.hide()

	var move_label := Label.new()
	move_label.text = "滑动移动"
	move_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	move_label.add_theme_font_size_override("font_size",18)
	move_label.custom_minimum_size = Vector2(150,36)
	_pin(move_label,Vector2(0,1),Vector2(12,-74))

	var controls := VBoxContainer.new()
	_pin(controls,Vector2(1,1),Vector2(-298,-252))
	var actions := HBoxContainer.new()
	controls.add_child(actions)
	var shoot_button := _button(actions,"射击",Callable())
	shoot_button.button_down.connect(func(): world._command(["combat","press"]))
	shoot_button.button_up.connect(func(): world._command(["combat","release"]))
	laser_button = _button(actions,"激光",func(): world._command(["combat","laser"]))
	spark_button = _button(actions,"极限火花",func(): world._command(["combat","spark"]))

	var motion := HBoxContainer.new()
	controls.add_child(motion)
	mount_button = _button(motion,"骑扫帚",func(): world._command(["mount",0]))
	jump_button = _button(motion,"跳跃",func(): world._command(["jump",0]))
	up_button = _button(motion,"升",Callable())
	down_button = _button(motion,"降",Callable())
	up_button.button_down.connect(func(): _set_rise(1.0))
	up_button.button_up.connect(func(): _set_rise(0.0))
	down_button.button_down.connect(func(): _set_rise(-1.0))
	down_button.button_up.connect(func(): _set_rise(0.0))
	var run_button := _button(motion,"疾行",Callable())
	run_button.toggle_mode = true
	run_button.toggled.connect(func(value: bool): world._command(["run",value]))

	var nearby := HBoxContainer.new()
	controls.add_child(nearby)
	ice_button = _button(nearby,"冰锥",func(): world._command(["combat","ice"]))
	ice_button.hide()
	interact_button = _button(nearby,"互动",func(): world._command(["interact",0]))
	_button(nearby,"巡游",func(): world._command(["tour",0]))
	interact_button.hide()

	var reticle := Label.new()
	reticle.text = "＋"
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pin(reticle,Vector2(0.5,0.5),Vector2(-10,-10))
	toast = Label.new()
	toast.add_theme_font_size_override("font_size",20)
	_pin(toast,Vector2(0,1),Vector2(16,-42))
	spell = Label.new()
	spell.add_theme_font_size_override("font_size",28)
	spell.modulate = Color("#ffe3a0")
	_pin(spell,Vector2(0.45,0),Vector2(0,37))
	toast_timer = Timer.new()
	toast_timer.one_shot = true
	toast_timer.timeout.connect(func(): toast.text = "")
	add_child(toast_timer)
	spell_timer = Timer.new()
	spell_timer.one_shot = true
	spell_timer.timeout.connect(func(): spell.text = "")
	add_child(spell_timer)
	bag = PanelContainer.new()
	_pin(bag,Vector2(0.5,0.12),Vector2(-211,0))
	bag_rows = VBoxContainer.new()
	bag.add_child(bag_rows)
	bag.custom_minimum_size.x = 420
	bag.hide()
	flightMode(false)

func _pin(control: Control, anchor: Vector2, offset: Vector2) -> void:
	root.add_child(control)
	control.set_anchor(SIDE_LEFT,anchor.x)
	control.set_anchor(SIDE_RIGHT,anchor.x)
	control.set_anchor(SIDE_TOP,anchor.y)
	control.set_anchor(SIDE_BOTTOM,anchor.y)
	control.position = root.size * anchor + offset

func _button(parent: Control, title: String, action: Callable, large: bool = true) -> Button:
	var button := Button.new()
	button.text = title
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(58,49) if large else Vector2(0,39)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#223b34e8")
	style.border_color = Color("#ccad6a")
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.content_margin_left = 10
	style.content_margin_right = 10
	button.add_theme_stylebox_override("normal",style)
	var pressed := style.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#62603e")
	button.add_theme_stylebox_override("pressed",pressed)
	parent.add_child(button)
	buttons.append(button)
	button.tree_exiting.connect(func(): buttons.erase(button))
	if action.is_valid(): button.pressed.connect(action)
	return button

func _send_axes() -> void:
	world._command(["touch",move_axis.x,move_axis.y,rise,0.0,0.0])

func _set_rise(value: float) -> void:
	rise = value
	_send_axes()

func _input(event: InputEvent) -> void:
	if not is_instance_valid(root) or not root.visible or not event is InputEventScreenTouch: return
	if event.pressed:
		for index in range(buttons.size()-1,-1,-1):
			var button := buttons[index]
			if button.is_visible_in_tree() and not button.disabled and button.get_global_rect().has_point(event.position):
				touch_buttons[event.index] = button
				button.button_down.emit()
				get_viewport().set_input_as_handled()
				return
	else:
		var button: Button = touch_buttons.get(event.index)
		if is_instance_valid(button):
			touch_buttons.erase(event.index)
			button.button_up.emit()
			if not event.canceled and button.get_global_rect().has_point(event.position):
				if button.toggle_mode: button.button_pressed = not button.button_pressed
				button.pressed.emit()
			get_viewport().set_input_as_handled()
		if event.index == move_finger:
			move_finger = -1
			move_axis = Vector2.ZERO
			_send_axes()
		if event.index == look_finger: look_finger = -1

func _unhandled_input(event: InputEvent) -> void:
	if not root.visible or bag.visible or not is_instance_valid(world): return
	if event is InputEventScreenTouch and event.pressed:
		if event.position.x < root.size.x * 0.47 and move_finger == -1:
			move_finger = event.index
			move_origin = event.position
		elif look_finger == -1:
			look_finger = event.index
	elif event is InputEventScreenDrag:
		if event.index == move_finger:
			move_axis = ((event.position-move_origin)/78.0).limit_length()
			_send_axes()
		elif event.index == look_finger:
			var angle: Vector2 = event.relative * (2.75 / maxf(1.0,minf(root.size.x,root.size.y)))
			world._command(["touch",move_axis.x,move_axis.y,rise,angle.x,angle.y])

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and is_instance_valid(world):
		move_axis = Vector2.ZERO
		for button: Button in touch_buttons.values():
			if is_instance_valid(button): button.button_up.emit()
		touch_buttons.clear()
		move_finger = -1
		look_finger = -1
		rise = 0.0
		_send_axes()
		world._command(["pause",true])
	elif what == NOTIFICATION_APPLICATION_RESUMED and is_instance_valid(world):
		world._command(["pause",false])

func options() -> String:
	var file := FileAccess.open(SAVE_PATH,FileAccess.READ)
	var stored: Variant = JSON.parse_string(file.get_as_text()) if file else {}
	save_data = stored if stored is Dictionary else {}
	return JSON.stringify({"device":"mobile","low":true,"scene":"forest","flight_save":save_data})

func location(id: String) -> void: place = id
func ready() -> void: root.show()
func position(_x: float,_z: float,_yaw: float) -> void: pass
func camera(first: bool) -> void: camera_button.text = "第一人称" if first else "第三人称"
func hint(value: String) -> void:
	interact_button.text = value
	interact_button.visible = not value.is_empty()
func message(value: String) -> void:
	toast.text = value
	toast_timer.start(2.9)
func station(id: String) -> void: _show_bag(id)
func visit(_meal: bool,_tonic: bool) -> void: message("拜访了博丽灵梦")
func sfx(_name: String) -> void: pass
func touring(active: bool) -> void:
	if active: message("沿路巡游 · 滑动可接管")
func clockPhase(stage: int) -> void:
	phase = ["白昼","黄昏","午夜","凌晨"][posmod(stage,4)]
func flightMode(mounted: bool) -> void:
	mount_button.text = "收扫帚" if mounted else "骑扫帚"
	jump_button.visible = not mounted
	up_button.visible = mounted
	down_button.visible = mounted
func telemetry(height: float,speed: float,_time: float,_buff: int) -> void:
	height_m = roundi(height)
	current_speed = roundi(speed*3.6)
	_refresh_stats()
func combatState(power: float,left: float,laser_wait: float,spark_wait: float,mode: String,enabled: bool) -> void:
	var gauge := stats.get_meta("power",4.0) as float
	if absf(gauge-power)>0.004:
		stats.set_meta("power",power)
		_refresh_stats()
	laser_button.disabled = not enabled or (mode!="laser" and laser_wait>0.01)
	laser_button.text = ("激光 %.1f" % left) if left>0.05 else (("冷却 %d" % ceili(laser_wait)) if laser_wait>0.05 else "激光")
	spark_button.disabled = not enabled or power<1.0 or spark_wait>0.01
	spark_button.text = ("火花 %d" % ceili(spark_wait)) if spark_wait>0.05 else "极限火花"
func bossState(live: bool,hp: int,maximum: int,stage_no: int,life: int,graze: int,label: String,learned: bool,cooldown: float) -> void:
	boss_strip.visible = live
	boss_line.text = "琪露诺  %d/6  %s   生命 %d   GRAZE %d" % [stage_no,"★".repeat(3-floori((stage_no-1)/2.)),life,graze]
	boss_meter.fraction = float(hp)/maximum
	boss_meter.queue_redraw()
	boss_caption.text = label
	boss_caption.visible = not label.is_empty()
	ice_button.visible = learned
	ice_button.disabled = cooldown>.01
	ice_button.text = ("冰锥 %.1f" % cooldown) if cooldown>.01 else "冰锥"

func ice_chime(kind: String) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var samples := PackedByteArray()
	var n := 3308
	samples.resize(n*2)
	var f := 1460. if kind=="graze" else 1890.
	for i in n:
		var t := float(i)/wav.mix_rate
		var tone := TAU*(f*t+(2300. if kind=="graze" else -3000.)*t*t)
		var value := (sin(tone)+.34*sin(1.52*tone))*minf(t*270.,1.)*exp(-t*34.)
		samples.encode_s16(i*2,roundi(2700.*value))
	wav.data = samples
	return wav

func combatEvent(event: String,_strength: int) -> void:
	if ice_tones.has(event) and world.audio_enabled and Time.get_ticks_msec()-last_chime>=65:
		last_chime = Time.get_ticks_msec()
		ice_voice.stream = ice_tones[event]
		ice_voice.play()
	if event == "charge":
		spell.text = "恋符「极限火花」"
		spell_timer.start(1.8)
func _refresh_stats() -> void:
	stats.text = "%s  ·  %s   %d m  /  %d km/h    P %.2f / 4.00" % [REGIONS.get(place,place),phase,height_m,current_speed,stats.get_meta("power",4.0)]
func progress(serialized: String) -> void:
	var data: Variant = JSON.parse_string(serialized)
	if not data is Dictionary: return
	save_data = data
	var file := FileAccess.open(SAVE_PATH,FileAccess.WRITE)
	if file: file.store_string(serialized)
	_refresh_revival()

func _show_settings() -> void:
	_reset_panel()
	var lore := Label.new()
	lore.text = "妖精与首领战败后休养一个昼夜\n游玩 10 分钟后，便会重返原地。"
	bag_rows.add_child(lore)
	revive_button = _button(bag_rows,"",func(): world._command(["revive","cirno"]),false)
	_refresh_revival()
	_button(bag_rows,"关闭",bag.hide,false)

func _refresh_revival() -> void:
	if not is_instance_valid(revive_button): return
	var seconds := ceili(float(world.pack.rest_seconds.get("cirno",0.0)))
	revive_button.disabled = seconds <= 0
	revive_button.text = "琪露诺 · 立即复活（%d:%02d）" % [floori(seconds/60.0),seconds%60] if seconds>0 else "琪露诺 · 已在雾之湖"

func _reset_panel() -> void:
	revive_button = null
	move_axis = Vector2.ZERO
	_set_rise(0.0)
	for child in bag_rows.get_children():
		bag_rows.remove_child(child)
		child.queue_free()
	bag.show()

func _toggle_starts() -> void:
	if bag.visible:
		bag.hide()
		return
	_reset_panel()
	for id in ["forest","lake","shrine"]:
		_button(bag_rows,REGIONS[id],_choose_start.bind(id),false)
	_button(bag_rows,"关闭",bag.hide,false)

func _choose_start(id: String) -> void:
	bag.hide()
	var config := {"device":"mobile","low":true,"scene":id,"flight_save":save_data}
	world._command(["load",JSON.stringify(config)])

func _toggle_bag() -> void:
	if bag.visible: bag.hide()
	else: _show_bag("")

func _show_bag(station_id: String) -> void:
	_reset_panel()
	var title := Label.new()
	title.text = "背包 %d / 24   ·   飞行手记" % int(save_data.get("used",0))
	bag_rows.add_child(title)
	var items: Array = save_data.get("items",[])
	for i in mini(items.size(),Inventory.ITEMS.size()):
		if int(items[i]) <= 0: continue
		_button(bag_rows,"%s × %d" % [Inventory.ITEMS[i],int(items[i])],(_use.bind(i) if i >= 4 and i<Inventory.CRYSTAL else Callable()),false)
	if items.size()>Inventory.CRYSTAL and int(items[Inventory.CRYSTAL])>0 and world.pack.can_discard(Inventory.CRYSTAL):
		_button(bag_rows,"丢弃一颗冰晶",func(): world._command(["discard",Inventory.CRYSTAL]); _show_bag(station_id),false)
	var goals: Dictionary = save_data.get("goals",{})
	var note := Label.new()
	var labels: PackedStringArray = []
	for id in GOAL_LABELS:
		labels.append(("✓ " if goals.get(id,false) else "· ")+GOAL_LABELS[id])
	note.text = "   ".join(labels)
	bag_rows.add_child(note)
	if station_id=="alchemy" and not world.pack.ice_unlocked and items.size()>Inventory.CRYSTAL and int(items[Inventory.CRYSTAL])>0:
		_button(bag_rows,"用冰晶炼制冰锥魔法",_craft.bind(Inventory.ICE_RECIPE,station_id),false)
	if not station_id.is_empty():
		for recipe: int in Inventory.RECIPES:
			if Inventory.RECIPES[recipe].station == station_id:
				_button(bag_rows,"制作 "+Inventory.ITEMS[recipe],_craft.bind(recipe,station_id),false)
	_button(bag_rows,"关闭",bag.hide,false)

func _use(id: int) -> void:
	world._command(["use",id])
	_show_bag("")

func _craft(id: int,station_id: String) -> void:
	world._command(["craft",id])
	_show_bag(station_id)
