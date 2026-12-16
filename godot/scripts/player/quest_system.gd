extends Node3D
## Extensible Main & Side Quest System + 3D World Guidance Beacon (v0.21.0+).
## To add future main or side quests, append an entry to _evaluate_all().

var stage: Node
var _beacon_root := Node3D.new()
var _beacon_pillar := MeshInstance3D.new()
var _beacon_gem := MeshInstance3D.new()
var _beacon_label := Label3D.new()
var _clock := 0.0

func _ready() -> void:
	add_child(_beacon_root)
	# Tall translucent golden guidance pillar visible from afar
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.55
	cyl.bottom_radius = 1.45
	cyl.height = 68.0
	cyl.radial_segments = 16
	_beacon_pillar.mesh = cyl
	_beacon_pillar.position.y = 34.0
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pmat.albedo_color = Color(1.0, 0.85, 0.36, 0.20)
	_beacon_pillar.material_override = pmat
	_beacon_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon_root.add_child(_beacon_pillar)

	# Rotating golden star diamond
	_beacon_gem.mesh = preload("res://scripts/boss/cirno_pose.gd").crystal()
	_beacon_gem.scale = Vector3.ONE * 1.15
	_beacon_gem.position.y = 6.5
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.albedo_color = Color("#fff2b2")
	gmat.emission_enabled = true
	gmat.emission = Color(1.0, 0.82, 0.25)
	gmat.emission_energy_multiplier = 2.4
	_beacon_gem.material_override = gmat
	_beacon_gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon_root.add_child(_beacon_gem)

	# Floating world label showing tracked quest & live distance
	_beacon_label.font = preload("res://scripts/mobile/NativeHud.otf")
	_beacon_label.font_size = 56
	_beacon_label.outline_size = 11
	_beacon_label.pixel_size = 0.015
	_beacon_label.position.y = 10.5
	_beacon_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_beacon_label.no_depth_test = true
	_beacon_label.modulate = Color("#ffe78c")
	_beacon_label.outline_modulate = Color("#241708")
	_beacon_root.add_child(_beacon_label)
	_beacon_root.hide()

func configure(world: Node) -> void:
	stage = world

func _cirno_pos() -> Vector3:
	if stage != null and stage.combat != null and stage.combat.encounter != null:
		var enc: Node = stage.combat.encounter
		if enc.home != Vector3.ZERO:
			return enc.home
	if stage != null and stage.geo != null:
		var bank: Vector2 = stage.geo.lake_spawn
		return Vector3(bank.x - 12.0, 4.3, bank.y - 58.0)
	return Vector3(-12.0, 4.3, -58.0)

func _rumia_shore_pos() -> Vector3:
	if stage != null and stage.combat != null and stage.combat.rumia != null:
		var r: Node = stage.combat.rumia
		if r.routine.shore != Vector3.ZERO:
			return r.routine.shore
	if stage != null and stage.geo != null:
		var x: float = stage.geo.lake_spawn.x + 4.0
		return stage.geo.point(Vector2(x, stage.geo.shore_z(x) + 2.8)) + Vector3.UP * 1.25
	return Vector3.ZERO

func _rumia_forest_pos() -> Vector3:
	if stage != null and stage.combat != null and stage.combat.rumia != null:
		var r: Node = stage.combat.rumia
		if r.routine.forest != Vector3.ZERO:
			return r.routine.forest
	if stage != null and stage.geo != null:
		var spawn: Vector2 = stage.geo.forest_entry
		var forward := spawn.direction_to(stage.geo.trail.sample_baked(42.0))
		var p: Vector3 = stage.geo.point(spawn + forward * 46.0)
		p.y += 20.0
		return p
	return Vector3.ZERO

func _aya_pos() -> Vector3:
	if stage != null and stage.get("aya_story") != null:
		return stage.aya_story.home
	return Vector3(-5322.0, 260.0, -4924.0)

