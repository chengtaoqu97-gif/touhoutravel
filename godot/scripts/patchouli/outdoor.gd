extends Node3D
## Adapter for the existing open-world combat controller. It is intentionally
## lazy and does not register any extra input/UI until a book has been learned.
const Folio = preload("res://scripts/patchouli/folio.gd")
const FONT = preload("res://scripts/patchouli/Voile.otf")
var caster: Folio
var overlay: CanvasLayer
var card: Control
var combat: Node
var stage: Node
var study: RefCounted
var timer := 0.0
var scale_ui := 1.0

func _ready() -> void:
	set_process_input(false)

func reset() -> void:
	if caster: caster.reset()
	if overlay: overlay.hide()
	set_process_input(false)

func _can_see() -> bool:
	return is_instance_valid(stage) and not stage.paused and not stage.suspended and not stage.dialogue_active and not stage.overview and stage.cinematic<=0 and not is_instance_valid(stage.mansion_visit) and combat._enabled

func _init_view() -> void:
	caster = Folio.new()
	add_child(caster)
	overlay = CanvasLayer.new()
	overlay.layer = 9
	add_child(overlay)
	card = Control.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(card)
	card.draw.connect(_paint)
	get_viewport().size_changed.connect(_resize)
	_resize()

func _resize() -> void:
	var size := get_viewport().get_visible_rect().size
	scale_ui = minf(size.x/930.0, size.y/540.0)
	card.size = Vector2(228,44)
	card.position = Vector2((size.x-228*scale_ui)/2, size.y-116*scale_ui)
	card.scale = Vector2.ONE * scale_ui

func _paint() -> void:
	if not study or study.selected < 0: return
	var skin := "classic"
	var touch_ui := false
	if is_instance_valid(stage):
		touch_ui = bool(stage.get("mobile")) or bool(stage.get("_native_ui"))
		var bridge: Variant = stage.get("api")
		if bridge != null and bridge.get("ui_theme") != null:
			skin = str(bridge.get("ui_theme"))
	var bg := Color("#152e27e8")
	var border := Color("#ccad6a")
	var tab_bg := Color("#223b34f0")
	var title_col := Color("#fff0cf")
	var sub_col := Color("#f0d89a")
	var tab_col := Color("#fff0cf")
	var bw := 1.5
	match skin:
		"note":
			bg = Color("#f2ebd9f2")
			border = Color("#2f2620")
			tab_bg = Color("#e2d6bcf5")
			title_col = Color("#2f2620")
			sub_col = Color("#6b5239")
			tab_col = Color("#2f2620")
			bw = 2.0
		"wa":
			bg = Color("#f4ecd9f2")
			border = Color("#B8372B")
			tab_bg = Color("#B8372Bf5")
			title_col = Color("#241812")
			sub_col = Color("#8f2c22")
			tab_col = Color("#F4ECD9")
			bw = 2.0
		"stg":
			bg = Color("#0d1838d8")
			border = Color("#ffffff88")
			tab_bg = Color("#1b2c59e0")
			title_col = Color("#fff8ec")
			sub_col = Color("#ffe28a")
			tab_col = Color("#fff8ec")
			bw = 1.0
	card.draw_rect(Rect2(0,0,228,44),bg)
	card.draw_rect(Rect2(169,0,59,44),tab_bg)
	card.draw_rect(Rect2(0,0,228,44),border,false,bw)
	card.draw_line(Vector2(169,0),Vector2(169,44),border,bw)
	card.draw_string(FONT,Vector2(1,19),study.BOOKS[study.selected],HORIZONTAL_ALIGNMENT_CENTER,166,15,title_col)
	var detail := "%.1f 秒" % study.cooldown if study.cooldown>0 else (("施放 · %d P" if touch_ui else "K  施放  %d P") % study.cost())
	card.draw_string(FONT,Vector2(1,37),detail,HORIZONTAL_ALIGNMENT_CENTER,166,13,sub_col)
	card.draw_string(FONT,Vector2(170,28),"换书" if touch_ui else "U 换",HORIZONTAL_ALIGNMENT_CENTER,56,15,tab_col)

func _input(event: InputEvent) -> void:
	if not overlay.visible or not _can_see(): return
	var key := 0
	if event is InputEventKey and event.pressed and not event.echo: key = event.keycode
	elif (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed:
		if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION: return
		if not card.get_global_rect().has_point(event.position): return
		key = KEY_U if event.position.x - card.position.x > 169 * scale_ui else KEY_K
	if key not in [KEY_U,KEY_K]: return
	get_viewport().set_input_as_handled()
	if key == KEY_U:
		study.cycle()
		card.queue_redraw()
		return
	if combat.mode != "idle" or combat.is_frozen() or stage.pilot.is_summoning() or stage.tour_running: return
	if stage.get("chests") != null and stage.chests.is_locking_player(): return
	if not study.pay(combat):
		if study.cooldown <= 0 and stage.api: stage.api.message("灵力不足")
		return
	combat._refresh_muzzle(0.0)
	combat.pulse = 1.0
	combat.peaceful = 0.0
	combat.presence = 1.0
	caster.start(study.selected,combat.muzzle.origin,combat._aim_point(),false)
	combat._sound("book")
	combat._notify()
	card.queue_redraw()

func _impact(a: Vector3, b: Vector3, _radius: float, damage: int) -> bool:
	var hit: Dictionary = combat._trace_segment(a,b)
	if hit.is_empty(): return false
	combat._hit(hit, damage)
	return true

func advance(dt: float) -> void:
	combat = get_parent()
	stage = combat.stage
	study = stage.pack.study
	if study.learned == 0 or not _can_see():
		if overlay and overlay.visible: reset()
		return
	if not caster: _init_view()
	overlay.show()
	set_process_input(true)
	study.cooldown = maxf(0.0, study.cooldown-dt)
	timer -= dt
	if timer <= 0.0:
		card.queue_redraw()
		timer = 0.1
	caster.advance(dt, _impact)
