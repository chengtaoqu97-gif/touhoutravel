extends ColorRect
## Shared by the title (load/start) and both versions of Settings (save as).
const UI = preload("res://scripts/ui/journey_style.gd")
signal chosen(slot: int)
signal cancelled
var writing := false
var summary: Array
var pending := 0
var buttons: Array[Button] = []
var note: Label
var services: Node

func _ready() -> void:
	services = get_node("/root/Voyage")
	color = Color("#061c26ae")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	var box := UI.panel(Color("#103135f5"),Color("#ffd88995"))
	box.set_content_margin_all(26)
	frame.add_theme_stylebox_override("panel",box)
	center.add_child(frame)
	var col := UI.column(frame,11)
	col.custom_minimum_size.x = 434
	UI.label(col, "保存旅程" if writing else "选择存档", 30, UI.GOLD, true)
	note = UI.label(col, "选择存档后自动保存至该档位" if writing else "选择空档位开始新旅程", 16)
	summary = services.info()
	for slot in range(1,4):
		var btn := UI.button(col,_name_for(slot),_choose.bind(slot),slot==services.active,65,18)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		buttons.append(btn)
	UI.button(col, "返回", cancelled.emit, false,45,17)

func _name_for(slot: int) -> String:
	var record: Variant = summary[slot-1]
	var detail := "空档位"
	if record is Dictionary and not record.is_empty():
		var stamp := int(record.get("saved_at",0))
		detail = "已有存档"
		if stamp>0:
			var zone := int(Time.get_time_zone_from_system().bias)*60
			detail = Time.get_datetime_string_from_unix_time(stamp+zone,true).left(16)
		if record.get("unreadable",false): detail = "读取失败"
	return "  0%d    /    %s%s" % [slot,detail,"    ·    当前" if slot==services.active else ""]

func _choose(slot: int) -> void:
	var record: Variant = summary[slot-1]
	if record is Dictionary and record.get("unreadable",false):
		note.text = "读取失败，请选择其他档位"
		return
	if writing and record is Dictionary and not record.is_empty() and pending != slot:
		pending = slot
		note.text = "再点一次确认覆盖存档 %d" % slot
		for i in buttons.size():
			buttons[i].text = _name_for(i+1) if i+1!=slot else "  0%d    /    确认覆盖" % slot
		return
	chosen.emit(slot)