func _evaluate_all() -> Array:
	var flags: Dictionary = stage.pack.quest_flags if stage != null else {}
	var cirno_done: bool = flags.get("cirno_defeated", false) == true
	var rumia_met: bool = stage.pack.rumia_met_day if stage != null else false
	var rumia_done: bool = flags.get("rumia_defeated", false) == true
	var aya_met: bool = flags.get("aya_met", false) == true
	var aya_done: bool = flags.get("aya_defeated", false) == true
	var apos := _aya_pos()
	var met_meiling := bool(flags.get("meiling_met", false))
	var won_meiling := bool(flags.get("meiling_defeated", false))
	var entered := bool(flags.get("scarlet_interior_visited", false))
	var front := Vector3(370.0, 0.0, -1860.78)
	if stage != null and stage.has_method("scarlet_front_door"):
		front = stage.scarlet_front_door()
	var mpos := front
	if not won_meiling and stage != null and stage.get("meiling_story") != null and stage.meiling_story.home != Vector3.ZERO:
		mpos = stage.meiling_story.home

	var cpos := _cirno_pos()
	var r_shore := _rumia_shore_pos()
	var r_forest := _rumia_forest_pos()
	var r_target: Vector3 = r_forest if rumia_met else r_shore
	var r_loc: String = "魔法森林入口上空（午夜）" if rumia_met else "雾之湖南岸（白天看湖处）"
	var r_summary: String = "已查明露米娅的异变异动" if rumia_done else ("【午夜】前往魔法森林入口上空迎战露米娅" if rumia_met else "【白天】先去雾之湖南岸与露米娅对话")
	var r_time: String = "已完成" if rumia_done else ("当前需在【午夜】前往魔法森林入口触发战斗" if rumia_met else "隔日白天在雾之湖南岸对话，之后才能在午夜开战")

	var list: Array = [
		{
			"id": "main_anomaly_cirno",
			"category": "main",
			"chapter": "主线 · 调查异变 · 其一",
			"title": "雾之湖的躁动妖精 · 琪露诺",
			"short_title": "其一 · 琪露诺",
			"summary": "已制服雾之湖的琪露诺" if cirno_done else "前往雾之湖湖面调查躁动的琪露诺",
			"description": "魔法森林中出现了混乱的魔力流动，一场异变正在幻想乡悄然蔓延。雾之湖方向传来异常凛冽的寒气，先骑上扫把飞往雾之湖，找到琪露诺一探究竟吧！",
			"location": "雾之湖 · 湖面中央",
			"time_hint": "隔日白天在湖面活动，午夜离开",
			"reward": "琪露诺的冰晶（可在魔法阵/炼药台领悟冰锥魔法）",
			"status": "completed" if cirno_done else "active",
			"target": [roundi(cpos.x), roundi(cpos.y), roundi(cpos.z)],
			"steps": [
				{"text": "前往雾之湖湖面寻找琪露诺并触发剧情", "done": cirno_done},
				{"text": "在雾之湖击败琪露诺并调查异变气息", "done": cirno_done},
			],
		},
		{
			"id": "main_anomaly_rumia",
			"category": "main",
			"chapter": "主线 · 调查异变 · 其二",
			"title": "宵暗中的森林妖怪 · 露米娅",
			"short_title": "其二 · 露米娅",
			"summary": r_summary,
			"description": "连平时迷迷糊糊的宵暗妖怪露米娅也受到异变影响变得躁动起来。她每隔一天到湖南岸看湖，每晚都会去森林。先在【白天】结识她，再到魔法森林入口上空等她发起【午夜】挑战！进入最终阶段后视野会缩至周围 1 米，撑过 30 秒即可获胜。",
			"location": r_loc,
			"time_hint": r_time,
			"reward": "宵暗结晶（可在魔法阵/炼药台领悟宵暗月光弹）",
			"status": "completed" if rumia_done else "active",
			"target": [roundi(r_target.x), roundi(r_target.y), roundi(r_target.z)],
			"steps": [
				{"text": "【白天】前往雾之湖南岸与露米娅对话", "done": rumia_met or rumia_done},
				{"text": "【午夜】前往魔法森林入口上空击败露米娅", "done": rumia_done},
			],
		},
		{
			"id": "main_anomaly_aya",
			"category": "main",
			"chapter": "主线 · 调查异变 · 其三",
			"title": "妖怪之山的疾风记者 · 射命丸文",
			"short_title": "其三 · 射命丸文",
			"summary": "已说服射命丸文并取得山顶异变线索" if aya_done else ("白天在妖怪之山迎战射命丸文" if aya_met else "前往妖怪之山北面入口空域遭遇射命丸文"),
			"description": "妖怪之山方向同样刮起了携带混乱魔力的怪风。作为天狗哨兵兼幻想乡记者的射命丸文正守在妖怪之山北面入口空域，一边取材拍照一边拦下闯入者。先飞往妖怪之山北岭魔法阵外侧空域与她碰面吧！",
			"location": "妖怪之山 · 北面入口空域",
			"time_hint": "仅在白天出现在妖怪之山，黄昏离开",
			"reward": "天狗疾风羽（可在魔法阵炼药领悟风符「疾风红叶刃」）",
			"status": "completed" if aya_done else "active",
			"target": [roundi(apos.x), roundi(apos.y), roundi(apos.z)],
			"steps": [
				{"text": "前往妖怪之山北面入口空域触发射命丸文剧情", "done": aya_met or aya_done},
				{"text": "在天狗风壁结界中击败射命丸文", "done": aya_done},
			],
		},
	]
	list.append({
		"id": "main_anomaly_meiling", "category": "main", "chapter": "主线 · 调查异变 · 其四",
		"title": "虹彩门番 · 红美铃", "short_title": "其四 · 红美铃",
		"summary": "已经进入红魔馆，继续调查馆中线索" if entered else ("沿庭院通向主楼，推开红魔馆正门" if won_meiling else "前往雾之湖北岸，向红美铃打听异变"),
		"description": "取得射命丸文的线索后，顺着雾之湖北岸前往红魔馆。说服门番红美铃后，穿过庭院，从主楼正门进入红魔馆。",
		"location": "雾之湖畔 · 红魔馆", "time_hint": "全天均可从正门进入" if won_meiling else "红美铃午夜离岗，黎明返回", "reward": "华彩乱战",
		"status": "completed" if entered else ("active" if aya_done or won_meiling else "locked"),
		"target": [roundi(mpos.x), roundi(mpos.y), roundi(mpos.z)],
		"steps": [{"text": "与红美铃对话", "done": met_meiling or won_meiling}, {"text": "在虹彩结界中击败红美铃", "done": won_meiling}, {"text": "从主楼正门进入红魔馆", "done": entered}],
	})
	return list

