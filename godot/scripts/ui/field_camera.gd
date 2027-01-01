extends Control
## One viewfinder for native and Web. The photographed world stays frozen while composing.
signal closed
const UI = preload("res://scripts/ui/journey_style.gd")
const Inventory = preload("res://scripts/player/flight_inventory.gd")
const CameraModel = preload("res://scripts/player/tengu_camera.gd")
var stage: Node
var camera: Camera3D
var old_transform: Transform3D
var old_fov: float
var old_near: float
var old_cull: int
var was_visible: bool
var unlocked := false
var selfie := false
var expression := 0
var raised := false
var yaw := 0.
var pitch := 0.
var zoom := 1.
var busy := false
var prop := Node3D.new()
var face_frame := Transform3D.IDENTITY
var top := HBoxContainer.new()
var choices := VBoxContainer.new()
var sides := VBoxContainer.new()
var note: Label
var timer := Timer.new()
var tears: Array[MeshInstance3D] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	camera = stage.cam
	old_transform = camera.global_transform
	old_fov = camera.fov
	old_near = camera.near
	old_cull = camera.cull_mask
	was_visible = stage.pilot.view_pivot.visible
	unlocked = stage.pack.amounts[Inventory.TENGU_CAMERA] > 0
	camera.near = .035
	CameraModel.decorate(prop)
	stage.add_child(prop)
	prop.hide()
	for sign_x in [-1.,1.]:
		var tear := MeshInstance3D.new()
		var droplet := SphereMesh.new()
		droplet.radius = .005
		droplet.height = .017
		var water := StandardMaterial3D.new()
		water.albedo_color = Color("#a3e9ff")
		water.roughness = .08
		water.emission_enabled = true
		water.emission = Color("#367798")
		droplet.material = water
		tear.mesh = droplet
		tear.hide()
		tear.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage.add_child(tear)
		tears.append(tear)
	for row in [top,choices,sides]:
		row.add_theme_constant_override("separation",6)
		add_child(row)
	UI.button(sides,"＋",_zoom.bind(.15),false,43,21)
	UI.button(sides,"快门",_shutter,true,65,20)
	UI.button(sides,"－",_zoom.bind(-.15),false,43,21)
	note = UI.label(self,"",16)
	note.add_theme_color_override("font_outline_color",UI.INK)
	note.add_theme_constant_override("outline_size",5)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer.one_shot = true
	timer.timeout.connect(func(): note.hide())
	add_child(timer)
	resized.connect(_layout)
	_switch(false)
	_message("拖动调整角度")
	call_deferred("_layout")

func _layout() -> void:
	top.position = Vector2(26,19)
	sides.position = Vector2(size.x-sides.size.x-24.,(size.y-sides.size.y)*.5)
	choices.position = Vector2((size.x-choices.size.x)*.5,size.y-choices.size.y-16.)
	note.size = Vector2(size.x,32)
	note.position = Vector2(0.,size.y-choices.size.y-56.)

func _message(text: String) -> void:
	note.text = text
	note.show()
	timer.start(2.3)

func _update_controls() -> void:
	for row in [top,choices]:
		for node in row.get_children():
			row.remove_child(node)
			node.queue_free()
		row.size = Vector2.ZERO
	UI.button(top,"返回",_leave,false,44,17)
	UI.button(top,"风景",_switch.bind(false),not selfie,44,17)
	UI.button(top,"自拍",_switch.bind(true),selfie,44,17)
	choices.visible = selfie
	if selfie:
		var labels: Array = stage.face.PHOTO_LABELS
		var expr_row := HBoxContainer.new()
		expr_row.alignment = BoxContainer.ALIGNMENT_CENTER
		expr_row.add_theme_constant_override("separation",6)
		var expr_row2 := HBoxContainer.new()
		expr_row2.alignment = BoxContainer.ALIGNMENT_CENTER
		expr_row2.add_theme_constant_override("separation",6)
		choices.add_child(expr_row)
		choices.add_child(expr_row2)
		for i in labels.size():
			var target_row := expr_row if i < 6 else expr_row2
			UI.button(target_row,String(labels[i]),_expression.bind(i),expression==i,36,15)
		UI.button(expr_row2,"剪刀手·胸前",_raise.bind(false),not raised,36,15)
		UI.button(expr_row2,"剪刀手·头左上",_raise.bind(true),raised,36,15)
	top.reset_size()
	sides.reset_size()
	choices.reset_size()
	_layout()
	call_deferred("_layout")

func _switch(next: bool) -> void:
	if next and not unlocked:
		_message("击败射命丸文后，拾取天狗的相机")
		return
	selfie = next
	yaw = 0.
	pitch = 0.
	zoom = 1.
	stage.pilot.view_pivot.visible = selfie
	prop.visible = selfie
	camera.cull_mask = old_cull | stage.pilot.RIDER_LAYER
	if selfie: _pose()
	else:
		for tear in tears: tear.hide()
	_update_controls()
	_frame()

func _expression(index: int) -> void:
	expression = index
	_pose()
	_update_controls()

func _raise(value: bool) -> void:
	raised = value
	_pose()
	_update_controls()

func _pose() -> void:
	face_frame = stage.pilot.rider_visual.pose_selfie(raised,prop)
	stage.face.pose_photo(expression)
	for i in tears.size():
		tears[i].visible = expression==2
		tears[i].global_position = face_frame*Vector3(-.052 if i==0 else .052,-.021,.079)

func _zoom(step: float) -> void:
	zoom = clampf(zoom+step,.7,2.2)
	_frame()

func _frame() -> void:
	if selfie:
		camera.fov = 44./zoom
		var center := face_frame*Vector3(.0,-.028,.027)
		var offset := Vector3(.0,.025,.91).rotated(Vector3.UP,yaw).rotated(Vector3.RIGHT,pitch)
		camera.global_position = center+face_frame.basis*offset
		camera.look_at(center,face_frame.basis.y)
	else:
		camera.fov = 67./zoom
		var basis := Basis(Vector3.UP,yaw)*old_transform.basis*Basis(Vector3.RIGHT,pitch)
		camera.global_transform = Transform3D(basis,old_transform.origin)

func _gui_input(event: InputEvent) -> void:
	if busy: return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw -= event.relative.x*.004
		pitch -= event.relative.y*.004
		if selfie: yaw = clampf(yaw,-.78,.78)
		pitch = clampf(pitch,-.34,.25) if selfie else clampf(pitch,-1.3,1.3)
		_frame()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP: _zoom(.15)
		if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: _zoom(-.15)

func _input(event: InputEvent) -> void:
	if busy: return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_leave()

func _shutter() -> void:
	if busy: return
	busy = true
	hide()
	var ok: bool = await stage._save_photo()
	show()
	busy = false
	_message(("留影已保存 · 在手记中查看" if stage._native_ui else "留影已保存") if ok else "保存失败")

func _leave() -> void:
	if busy: return
	stage.pilot.view_pivot.visible = was_visible
	stage.face.end_photo()
	prop.queue_free()
	for tear in tears: tear.queue_free()
	camera.global_transform = old_transform
	camera.near = old_near
	camera.cull_mask = old_cull
	camera.fov = old_fov
	closed.emit()
