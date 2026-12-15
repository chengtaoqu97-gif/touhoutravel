extends ColorRect
## Shared rematch menu for Web, keyboard and touch. Chat reuses the galgame overlay.
signal chosen(action: String, tier: int)
const UI = preload("res://scripts/ui/journey_style.gd")
const GATE_FONT := preload("res://scripts/mobile/GateUI.otf")
const NAMES := {"cirno":"琪露诺", "rumia":"露米娅", "aya":"射命丸文", "meiling":"红美铃"}
const PLACES := {"cirno":"雾之湖", "rumia":"暮色巡游", "aya":"妖怪之山", "meiling":"红魔馆正门"}
const INVITES := {
	"cirno":"要和最强的我比一场吗？这次才不会输呢！",
	"rumia":"你又路过啦。今天想说说话，还是玩弹幕？",
	"aya":"哎呀呀，又见面了。这次写新闻，还是写战报？",
	"meiling":"是魔理莎呀。规规矩矩切磋可以，借书还是得先问帕秋莉大人。"
}
const MOODS := {"cirno":Color("#91dcff"), "rumia":Color("#eab3fb"), "aya":Color("#ffaf8d"), "meiling":Color("#a5efd2")}
const CHAT := {
	"cirno":[
		[
			["cirno","smile","我冻了一根湖心冰棒，足足有一根扫帚那么长！"],
			["marisa","normal","那你打算从哪头开始吃？"],
			["cirno","blush","……这个嘛，最强是不用操心这种小事的！"]
		],
		[
			["cirno","talk","湖面那只青蛙今天赢了我三次。"],
			["marisa","smile","你们比了什么？"],
			["cirno","angry","比谁先跳进水里！它每次都抢跑啦！"]
		]
	],
	"rumia":[
		[
			["rumia","smile","把手伸进黑暗里，连自己的手指也数不清呢。"],
			["marisa","normal","那就别在黑暗里分点心，会少一块哦。"],
			["rumia","talk","是这样吗？难怪总觉得最后一块更好吃。"]
		],
		[
			["rumia","talk","晚上散步时，星星看起来好像一直在跟着我。"],
			["marisa","smile","看在它们这么勤快的份上，你也偶尔等等它们吧。"],
			["rumia","smile","嗯，那我在湖边多待一会儿。"]
		]
	],
	"aya":[
		[
			["aya","talk","你觉得《深夜飞行的魔法使》够不够做头条？"],
			["marisa","normal","添一句『记得戴帽子』吧。山风比你还爱拿东西。"],
			["aya","smile","很好，那就叫《山风盗帽！魔法使亲述惊魂一夜》！"]
		],
		[
			["aya","talk","刚刚的云影很漂亮，可惜等我取出笔记，已经飞走了。"],
			["marisa","smile","原来你也有追不上的东西啊。"],
			["aya","smile","我追得上云。截稿日会不会追得上我，就不好说了。"]
		]
	],
	"meiling":[
		[
			["meiling","normal","练站桩最怕心急。你先试试，把脚下的地面当成不会飞的扫帚。"],
			["marisa","smile","不会飞？那就更得练到它飞起来了，Daze！"],
			["meiling","smile","那你可别把红砖也带上天，维修的活儿最后还得落到我头上。"]
		],
		[
			["meiling","blush","我今天可是从早到晚都睁着眼值岗。……咲夜小姐没在你后面吧？"],
			["marisa","smile","没呢。不过你刚刚又把帽子压到了眼睛上。"],
			["meiling","speechless","那是用听觉巡逻！门番也是会换着法子修行的。"]
		]
	]
}

var boss_id := ""
var choosing := false
var card: VBoxContainer
var actions: VBoxContainer
var heading: Label
var intro: Label

func _ready() -> void:
	color = Color("#07182694")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	var accent: Color = MOODS[boss_id]
	var box := UI.panel(Color("#122835f5"), Color(accent,.9))
	box.set_content_margin_all(22)
	frame.add_theme_stylebox_override("panel",box)
	center.add_child(frame)
	card = UI.column(frame,8)
	card.custom_minimum_size.x = 334
	var place := UI.label(card,PLACES[boss_id]+"   ／   相遇",15,accent)
	heading = UI.label(card,NAMES[boss_id],37,UI.CREAM,true)
	intro = UI.label(card,"",17)
	if boss_id=="meiling":
		place.add_theme_font_override("font",GATE_FONT)
		intro.add_theme_font_override("font",GATE_FONT)
		heading.add_theme_font_override("font",GATE_FONT)
	intro.custom_minimum_size.x = 334
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	actions = UI.column(card,9)
	_render(false)

func _render(difficulty: bool) -> void:
	choosing = difficulty
	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()
	heading.text = "选择难度" if difficulty else NAMES[boss_id]
	intro.text = "从熟悉的弹幕，到更密集的符卡。" if difficulty else INVITES[boss_id]
	if difficulty:
		_add("普通   ·   原版弹幕",_choose.bind("fight",1),true)
		_add("困难   ·   2 倍血量 / 1.5 倍弹幕",_choose.bind("fight",2))
		_add("最高   ·   3 倍血量 / 2 倍弹幕",_choose.bind("fight",3))
		UI.label(actions,"最高难度：特殊攻击 ×2，施放间隔缩短 25%。",15,MOODS[boss_id])
		_add("返回",_render.bind(false))
	else:
		_add("再战",_render.bind(true),true)
		_add("闲聊",_choose.bind("chat"))
		_add("离开",_choose.bind("leave"))

func _add(caption: String, action: Callable, preferred := false) -> void:
	var button := UI.button(actions,caption,action,preferred,54,18)
	button.add_theme_stylebox_override("focus",UI.panel(Color.TRANSPARENT,Color("#fff4ce")))

func _choose(action: String, tier := 0) -> void:
	chosen.emit(action, tier)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if choosing: _render(false)
		else: _choose("leave")

static func chat_lines(who: String, index: int) -> Array:
	var scripts: Array = CHAT[who]
	var result: Array = []
	for entry: Array in scripts[posmod(index,scripts.size())]:
		var actor_id: String = str(entry[0])
		result.append({"side":"left" if actor_id == "marisa" else "right",
			"char":actor_id, "name":NAMES.get(actor_id,"雾雨魔理莎"),
			"expr":entry[1], "text":entry[2]})
	return result