func active_quest() -> Dictionary:
	var all := _evaluate_all()
	var tid: String = stage.pack.tracked_quest if stage != null else "main_anomaly_cirno"
	for q_v: Variant in all:
		var q: Dictionary = q_v
		if str(q.id) == tid and str(q.status) != "completed":
			return q
	for q_v: Variant in all:
		var q: Dictionary = q_v
		if str(q.status) == "active":
			if stage != null:
				stage.pack.tracked_quest = str(q.id)
			return q
	return all[0] if not all.is_empty() else {}

func snapshot() -> Dictionary:
	var all := _evaluate_all()
	var cur := active_quest()
	var completed_main := 0
	var total_main := 0
	for q_v: Variant in all:
		var q: Dictionary = q_v
		if str(q.category) == "main":
			total_main += 1
			if str(q.status) == "completed":
				completed_main += 1
	return {
		"tracked": str(cur.get("id", "")),
		"main_done": completed_main,
		"main_total": total_main,
		"quests": all,
		"active": cur,
	}

func radar_entry() -> Array:
	var cur := active_quest()
	if cur.is_empty() or str(cur.get("status", "")) == "completed":
		return []
	var tgt: Variant = cur.get("target", [])
	if tgt is Array and tgt.size() >= 3:
		return [[int(tgt[0]), int(tgt[2]), 5]]
	return []

func on_flag_changed(flag: String) -> void:
	if stage == null:
		return
	if flag == "cirno_defeated":
		if not stage.pack.quest_flags.get("rumia_defeated", false):
			stage.pack.tracked_quest = "main_anomaly_rumia"
			if stage.api:
				stage.api.message("★ 主线「调查异变 · 其一：琪露诺」达成！已切换指引至「其二：露米娅」")
	elif flag == "rumia_defeated":
		if not stage.pack.quest_flags.get("aya_defeated", false):
			stage.pack.tracked_quest = "main_anomaly_aya"
			if stage.api:
				stage.api.message("★ 主线「调查异变 · 其二：露米娅」达成！已切换指引至「其三：射命丸文」")
		elif stage.api:
			stage.api.message("★ 主线「调查异变 · 其二：露米娅」达成！当前异变线索已查明")
	elif flag == "aya_defeated":
		if stage.api:
			stage.api.message("★ 主线「调查异变 · 其三：射命丸文」达成！妖怪之山山顶的真相已近在眼前")

func step(dt: float, player_pos: Vector3, boss_active: bool) -> void:
	if stage == null:
		return
	_clock += dt
	var cur := active_quest()
	if cur.is_empty() or str(cur.get("status", "")) == "completed" or boss_active:
		_beacon_root.hide()
		return
	var tgt: Variant = cur.get("target", [])
	if not (tgt is Array) or tgt.size() < 3:
		_beacon_root.hide()
		return
	var pos := Vector3(float(tgt[0]), float(tgt[1]), float(tgt[2]))
	var dist := Vector2(player_pos.x - pos.x, player_pos.z - pos.z).length()
	if dist < 11.0:
		_beacon_root.hide()
		return
	_beacon_root.show()
	_beacon_root.position = Vector3(pos.x, maxf(pos.y, 1.2), pos.z)
	_beacon_gem.rotation.y += dt * 1.9
	_beacon_gem.position.y = 6.5 + 0.6 * sin(_clock * 2.4)
	var dist_str := "%.1f km" % (dist / 1000.0) if dist >= 1000.0 else "%d m" % roundi(dist)
	_beacon_label.text = "★ %s\n%s · %s" % [str(cur.get("short_title", "主线目标")), str(cur.get("location", "")), dist_str]
	_beacon_label.pixel_size = clampf(dist * 0.00028, 0.014, 0.095)
