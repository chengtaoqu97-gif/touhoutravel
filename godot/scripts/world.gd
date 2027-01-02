extends Node3D

signal android_stage(label: String)
signal android_ready

var android_recovery := false
var _memory_pressure := false
var _web_handheld := false

const Geography = preload("res://scripts/env/landscape.gd")
const Habitat = preload("res://scripts/env/habitat.gd")
const Nature = preload("res://scripts/env/nature.gd")
const Shrine = preload("res://scripts/env/shrine.gd")
const Inventory = preload("res://scripts/player/flight_inventory.gd")
const Pilot = preload("res://scripts/player/broom_flight.gd")
const Face = preload("res://scripts/player/marisa_face.gd")
const GoldTrail = preload("res://scripts/player/broom_gold_trail.gd")
const RiderScene = preload("res://rider/marisa_rider.tscn")
const Props = preload("res://scripts/env/flight_props.gd")
const Lighting = preload("res://scripts/env/day_lighting.gd")
const Terrain = preload("res://scripts/env/atlas_terrain.gd")
const RegionalForest = preload("res://scripts/env/regional_forest.gd")
const ScarletVisit = preload("res://scripts/interior/scarlet_visit.gd")
const ScarletEstate = preload("res://scripts/env/scarlet_exterior.gd")
const SunField = preload("res://scripts/env/sun_field.gd")
const Precinct = preload("res://scripts/env/moon_precinct.gd")
const HumanVillage = preload("res://scripts/env/human_village.gd")
const Water = preload("res://scripts/env/atlas_water.gd")
const FlightAtmosphere = preload("res://scripts/env/flight_atmosphere.gd")
const FlightGrass = preload("res://scripts/env/flight_grass.gd")
const FlightSpray = preload("res://scripts/env/flight_spray.gd")
const TeleportShrines = preload("res://scripts/env/teleport_shrines.gd")
const AyaStory = preload("res://scripts/boss/aya_story.gd")
const MeilingStory = preload("res://scripts/boss/meiling_story.gd")
const WorldChests = preload("res://scripts/env/world_chests.gd")
const SummerMusic = preload("res://audio/summer_music.gd")
const TouhouSfx = preload("res://audio/touhou_sfx.gd")
const RhythmMode = preload("res://scripts/rhythm/mode.gd")
const BossVisit = preload("res://scripts/ui/boss_visit.gd")
const VisualBudget = preload("res://scripts/env/visual_budget.gd")
const RIDGE_GATES := [
	Vector3(-5370,1620,-4095), Vector3(-5370,1980,-4504), Vector3(-5370,1660,-4920),
]
const GATE_RADIUS := 113.0
const MODEL_CLEARANCE := .56
const COTTAGE_OFFSET := Vector2(12.,-17.)
const CAMP_OFFSETS := [Vector2(-6.9,6.8),Vector2(5.9,4.7)]
const LAKE_RADII = Vector2(700,820)


var api: Object
var callback: JavaScriptObject
var region := "forest"
var low := false
var mobile := false
var sensitivity := 1.0
var suspended := false
var paused := false
var rhythm: RhythmMode
var dialogue_active := false
var _dialogue_id := ""
var cam := Camera3D.new()
var lighting := Lighting.new()
var geo := Geography.new()
var combat := preload("res://scripts/combat/marisa_combat.gd").new()
var shrine_lights: Array[OmniLight3D] = []
var hakurei_woodland := PackedVector3Array()
var speed_mode:=0
var touch_turn:=Vector2.ZERO
var sim_accum:=0.0
var regional: RegionalForest
var terrain_tiles: Terrain
var tour_running:=false
var tour_offset:=0.0
var tour_time:=0.0
var tour_direction:=1.0
var tour_entry:=Vector3.ZERO
var last_low:=false
var position_tick:=0.0
var dust:CPUParticles3D
var lighting_preview:=-1
var land: Node3D
var nature: Nature
var shrine: Shrine
var scarlet: ScarletEstate
var village: HumanVillage
var sunfield: SunField
var new_sites: Array[Precinct]=[]
var mansion_visit: ScarletVisit
var boot_render_pending := false
var resume_mansion := false
var resume_room := "mansion"
var world_day := 0
var _parked_children := {}
var _parked_viewports := {}
var _flight_blur := 0.0
var _flight_blur_center := Vector2(0.5, 0.47)
var rng := RandomNumberGenerator.new()
var drops_rng := RandomNumberGenerator.new()
var items: Array[Dictionary] = []
var places: Array[Dictionary] = []
var frogs: Array[Dictionary] = []
var fishes: Array[Dictionary] = []
var fruit_trees: Array[Vector3] = []
var selected := {}
var prompt := ""
var rest_save_elapsed := 0.0
var world_time := Lighting.Clock.INITIAL_TIME
var elapsed := 0.0
var hint_tick := 0.0
var frog_tick := 0.0
var touch_move := Vector2.ZERO
var touch_rise := 0.0
var drag := false
var pilot := Pilot.new()
var motion_traces := preload("res://scripts/env/motion_traces.gd").new()
var breath_meter := preload("res://scripts/ui/breath_meter.gd").new()
var _swim_controls := false
var _water_contact := false
var _descent_since := -1
var face := Face.new()
var gold_trail := GoldTrail.new()
var flight_spray := FlightSpray.new()
var shrines := TeleportShrines.new()
var aya_story := AyaStory.new()
var meiling_story := MeilingStory.new()
var chests := WorldChests.new()
var quests := preload("res://scripts/player/quest_system.gd").new()
var music := SummerMusic.new()
var sfx := TouhouSfx.new()
var web_boss_music := false
var audio_enabled := true
var running_touch := false
var jump_requested := false
var pack := Inventory.new()
var progress_loaded := false
var resume_pose := {}
var journey_overlay: CanvasLayer
const TravelAtlas = preload("res://scripts/ui/travel_atlas.gd")
var atlas: TravelAtlas
var journal_snapshot := {}
var boss_chats := {}
var overview := false
var ridge_leg := 0
var rings: Array[MeshInstance3D] = []
var buff := -1
var buff_until := 0.0
var cinematic := 0.0
var displayed_phase := -1
var visual_budget := VisualBudget.new()
var _visual_fixed := -1
var _lake_surface: Water
const CloudBanks = preload("res://scripts/env/cloud_banks.gd")
var clouds: CloudBanks
var meadow: FlightGrass
var habitat: Habitat
var meadow_state := preload("res://scripts/env/meadow_state.gd").new()
var _rt_shafts_mm: MultiMesh
var _rt_shafts_cell:= Vector2i(999999, 999999)
var _perf_tier := -1
var _pending_render_scale := -1.0
var _native_ui := OS.has_feature("android") or "--native-ui" in OS.get_cmdline_user_args()
var mats := {}
var local_meshes := {}

func _ready() -> void:
	var voyage := get_node_or_null("/root/Voyage")
	if voyage and voyage.launched and not OS.has_feature("web"): _native_ui = true
	add_child(cam)
	add_child(pilot)
	breath_meter.setup(self)
	add_child(combat)
	add_child(gold_trail)
	add_child(flight_spray)
	add_child(motion_traces)
	add_child(shrines)
	add_child(aya_story)
	add_child(meiling_story)
	add_child(chests)
	add_child(quests)
	quests.configure(self)
	add_child(music)
	add_child(sfx)
	var avatar := RiderScene.instantiate() as Node3D
	var mount := _instantiate_rider("res://rider/local_assets/marisa_broom.glb")
	if mount:
		preload("res://scripts/player/marisa_appearance.gd").paint_model(mount)
	pilot.equip_broom(mount if mount else Props.broom())
	pilot.equip_rider(avatar)
	face.bind(avatar)
	cam.near = 0.08
	cam.far = 1750.0 if android_recovery else 24500.0
	cam.fov = 69
	if OS.has_feature("android"):
		var renderer := RenderingServer.get_video_adapter_name().to_lower()
		# Legacy emulator GLES linkers count all shadow block members as uniforms.
		lighting.limited_shadows = android_recovery or "swiftshader" in renderer or "android emulator" in renderer
	add_child(lighting)
	drops_rng.randomize()
	if OS.has_feature("web"):
		api = JavaScriptBridge.get_interface("Genso")
	for arg: String in OS.get_cmdline_user_args():
		if arg in ["--visual-tier=0","--visual-tier=1","--visual-tier=2"]:
			_visual_fixed = int(arg.right(1))
	get_viewport().size_changed.connect(_update_render_scale)
	if _native_ui:
		_configure_visuals("auto")
		set_process(false)
		set_process_input(false)
		var hud := preload("res://scripts/mobile/android_hud.gd").new()
		hud.world = self
		add_child(hud)
		api = hud
		_start_android.call_deferred()
	elif api:
		callback = JavaScriptBridge.create_callback(_command)
		api.bind(callback)
		_configure(JSON.parse_string(api.options()))
	else:
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--scene="): region = arg.trim_prefix("--scene=")
		_configure_visuals("auto")
		_build(region)
		_sync_music()

func _start_android() -> void:
	low = true
	mobile = true
	var options: Dictionary = JSON.parse_string(api.options())
	_configure_visuals(str(options.get("quality","auto")))
	android_stage.emit("正在生成地形")
	await get_tree().process_frame
	var old_slots := _prepare_land()
	android_stage.emit("正在布置雾之湖")
	await get_tree().process_frame
	_lake()
	android_stage.emit("正在布置魔法森林")
	await get_tree().process_frame
	_forest()
	android_stage.emit("正在布置博丽神社")
	await get_tree().process_frame
	_shrine()
	android_stage.emit("正在布置人间之里")
	await get_tree().process_frame
	_village()
	android_stage.emit("正在布置林间小径")
	await get_tree().process_frame
	_flight_destinations()
	_trail_flora()
	shrines.setup(self)
	android_stage.emit("正在准备魔理莎与战斗")
	await get_tree().process_frame
	_finish_land(old_slots)
	android_stage.emit("正在恢复巡游进度")
	await get_tree().process_frame
	_configure(options)
	set_process_input(true)
	set_process(true)
	android_ready.emit()

func _configure(options: Dictionary) -> void:
	low = bool(options.get("low",false))
	mobile = options.get("device","desktop") == "mobile"
	if OS.has_feature("web"):
		_web_handheld = bool(options.get("handheld", mobile))
	sensitivity = float(options.get("sensitivity",1.0))
	audio_enabled = bool(options.get("audio", true))
	_configure_visuals(str(options.get("quality","low" if low and not _native_ui else "auto")))
	if not progress_loaded:
		progress_loaded=true
		var progress: Variant = options.get("flight_save", {})
		pack.restore(progress if progress is Dictionary else {}, options.get("legacy_bag"))
		if progress is Dictionary:
			resume_pose = progress
			resume_mansion = progress.get("scarlet_interior", false) == true
			resume_room = str(progress.get("scarlet_room","mansion"))
			world_day = maxi(0,int(progress.get("world_day",0)))
			ridge_leg=clampi(int(progress.get("ridge_leg",0)),0,RIDGE_GATES.size()-1)
	pilot.first_person=bool(options.get("first_person",false))
	pilot.chase_distance=clampf(float(options.get("chase_distance",4.35)),1.85,8.0)
	_build(str(options.get("scene","forest")))
	shrines.sync_visuals()
	chests.sync_from_pack()
	if resume_mansion:
		resume_mansion = false
		if pack.quest_flags.get("meiling_defeated", false):
			_enter_mansion()
			if is_instance_valid(mansion_visit) and resume_room in ["library","feast"]:
				mansion_visit.enter_annex(resume_room)
		resume_room = "mansion"
	_sync_journal()
	_sync_music()


func _sync_music() -> void:
	var in_mansion := is_instance_valid(mansion_visit)
	var quiet := in_mansion and mansion_visit.room_id=="library"
	if in_mansion and not quiet:
		music.select_battle("scarlet")
	elif not in_mansion and music.stream == SummerMusic.SCARLET:
		music.select_battle("")
	var active_audio := audio_enabled and not suspended and not paused and not web_boss_music
	music.set_enabled(active_audio and not quiet)
	sfx.set_enabled(audio_enabled and not suspended and not paused)
	if is_instance_valid(mansion_visit) and is_instance_valid(mansion_visit.encounter) and mansion_visit.encounter.has_method("_sync_bgm"):
		mansion_visit.encounter._sync_bgm()

func _at_drum() -> bool:
	return is_instance_valid(shrine) and pilot.eye_anchor().distance_squared_to(shrine.to_global(Shrine.DRUM)) <= 16.0

func _open_rhythm() -> void:
	if (rhythm or paused or suspended or dialogue_active or cinematic > 0. or overview
			or tour_running or pilot.is_summoning() or combat.current_boss().active):
		if api: api.message("请在自由探索时进入音游")
		return
	if not _at_drum():
		if api: api.message("请到博丽神社参道右侧的太鼓旁")
		return
	_command(["pause", true])
	touch_move = Vector2.ZERO
	touch_rise = 0.
	running_touch = false
	rhythm = RhythmMode.new()
	rhythm.hud.muted = not audio_enabled
	rhythm.hud.touch = mobile
	rhythm.closed.connect(_close_rhythm)
	add_child(rhythm)
	if api: api.rhythmMode(true)

func _close_rhythm() -> void:
	rhythm.queue_free()
	rhythm = null
	cam.make_current()
	if api: api.rhythmMode(false)
	_command(["pause", false])

func _command(args: Array) -> void:
	if args.is_empty(): return
	if args[0] == "atlas_close":
		if is_instance_valid(atlas): atlas.dismiss()
		return
	if args[0] == "atlas":
		if not (paused or suspended or dialogue_active or is_instance_valid(mansion_visit)):
			_open_journey_panel("atlas")
		return
	if is_instance_valid(atlas) and args[0] == "pause" and not args[1]: return
	if args[0] == "exit_save":
		if progress_loaded: _sync_journal()
		return
	if args[0] == "combat" and args.size()>1 and args[1] in ["autolock","switch_lock"]:
		if paused or suspended or dialogue_active: return
		if is_instance_valid(mansion_visit):
			if args[1] == "autolock": combat.toggle_lock()
		else:
			combat.command(args[1])
		return
	if is_instance_valid(mansion_visit):
		match str(args[0]):
			"interact":
				mansion_visit.interact()
				return
			"touch":
				if not paused and not suspended:
					mansion_visit.axis = Vector2(float(args[1]), float(args[2])).limit_length()
					mansion_visit.rise_input = float(args[3]) if args.size() > 3 else 0.0
					mansion_visit.turn(Vector2(float(args[4]), float(args[5])) * sensitivity)
				return
			"mount":
				if not paused and not suspended: mansion_visit.toggle_mount()
				return
			"jump":
				if not paused and not suspended: mansion_visit.request_jump()
				return
			"rise":
				mansion_visit.rise_input = float(args[1]) if not paused and not suspended else 0.0
				return
			"boost":
				mansion_visit.boost_held = bool(args[1]) and not paused and not suspended
				return
			"seat", "side_seat":
				if not paused and not suspended: mansion_visit.toggle_side_saddle()
				return
			"speed":
				if not paused and not suspended: mansion_visit.cycle_speed_mode(int(args[1]) if args.size() > 1 else -1)
				return
			"camera":
				mansion_visit.set_first_person(bool(args[1]))
				return
			"camera_distance", "distance":
				mansion_visit.set_chase_distance(float(args[1]), true)
				return
			"camera_zoom":
				mansion_visit.zoom_by(float(args[1]))
				return
			"combat":
				if args[1] == "release" or (not paused and not suspended): mansion_visit.attack(str(args[1]))
				return
			"run":
				mansion_visit.running = bool(args[1]) and not paused and not suspended
				return
			"load":
				_leave_mansion(false)
			"pause", "suspend":
				mansion_visit.stopped = bool(args[1]) or (paused if args[0]=="suspend" else suspended)
				mansion_visit.attack("release")
				mansion_visit.running = false
				mansion_visit.boost_held = false
				mansion_visit.rise_input = 0.0
				mansion_visit.axis = Vector2.ZERO
				mansion_visit.drag = false
			"save", "audio", "title", "save_rest", "sensitivity", "track_quest", "quality": pass
			_: return
	if rhythm:
		match str(args[0]):
			"pause":
				if args[1]: rhythm.pause()
				return
			"rhythm_back":
				rhythm.back()
				return
			"suspend", "load": _close_rhythm()
			"save_rest": pass
			_: return
	if combat.current_boss().active and (args[0] in ["overview","tour","teleport"] or (args[0]=="load" and not suspended)):
		if api:api.message("虹彩气场结界封锁中" if meiling_story.fight.active else ("天狗风壁结界封锁中" if aya_story.fight.active else ("宵暗结界封锁中" if combat.rumia.active else "冰之结界封锁中")))
		return
	match str(args[0]):
		"rhythm": _open_rhythm()
		"track_quest":
			pack.tracked_quest = str(args[1])
			_sync_journal()
			if api:
				var qd: Dictionary = quests.active_quest()
				api.message("★ 已切换任务追踪：%s（%s）" % [str(qd.get("short_title", "")), str(qd.get("location", ""))])
		"dialogue_done":
			_finish_dialogue(str(args[1]) if args.size() > 1 else _dialogue_id)
		"aya_intro":
			aya_story.trigger_intro()
		"aya_outro":
			aya_story.trigger_outro()
		"aya_cutin":
			if api:
				api.spellCutin("aya", str(args[1]) if args.size() > 1 else "旋符「红叶扇风」")
		"aya_action":
			aya_story.play_preview_action(str(args[1]) if args.size() > 1 else "spell")
		"chest_demo":
			chests.prepare_demo(str(args[1]) if args.size() > 1 else "daikichi")
		"circle_rest":
			var healed := combat.heal_player(combat.MAX_HP)
			combat.pool.burst(pilot.rider_visual.waist_position(), false, true)
			combat.pool.flare(pilot.rider_visual.waist_position(), combat.pool.Flare.CANCEL, 4.5, 0.55)
			combat._sound("pickup")
			if api:
				api.message("在魔法阵休息完毕 · 生命已恢复至 %d/%d" % [combat.hp, combat.MAX_HP] if healed > 0 else "状态极佳，生命已满（3/3）")
		"toggle_skill":
			var sk := str(args[1])
			if not pack.is_skill_unlocked(sk): return
			if not shrines.near_activated(pilot.position):
				if api: api.message("请前往已激活的传送魔法阵整备更换技能")
				return
			var next_eq := not pack.is_skill_equipped(sk)
			if not pack.set_skill_equipped(sk, next_eq):
				if api: api.message("最多同时携带 %d 个技能，请先卸下一个再更换" % Inventory.MAX_EQUIPPED_SKILLS)
				return
			combat._notify()
			combat.encounter.publish()
			_sync_journal()
		"teleport":
			_teleport_to_circle(str(args[1]))
		"revive":
			var id := str(args[1])
			if id in ["cirno","rumia","aya"] and pack.rest_seconds.erase(id):
				if id=="cirno":combat.encounter.return_to_lake()
				elif id=="rumia":combat.rumia.revive()
				else:aya_story.configure(self)
				_sync_journal()
		"save_rest":
			if not pack.rest_seconds.is_empty(): _sync_journal()
		"combat": combat.command(str(args[1]))
		"load":
			suspended = false
			paused = false
			RenderingServer.render_loop_enabled = true
			var options: Variant = JSON.parse_string(str(args[1]))
			if options is Dictionary:
				if options.has("flight_save"): progress_loaded = false
				_configure(options)
		"suspend":
			suspended = bool(args[1])
			touch_move = Vector2.ZERO
			touch_rise = 0
			drag = false
			touch_turn=Vector2.ZERO
			_reset_motion_input()
			if suspended:
				if not pack.rest_seconds.is_empty(): _sync_journal()
				combat.set_enabled(false)
				_clear_flight_effects()
			_sync_music()
			RenderingServer.render_loop_enabled = not suspended
		"pause":
			paused = bool(args[1])
			drag = false
			touch_turn=Vector2.ZERO
			_reset_motion_input()
			if paused:
				if not pack.rest_seconds.is_empty(): _sync_journal()
				combat.set_enabled(false)
				_clear_flight_effects()
			_sync_music()
		"photo", "save": _open_journey_panel(str(args[0]))
		"title": _return_to_title()
		"web_boss_music":
			web_boss_music = OS.has_feature("web") and bool(args[1])
			_sync_music()
		"audio":
			audio_enabled = bool(args[1])
			_sync_music()
		"touch":
			touch_move=Vector2(float(args[1]),float(args[2])).limit_length()
			touch_rise=float(args[3])
			if not paused and not suspended:
				touch_turn+=Vector2(float(args[4]),float(args[5]))
				if touch_move.length_squared()>.0025 or touch_rise!=0 or touch_turn.length_squared()>.000001:_set_tour(false)
		"quality":
			# A startup fallback can be dismissed, an OS memory warning cannot.
			android_recovery = _memory_pressure
			_configure_visuals(str(args[1]))
		"lighting":
			lighting_preview=clampi(int(args[1]),-1,3)
			_lighting()
		"speed":speed_mode=clampi(int(args[1]),0,2)
		"camera": _set_perspective(bool(args[1]))
		"camera_distance":
			pilot.set_chase_distance(float(args[1]), true)
			_update_pilot_camera()
		"camera_zoom":
			pilot.zoom_by(float(args[1]))
		"mount": _toggle_mount()
		"seat": _side_seat(not pilot.side_saddle)
		"jump": _ask_jump()
		"run": running_touch=bool(args[1])
		"craft": _craft(int(args[1]))
		"use": _use_item(int(args[1]))
		"discard":
			if pack.can_discard(int(args[1])) and pack.take_one(int(args[1])):_sync_journal()
		"overview":
			_set_tour(false)
			overview=not overview
			if not overview:
				_update_pilot_camera()
				return
			_reset_motion_input()
			gold_trail.clear()
			cam.near=2.8
			cam.position=Vector3(-280,5980,3900)
			cam.look_at(Vector3(-2280,300,-690))
			pilot.view_pivot.visible=false
		"interact": _interact()
		"sensitivity": sensitivity = float(args[1])
		"tour": _set_tour(not tour_running)

func _build(id:String) -> void:
	if not is_instance_valid(land) or low!=last_low:
		_assemble_world()
	var origins:= {"forest": geo.forest_entry, "lake": geo.lake_spawn, "shrine": Geography.SHRINE + Vector2(29, 39), "village": Geography.VILLAGE + Vector2(3.84, 24.2),
		"bamboo": Geography.Moon.outside(Vector2(-20.652,1040.)), "eientei":Geography.Moon.outside(Vector2(11,32)), "myouren":Geography.Moon.TEMPLE+Vector2(0,56),
		"sun":Geography.Moon.SUN+Vector2(-5,-3)}
	var p:Vector2=origins.get(id,origins.lake)
	var target:Vector3
	var seat:=geo.point(p)
	seat.y=_camera_floor(seat)
	if pilot.mounted:
		seat.y+=MODEL_CLEARANCE
	if id=="forest":
		target=geo.point(geo.trail.sample_baked(42))+Vector3.UP*2.0
	elif id=="shrine":
		target=shrine.position+Vector3(14.5,2.3,-14.0)
	elif id=="eientei" or id=="bamboo":
		target=geo.point(Geography.Moon.outside(Vector2(11.,25.) if id=="eientei" else Vector2(-18.,1021.)))+Vector3.UP*2.2
	elif id=="sun":
		target=seat+Vector3(-7.,2.45,-1.)
	elif id=="myouren":
		target=seat+Vector3(0,3.45,-22)
	elif id == "village":
		target = Vector3(Geography.VILLAGE.x, Geography.Village.DECK + 2.9, Geography.VILLAGE.y)
	else:
		if pilot.mounted:seat.y+=2.
		target=Vector3(-152,17,seat.z-525)
	overview=false
	cinematic=0
	pilot.snap(seat,target)
	_restore_position()
	if id in ["forest", "village"]: meadow.prime(pilot.position)
	_clear_flight_effects()
	jump_requested=false
	running_touch=false
	_update_pilot_camera()
	_set_tour(false)
	selected={}
	_set_hint("")
	pilot.velocity=Vector3.ZERO
	touch_move=Vector2.ZERO
	touch_turn=Vector2.ZERO
	touch_rise=0.0
	drag=false
	_update_region(true)
	_lighting()
	_update_position()
	_sync_journal()
	combat.configure(self)
	aya_story.configure(self)
	meiling_story.configure(self)
	if api:
		_report_perspective()
		api.flightMode(pilot.mounted)
		api.ready()

func _restore_position() -> void:
	var data := resume_pose
	resume_pose = {}
	var coords: Variant = data.get("location")
	if not coords is Array or coords.size() != 3: return
	for v in coords:
		if not (v is int or v is float) or not is_finite(v): return
	var p := Vector3(coords[0], coords[1], coords[2])
	var bounds := Rect2(Geography.MIN_BOUND, Geography.MAX_BOUND-Geography.MIN_BOUND)
	if not bounds.has_point(Vector2(p.x,p.z)): return
	var flying: bool = data.get("mounted",false)==true
	var base := _camera_floor(p) if flying else _land_floor(p)
	for site in new_sites:
		if site.blocks(Vector3(p.x,maxf(base,p.y) if flying else base,p.z)):
			p=site.to_global(Vector3(0.,0.,42.) if site.temple else Vector3(11.,0.,32.))
			base=_land_floor(p)
	if is_instance_valid(sunfield) and sunfield.blocks(Vector3(p.x,maxf(base,p.y) if flying else base,p.z)):
		p=sunfield.to_global(Vector3(-5.,0.,-3.))
		base=_land_floor(p)
	if is_instance_valid(village) and Geography.Village.on_deck(Vector2(p.x,p.z)) and village.blocks(Vector3(p.x,maxf(base,p.y) if flying else base,p.z)):
		# A 480 save can land inside a newly placed shop.
		p = village.position + Vector3(3.84,0.,24.2)
		base = village.position.y
	if not flying and _walk_blocked(Vector3(p.x,base,p.z)): return
	p.y = clampf(p.y,base+MODEL_CLEARANCE,6200.) if flying else base
	pilot.set_mounted(flying)
	var yaw := float(data.get("heading",0.))
	var pitch := clampf(float(data.get("alt",0.)),-1.45,1.45)
	var look := Vector3.FORWARD.rotated(Vector3.RIGHT,pitch).rotated(Vector3.UP,yaw)
	pilot.snap(p,p+Vector3.UP*pilot._eye_height()+look*12.)
	# Never reload underwater with a ticking breath timer.
	if not flying and base < -1.03: pilot.swim.enter(pilot,0.,base)
	world_time = fposmod(float(data.get("world_time",world_time)),Lighting.Clock.SECONDS)

func _assemble_world() -> void:
	var old_slots := _prepare_land()
	_lake()
	_forest()
	_shrine()
	_village()
	_flight_destinations()
	_trail_flora()
	shrines.setup(self)
	_finish_land(old_slots)

func _prepare_land() -> Array[Dictionary]:
	var old_slots: Array[Dictionary] = []
	for item in items:
		old_slots.append({"kind":item.kind,"wait":item.wait,"empty":not is_instance_valid(item.node)})
	if is_instance_valid(land):
		remove_child(land)
		land.queue_free()
	land=Node3D.new()
	land.name="ContinuousGensokyo"
	add_child(land)
	terrain_tiles=Terrain.new()
	terrain_tiles.name="ContinuousTerrain"
	land.add_child(terrain_tiles)
	last_low = low
	flight_spray.configure(low)
	nature=Nature.new()
	nature.compact=low
	land.add_child(nature)
	rng.seed=87623
	nature.rng.seed=457812
	places.clear()
	items.clear()
	frogs.clear()
	fishes.clear()
	fruit_trees.clear()
	shrine_lights.clear()
	terrain_tiles.configure(cam,geo,low)
	regional=RegionalForest.new()
	land.add_child(regional)
	regional.configure(cam,geo,low)
	return old_slots

func _finish_land(old_slots: Array[Dictionary]) -> void:
	nature.finish(geo)
	clouds = CloudBanks.new()
	land.add_child(clouds)
	clouds.setup(mobile or low, cam.far, world_time)
	meadow = FlightGrass.new()
	land.add_child(meadow)
	meadow.setup(geo, mobile or low, pilot.rider_visual.standing_knee_height())
	meadow_state.bind(land,geo,meadow.material,terrain_tiles._material,mobile or low)
	if _lake_surface:
		preload("res://scripts/env/field_warmup.gd").draw(land,_lake_surface.water_material,meadow.mesh,meadow_state.fx)
	preload("res://scripts/env/distant_birds.gd").attach(land, geo, low)
	chests.setup(self)
	habitat = Habitat.new()
	land.add_child(habitat)
	habitat.setup(self)
	_airlight()
	_dust()
	for i in mini(old_slots.size(),items.size()):
		if old_slots[i].empty:
			items[i].node.queue_free()
			items[i].node=null
			items[i].wait=old_slots[i].wait
	frog_tick=12
	_apply_tier(visual_budget.tier, true)

func _clear_flight_effects() -> void:
	gold_trail.clear()
	motion_traces.hide()
	flight_spray.clear_spray()
	FlightAtmosphere.clear()


func _update_region(force:bool=false) -> void:
	var id:=geo.area(Vector2(pilot.position.x,pilot.position.z))
	if force or region!=id:
		region=id
		if api:api.location(region)

func _height(x:float,z:float) -> float:
	return geo.height(Vector2(x,z))

func _point(x: float, z: float) -> Vector3:
	return Vector3(x,_height(x,z),z)



func _mesh(mesh: Mesh,mat: Material,pos: Vector3,parent: Node3D=land) -> MeshInstance3D:
	var m:=MeshInstance3D.new()
	m.mesh=mesh
	m.material_override=mat
	parent.add_child(m)
	m.position=pos
	return m

func _mat(html: String) -> StandardMaterial3D:
	if not mats.has(html):
		var m:=StandardMaterial3D.new()
		m.albedo_color=Color(html)
		m.diffuse_mode=BaseMaterial3D.DIFFUSE_TOON
		m.roughness=.84
		mats[html]=m
	return mats[html]

func _box(pos: Vector3,size: Vector3,tint: String,parent: Node3D=land) -> MeshInstance3D:
	if not local_meshes.has("cube"): local_meshes.cube=BoxMesh.new()
	var b:=_mesh(local_meshes.cube,_mat(tint),pos,parent)
	b.scale=size
	return b

func _cone(pos:Vector3, bottom:float, top:float, tall:float, sides:int, tint:String) -> MeshInstance3D:
	var m:=CylinderMesh.new()
	m.bottom_radius=bottom
	m.top_radius=top
	m.height=tall
	m.radial_segments=sides
	m.rings=0
	return _mesh(m,_mat(tint),pos)

func _water(center:Vector2,radius:Vector2,level:float,main_lake:bool=false) -> void:
	var water:=Water.new()
	land.add_child(water)
	water.configure(cam,geo,low,center,radius,level,main_lake)
	if main_lake: _lake_surface = water

func _lake() -> void:
	_water(Vector2.ZERO,LAKE_RADII,0,true)
	var bank:=geo.lake_spawn
	var meeting_spot:=combat.rumia.Routine.shore_site(geo)
	for i in (100 if low else 185):
		var x:=bank.x+rng.randf_range(-145,155)
		var uv:=Vector2(x,geo.shore_z(x)+rng.randf_range(4,88))
		if geo.path_distance(uv)<5.2 or uv.distance_squared_to(bank)<250:continue
		nature.add_tree(geo.point(uv),rng.randf_range(6.7,15.8),0 if uv.distance_squared_to(bank)<4000 else 3)
	for island:Vector2 in geo.islands:
		for i in (28 if low else 58):
			var uv:=island+Vector2(rng.randf_range(-53,53),rng.randf_range(-42,42))
			var p:=geo.point(uv)
			if p.y>0.65:nature.add_tree(p,rng.randf_range(3.4,9.5),0 if i<3 else 3)
			elif p.y>-.6:
				if i%4==0:nature.add_rock(p,Vector3(2,.92,1.3))
				else:nature.add_reeds(p,.95)

	for i in (340 if low else 720):
		var x:=rng.randf_range(-130,167)
		var offset:=rng.randf_range(-1.5,22)
		var p:=_point(x,geo.shore_z(x)+offset)
		if geo.path_distance(Vector2(p.x,p.z))<2.8:continue
		if Vector2(p.x,p.z).distance_squared_to(meeting_spot)<2.6*2.6:continue
		if i%17==0:nature.add_rock(p,Vector3(1.05,.50,.81)*rng.randf_range(.4,2.5))
		elif offset<2.3:nature.add_reeds(p,rng.randf_range(.47,1.3))
		elif i%5==0:nature.add_flower(p,rng.randf_range(.62,1.2),Nature.FLOWER_BUTTER)
		else:nature.add_grass(p,rng.randf_range(.54,1.1))
	for offset:Vector2 in [Vector2(-12,7),Vector2(-29,17),Vector2(21,5),Vector2(48,5)]:
		var uv:=bank+offset
		if geo.path_distance(uv)>3:nature.add_tree(geo.point(uv),rng.randf_range(9.2,13.6),Nature.TREE_WILLOW)
	_sign(_point(-38,geo.shore_z(-38)+6),"观蛙","sign","查看湖畔告示牌")

	nature.dress_lakeshore(geo)
	_mansion()
	_aquatic()
	for i in 5:_spawn_frog(drops_rng.randf()<.005)

func _mansion() -> void:
	var center := Geography.Scarlet.ORIGIN
	var p := Vector3(center.x,geo.atlas_height(center),center.y)
	scarlet = ScarletEstate.new()
	scarlet.name = "ScarletMansionExterior"
	land.add_child(scarlet)
	if not scarlet.place(p,cam):
		scarlet.queue_free()
		scarlet = null
		push_warning("Scarlet Mansion exterior asset unavailable")

	else:
		scarlet.set_world_time(world_time)
		_scarlet_trail_sign()

func _scarlet_trail_sign() -> void:
	var center := Geography.Scarlet.ORIGIN+Geography.Scarlet.TRAIL_SIGN
	var signpost := Node3D.new()
	signpost.name = "ScarletShoreTrailhead"
	land.add_child(signpost)
	signpost.position = geo.point(center)
	signpost.rotation.y = -.52
	_box(Vector3(0.,.89,0.),Vector3(.14,1.78,.15),"71573c",signpost)
	var board := _box(Vector3(0.,1.53,0.),Vector3(1.82,.48,.11),"806044",signpost)
	board.rotation.z = -.025
	var face := PlaneMesh.new()
	face.size = Vector2(1.66,.43)
	var ink := StandardMaterial3D.new()
	ink.albedo_texture = preload("res://architecture/scarlet/scarlet_trailhead.png")
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	ink.alpha_scissor_threshold = .40
	ink.roughness = 1.
	var letter := _mesh(face,ink,Vector3(0.,1.53,.059),signpost)
	letter.rotation = Vector3(PI/2.,0.,-.025)
	letter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _aquatic() -> void:
	for i in (12 if low else 24):
		var x:=rng.randf_range(-47,-17)
		var z:=geo.shore_z(x)-rng.randf_range(2.8,18.0)
		if i%3==0:
			var pad:=_cone(Vector3(x,.084,z),.19,.20,.023,13,"79a763")
			pad.scale.x=1.2
		var fish:=Node3D.new()
		land.add_child(fish)
		fish.position=Vector3(x,.061,z)
		var form:=SphereMesh.new()
		form.radial_segments=8
		form.rings=4
		var body:=_mesh(form,_mat("568574"),Vector3.ZERO,fish)
		body.scale=Vector3(.062,.032,.23)
		var tail:=_mesh(form,_mat("628e7c"),Vector3(0,0,-.105),fish)
		tail.scale=Vector3(.102,.018,.077)
		fishes.append({"node":fish,"origin":fish.position,"phase":rng.randf()*TAU})

func _forest() -> void:
	var cabin:=Geography.FOREST+COTTAGE_OFFSET
	var night_site:=combat.rumia.Routine.forest_site(geo)
	for i in (310 if low else 565):
		var uv:=Geography.FOREST+Vector2(rng.randf_range(-142,128),rng.randf_range(-100,125))
		if uv.distance_squared_to(night_site)<26.*26.:continue
		if uv.distance_to(Geometry2D.get_closest_point_to_segment(uv,geo.forest_entry,night_site))<7.5:continue
		if geo.forest_weight(uv)<.17 or geo.coast(uv)<8 or geo.path_distance(uv)<4.1 or uv.distance_to(cabin)<7 or _near_camp(uv,3.6):continue
		var detailed:=uv.distance_to(Geography.FOREST)<56
		nature.add_tree(geo.point(uv),rng.randf_range(7.4,17.8),1 if detailed else 3)
	for uv:Vector2 in [Vector2(-17.2,24),Vector2(7.3,10),Vector2(-8.6,-5),Vector2(3.1,-15),Vector2(-7.0,34)]:
		var p:=geo.point(Geography.FOREST+uv)
		nature.add_tree(p,5.4,2)
		fruit_trees.append(p)
	for i in (220 if low else 450):
		var uv:=Geography.FOREST+Vector2(rng.randf_range(-64,63),rng.randf_range(-87,61))
		if geo.path_distance(uv)<2.0 or _near_camp(uv,2.6):continue
		var p:=geo.point(uv)
		if i%10==0:nature.add_rock(p,Vector3(1.58,.72,1.26)*rng.randf_range(.4,1.65))
		elif i%3==0:_plant("add_fern",p,rng.randf_range(.65,1.15))
		else:_plant("add_shrub",p,rng.randf_range(.59,1.50))
	var count:=69
	nature.setup_item_shadows(count)
	for i in count:
		var at:=drops_rng.randf_range(13,130)
		if i<8:at=22+(i%4)*1.9
		var uv:=geo.trail.sample_baked(at)
		uv.x+=drops_rng.randf_range(-3.6,3.6)
		items.append({"anchor":geo.point(uv),"wait":0.0,"node":null,"kind":0})
		_grow(i)

func _plant(method:String,p:Vector3,size:float) -> void:
	nature.call(method,p,size)

func _trail_flora() -> void:
	var dist:=0.0
	var length:=geo.trail.get_baked_length()
	while dist<length:
		var uv:=geo.trail.sample_baked(dist)
		var forward:=(geo.trail.sample_baked(minf(dist+1.2,length))-uv).normalized()
		var side:=Vector2(-forward.y,forward.x)
		for direction:float in [-1.,1.]:
			var edge:=uv+side*direction*rng.randf_range(2.35,9.4)
			var sr:=edge-Geography.SHRINE
			if absf(sr.x)<8 and sr.y<53 and sr.y>-12:continue
			if geo.forest_weight(edge)>.12 or geo.road_clearance(edge)<5.7:continue
			var p:=geo.point(edge)
			var scatter:=rng.randf()
			if scatter<.08:_plant("add_shrub",p,rng.randf_range(.72,1.48))
			elif scatter<.17:_plant("add_fern",p,rng.randf_range(.54,1.1))
			elif scatter<.48:
				for f in (3 if low else 5):
					var bud:=edge+Vector2(rng.randf_range(-1.0,1.0),rng.randf_range(-.8,.8))
					nature.add_flower(geo.point(bud),rng.randf_range(.40,.86))
			else:nature.add_grass(p,rng.randf_range(.56,1.12))
		var local_detail:=dist<155 or absf(dist-geo.lake_offset)<105 or dist>length-150
		dist+=(1.6 if low else .95) if local_detail else (24. if low else 14.)
	for offset:float in [150.,geo.lake_offset+55.,length-138.]:
		var uv:=geo.trail.sample_baked(offset)
		var heading:=(geo.trail.sample_baked(offset+2)-uv).normalized()
		_guidepost(geo.point(uv+Vector2(-heading.y,heading.x)*3.1),1)

func _guidepost(p:Vector3,side:float) -> void:
	_box(p+Vector3.UP*.85,Vector3(.14,1.7,.14),"765e43")
	var board:=_box(p+Vector3(.21*side,1.53,0),Vector3(1.39,.40,.105),"856943")
	var face:=PlaneMesh.new()
	face.size=Vector2(1.25,.34)
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=preload("res://guide_east.png")
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var label:=_mesh(face,mat,board.position+Vector3(0,0,.061))
	label.rotation.x=PI/2
	var board2:=_box(p+Vector3(-.20*side,1.03,0),Vector3(1.30,.34,.10),"705a40")
	var west_mat:=mat.duplicate()
	west_mat.albedo_texture=preload("res://guide_west.png")
	var west:=_mesh(face,west_mat,board2.position+Vector3(0,0,.061))
	west.rotation.x=PI/2

func _grow(i: int) -> void:
	var d:=items[i]
	var k:int
	var pos:Vector3=d.anchor
	if drops_rng.randf()<.70:
		var v:=drops_rng.randf()
		k=0 if v<.40 else (1 if v<.65 else (2 if v<.90 else 3))
	else:
		k=4 if drops_rng.randf()<.5 else 5
		var tree:Vector3=fruit_trees[drops_rng.randi_range(0,fruit_trees.size()-1)]
		var a:=drops_rng.randf()*TAU
		pos=tree+Vector3(cos(a)*1.3,drops_rng.randf_range(2.45,3.35),sin(a)*1.3)
	var node:Node3D=nature.make_item(k)
	land.add_child(node)
	node.position=pos
	node.rotation.y=drops_rng.randf()*TAU
	node.scale*=1.28 if k<4 else 1.13
	if k<4: nature.shade_item(i,node,geo)
	d.kind=k
	d.node=node
	d.wait=0.0

func _shrine() -> void:
	shrine=Shrine.new()
	land.add_child(shrine)
	shrine.position=Vector3(Geography.SHRINE.x,geo.temple_floor,Geography.SHRINE.y)
	places.append({"action":"bell","pos":shrine.to_global(shrine.bell_point),"text":"摇动铃绳"})
	places.append({"action":"offer","pos":shrine.to_global(shrine.offer_point),"text":"投入赛钱"})
	var lamps:=[Vector3(23.,2.32,-10.90),Vector3(32.7,2.32,-10.90),Vector3(37.4,2.32,-10.90),
		Vector3(11.4,2.00,8.3),Vector3(-21.,2.00,14.2)]
	for i in lamps.size():
		if low and i==2:continue
		var light:=OmniLight3D.new()
		light.position=lamps[i]
		light.light_color=Color("#ffb573")
		light.omni_range=5.8
		light.omni_attenuation=1.85
		light.shadow_enabled=false
		light.visible=false
		shrine.add_child(light)
		shrine_lights.append(light)
	for i in (235 if low else 415):
		var local:=Vector2(rng.randf_range(-95,95),rng.randf_range(-67,99))
		if absf(local.x-3)<47. and local.y> -61. and local.y<51.:continue
		if absf(local.x)<13. and local.y<85.:continue
		var uv:=Geography.SHRINE+local
		if geo.coast(uv)<3.2 or geo.path_distance(uv)<4.8:continue
		nature.add_tree(geo.point(uv),rng.randf_range(6.4,14.8),0 if local.length()<43 else 3)
	_water(Geography.SHRINE+Vector2(11,-17),Vector2(5.25,3.8),geo.temple_floor-.30)
	for i in (150 if low else 273):
		var offset:=Vector2(rng.randf_range(-54,56),rng.randf_range(-62,55))
		if absf(offset.x-3)<41. and offset.y> -48. and offset.y<45.:continue
		var uv:=Geography.SHRINE+offset
		if geo.path_distance(uv)<2.8:continue
		var p:=geo.point(uv)
		if i%13==0:nature.add_rock(p,Vector3(1.14,.65,.91))
		elif i%5==0:_plant("add_shrub",p,.9)
		elif i%3==0:nature.add_flower(p,.80)
		else:nature.add_grass(p,rng.randf_range(.38,.92))

	# Summer blossoms frame the forecourt. Place the canopies at the edge of
	# circulation so routes to the residence and the temizu remain clear.
	var bloom_sites:=[Vector2(-30,25),Vector2(-41,4),Vector2(42,13),Vector2(45,-40),Vector2(-35,-39),Vector2(19,-51),Vector2(32,-52),Vector2(-45,-56),Vector2(48,41)]
	for i in bloom_sites.size():
		var offset:Vector2=bloom_sites[i]
		var center:=Geography.SHRINE+offset
		var palette:=Nature.TREE_MAPLE if i in [1,4,7] else Nature.TREE_BLOSSOM
		nature.add_tree(geo.point(center),rng.randf_range(5.3,8.8),palette)
		for j in (12 if low else 24):
			var a:=rng.randf()*TAU
			var spread:=rng.randf_range(1.8,4.9)
			var uv:=center+Vector2.from_angle(a)*spread*.76
			var flower:=Nature.FLOWER_LILAC if i%3==1 else Nature.FLOWER_ROSE
			nature.add_flower(geo.point(uv),rng.randf_range(.62,1.54),flower)

	_hakurei_sacred_grove()

func _hakurei_sacred_grove() -> void:
	# These few adjacent foothill clusters are loaded with the sanctuary, so
	# its forest still reads immediately before the regional stream catches
	# up. Reuse existing spatial batches, lower LOD and solid tree trunks.
	hakurei_woodland.clear()
	var held_seed := nature.rng.state
	nature.rng.seed = 290872
	var scat := RandomNumberGenerator.new()
	scat.seed = 457667
	var occupied := PackedVector2Array()
	for key: String in nature._placements:
		if not key.begins_with("tree_"):
			continue
		for xf: Transform3D in nature._placements[key]:
			var q := Vector2(xf.origin.x,xf.origin.z)-Geography.SHRINE
			if absf(q.x)<230. and q.y>=-225. and q.y<65.:
				occupied.append(q)
	for iz in range(-12,3):
		for ix in range(-12,13):
			var offset := Vector2(ix*16.3,iz*16.8)+Vector2(scat.randf_range(-6.4,6.4),scat.randf_range(-6.8,6.8))
			var rear := offset.y< -77. and Vector2(offset.x/193.,(offset.y+127.)/88.).length()<1.12
			var flank := offset.x>101. and offset.x<174. and offset.y>=-106. and offset.y<28.
			if not rear and not flank:
				continue
			var p := Geography.SHRINE+offset
			var toss := scat.randf()
			if geo.path_distance(p)<7.5 or toss<(.26 if low else .16):
				continue
			var crowded := false
			for existing: Vector2 in occupied:
				if existing.distance_squared_to(offset)<64.:
					crowded=true
					break
			if crowded:
				continue
			var at := geo.point(p)
			var rise: float = absf(geo.height(p+Vector2(4.,3.))-at.y)
			if rise>4.4:
				continue
			var h := scat.randf_range(13.8,22.8)
			nature.add_tree(at,h,1 if toss>.58 else 0)
			occupied.append(offset)
			hakurei_woodland.append(at)
	nature.rng.state=held_seed

func _village() -> void:
	sunfield=SunField.new()
	sunfield.name="GardenOfTheSun"
	land.add_child(sunfield)
	sunfield.place_sun(cam,low)
	new_sites.clear()
	for temple:bool in [false,true]:
		var site:=Precinct.new()
		site.name="Myouren" if temple else "Eientei"
		land.add_child(site)
		site.place(cam,temple,low)
		new_sites.append(site)
	village = HumanVillage.new()
	village.name = "HumanVillageExterior"
	land.add_child(village)
	if not village.place(cam, low):
		village.queue_free()
		village = null
		push_warning("Human Village exterior asset unavailable")
		return
	var held_seed:= nature.rng.state
	nature.rng.seed = 20480426
	var vrng:= RandomNumberGenerator.new()
	vrng.seed = 20481226
	var orig:= Geography.VILLAGE

	var plaza_trees:= [
		[Vector2(-73., -19.), Nature.TREE_BLOSSOM, 8.6],
		[Vector2(72., -19.), Nature.TREE_MAPLE, 7.4],
		[Vector2(-73., 34.), Nature.TREE_MAPLE, 7.2],
		[Vector2(72., 34.), Nature.TREE_BLOSSOM, 7.8],
		[Vector2(-75., -74.), Nature.TREE_BLOSSOM, 8.],
		[Vector2(75., -74.), 0, 8.6],
		[Vector2(-46., -72.), 0, 9.2],
		[Vector2(46., -72.), Nature.TREE_MAPLE, 8.6],
		[Vector2(-84., -88.), 0, 10.5],
		[Vector2(84., -88.), 0, 10.2],
	]
	for entry: Array in plaza_trees:
		var uv: Vector2 = orig + (entry[0] as Vector2)
		nature.add_tree(geo.point(uv), float(entry[2]), int(entry[1]))
		for j in (6 if low else 12):
			var a:= vrng.randf() * TAU
			var r:= vrng.randf_range(1.4, 3.2)
			var f_uv:= uv + Vector2.from_angle(a) * r
			nature.add_flower(geo.point(f_uv), vrng.randf_range(0.55, 1.18), Nature.FLOWER_ROSE if j % 2 == 0 else Nature.FLOWER_LILAC)

	for wz: float in [126.0, 166.0, 210.0, 254.0, 290.0]:
		for sx: float in [-13.5, 13.5]:
			if low and int(wz) == 210:
				continue
			var w_uv:= orig + Vector2(sx, wz)
			nature.add_tree(geo.point(w_uv), vrng.randf_range(8.8, 11.8), Nature.TREE_WILLOW)

	var iza:= Geography.Village.izakaya_world()
	for i in (10 if low else 18):
		var ang:= TAU * float(i) / float(10 if low else 18) + 0.18
		if cos(ang + 2.35) > 0.72:
			continue
		var rad:= vrng.randf_range(21.5, 27.5)
		var g_uv:= iza + Vector2(cos(ang), sin(ang)) * rad
		var pal:= Nature.TREE_MAPLE if i % 4 == 0 else (1 if i % 2 == 0 else 0)
		nature.add_tree(geo.point(g_uv), vrng.randf_range(9.5, 15.2), pal)
	# Small courtyard groves between the shop rows, clear of the crossing lanes.
	for side: float in [-1.,1.]:
		for offset: Vector2 in [Vector2(8.9,67.4),Vector2(9.3,78.8),Vector2(22.,61.),Vector2(19.4,85.),
				Vector2(31.,-29.),Vector2(22.,-18.),Vector2(16.,-39.),Vector2(50.,-63.),
				Vector2(66.,-46.),Vector2(68.,-26.),Vector2(69.,-4.),Vector2(69.,27.),Vector2(68.,51.),Vector2(71.,64.)]:
			var spot := orig + Vector2(side*offset.x,offset.y)
			var species: int = [0,Nature.TREE_MAPLE,Nature.TREE_BLOSSOM][vrng.randi_range(0,2)]
			nature.add_tree(geo.point(spot),vrng.randf_range(5.7,8.3),species)
			for j in (4 if low else 8):
				var flower := spot + Vector2.from_angle(vrng.randf()*TAU)*vrng.randf_range(.58,1.44)
				nature.add_flower(geo.point(flower),vrng.randf_range(.48,.94),Nature.FLOWER_LILAC if j%3 else Nature.FLOWER_ROSE)
	# Sacred maple & blossom trees framing the roadside Inari Shrine and Hieda garden
	for tree_spec in [
		[Vector2(84.2, 16.8), 7.8, Nature.TREE_MAPLE],
		[Vector2(84.5, 24.8), 7.2, Nature.TREE_BLOSSOM],
		[Vector2(29.8, -24.5), 7.6, Nature.TREE_MAPLE],
		[Vector2(29.2, -33.8), 8.2, Nature.TREE_BLOSSOM],
	]:
		nature.add_tree(geo.point(orig + tree_spec[0]), tree_spec[1], tree_spec[2])
	# The courtyard planting frames the view past the gate. Keep the central
	# route, the raised pond edge, the well and nearby eaves clear.
	for spec: Array in [[28.88,-26.53,7.9,Nature.TREE_BLOSSOM],
			[25.71,-35.18,5.95,Nature.TREE_MAPLE],[10.89,-30.32,6.32,Nature.TREE_MAPLE],
			[81.23,16.75,6.14,Nature.TREE_BLOSSOM],[82.91,24.35,6.52,0],
			[-105.41,24.28,7.5,Nature.TREE_MAPLE],[-122.52,22.94,6.92,0]]:
		var center := orig + Vector2(spec[0],spec[1])
		nature.add_tree(geo.point(center),spec[2],spec[3])
		for j in (6 if low else 13):
			var patch := center + Vector2.from_angle(j*2.4)*vrng.randf_range(.5,1.48)
			nature.add_flower(geo.point(patch),vrng.randf_range(.53,.86),Nature.FLOWER_LILAC if j%3 else Nature.FLOWER_ROSE)
	nature.rng.state = held_seed

	places.append({"action": "village_dragon", "pos": Vector3(orig.x-25.65, Geography.Village.DECK + 1.4, orig.y + 4.8), "text": "参拜龙神像"})
	places.append({"action": "village_izakaya", "pos": Vector3(orig.x + 137.0, Geography.Village.IZAKAYA_DECK + 1.3, orig.y - 88.0), "text": "在夜雀食堂点一份炭烤八目鳗"})
	places.append({"action": "village_suzunaan", "pos": Vector3(orig.x, Geography.Village.DECK + 1.4, orig.y + 1.95), "text": "查看铃奈庵借书橱窗"})
	places.append({"action": "village_notice", "pos": Vector3(orig.x - 8.5, Geography.Village.DECK + 1.4, orig.y + 3.35), "text": "阅读人间之里高札场布告"})
	places.append({"action": "village_kirisame", "pos": Vector3(orig.x + 21.6, Geography.Village.DECK + 1.4, orig.y + 1.8), "text": "驻足凝望雾雨道具店"})
	places.append({"action": "village_geidontei", "pos": Vector3(orig.x + 12.7, Geography.Village.DECK + 1.4, orig.y + 27.1), "text": "在鲵吞亭小酌一杯"})
	places.append({"action": "village_hieda", "pos": Vector3(orig.x + 16.5, Geography.Village.DECK + 1.4, orig.y - 17.0), "text": "拜访稗田邸正门"})
	places.append({"action": "village_terakoya", "pos": Vector3(orig.x - 11.5, Geography.Village.DECK + 1.4, orig.y - 21.8), "text": "驻足寺子屋竹垣外"})
	places.append({"action": "village_inari", "pos": Vector3(orig.x + 77.2, Geography.Village.DECK + 1.4, orig.y + 20.8), "text": "参拜田端稻荷祠"})
	places.append({"action": "village_kappa_store", "pos": Vector3(orig.x - 111.7, Geography.Village.DECK + 1.4, orig.y + 23.6), "text": "探查足洗邸 · 河童旧仓库"})

func _instantiate_rider(path:String) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var scene:=load(path) as PackedScene
	if not scene:
		return null
	var instance:=scene.instantiate()
	if instance is Node3D:
		return instance
	instance.free()
	return null

func _near_camp(point: Vector2, radius: float) -> bool:
	var cottage:=Geography.FOREST+COTTAGE_OFFSET
	for offset:Vector2 in CAMP_OFFSETS:
		if point.distance_squared_to(cottage+offset)<radius*radius:return true
	return false

func _flight_destinations() -> void:
	var cottage:=Geography.FOREST+COTTAGE_OFFSET
	for site in [{"id":"hotpot","offset":CAMP_OFFSETS[0],"label":"用火锅炖蘑菇"},
			{"id":"alchemy","offset":CAMP_OFFSETS[1],"label":"在炼药台配药"}]:
		var camp_pos:=geo.point(cottage+site.offset)
		var setup:=Props.camp(site.id=="alchemy")
		land.add_child(setup)
		setup.position=camp_pos
		places.append({"action":site.id,"text":site.label,"pos":camp_pos+Vector3.UP*.86})
	var doorstep:=Vector3(28.9,.76,-10.6)
	places.append({"action":"visit","text":"在居所缘侧拜访灵梦","pos":shrine.to_global(doorstep)})
	rings.clear()
	var hoop:=TorusMesh.new()
	hoop.inner_radius=GATE_RADIUS-2.0
	hoop.outer_radius=GATE_RADIUS+2.0
	hoop.rings=80
	hoop.ring_segments=6
	var lantern:=StandardMaterial3D.new()
	lantern.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	lantern.albedo_color=Color("#ffd58e")
	lantern.emission_enabled=true
	lantern.emission=Color("#ffc577")
	for gate in RIDGE_GATES:
		var marker:=_mesh(hoop,lantern,gate)
		marker.rotation.x=PI/2.
		marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rings.append(marker)
	_show_ridge_gate()

func _show_ridge_gate() -> void:
	for i in rings.size():
		rings[i].visible = false

func _check_ridge(from: Vector3, to: Vector3) -> void:
	if pack.completed.ridge:return
	var gate: Vector3=RIDGE_GATES[ridge_leg]
	if from.z < gate.z or to.z >= gate.z:return
	var t:float=(gate.z-from.z)/(to.z-from.z)
	var p:=from.lerp(to,t)
	if Vector2(p.x-gate.x,p.y-gate.y).length_squared()>GATE_RADIUS*GATE_RADIUS:return
	ridge_leg+=1
	if ridge_leg==RIDGE_GATES.size():
		pack.completed.ridge=true
		if api:api.message("已飞越妖怪之山")
	elif api:
		api.message("通过航标 "+str(ridge_leg)+"/"+str(RIDGE_GATES.size()))
	_show_ridge_gate()
	_sync_journal()

func _sync_journal(autosave := true) -> void:
	rest_save_elapsed = 0.0
	_show_ridge_gate()
	if api:
		var data:=pack.snapshot()
		var p:=pilot.position
		data["saved_at"]=int(Time.get_unix_time_from_system())
		data["world_time"]=world_time
		data["world_day"]=world_day
		data["location"]=[p.x,p.y,p.z]
		data["region"]=region
		data["heading"]=pilot.yaw
		data["alt"]=pilot.pitch
		data["mounted"]=pilot.mounted
		data["ridge_leg"]=ridge_leg
		var gate:Vector3=RIDGE_GATES[mini(ridge_leg,RIDGE_GATES.size()-1)]
		data["ridge_target"]=[gate.x,gate.y,gate.z]
		var destinations:={}
		for place in places:
			if place.action in ["hotpot","alchemy","visit"]:
				destinations[place.action]=[place.pos.x,place.pos.y,place.pos.z]
		data["destinations"]=destinations
		data["circles"]=shrines.metadata_list()
		data["quest_state"]=quests.snapshot()
		data["chest_stats"]=chests.stats()
		if is_instance_valid(mansion_visit):
			data["scarlet_interior"] = true
			data["scarlet_room"] = mansion_visit.room_id
		journal_snapshot = data
		if autosave: api.progress(JSON.stringify(data))

func _teleport_to_circle(id: String) -> void:
	if not shrines.is_activated(id):
		if api: api.message("该魔法阵尚未激活，需先前往靠近激活")
		return
	var c := shrines.get_circle(id)
	if c.is_empty(): return
	_set_tour(false)
	overview = false
	var dest: Vector3 = c.pos + Vector3(0.0, 0.15, 2.2)
	dest.y = _camera_floor(dest) + (MODEL_CLEARANCE if pilot.mounted else 0.0)
	pilot.snap(dest, c.pos)
	_update_pilot_camera()
	pack.last_circle = id
	combat.pool.burst(dest + Vector3.UP * 1.1, false, true)
	combat.pool.flare(dest + Vector3.UP * 1.1, combat.pool.Flare.BREAK, 5.2, 0.7)
	combat._sound("shrine_warp")
	_update_region()
	_update_position()
	_sync_journal()
	if api: api.message("✦ 已传送至「%s」（已设为当前复活点）" % str(c.name))

func respawn_at_last_circle(reason: String = "") -> void:
	if meiling_story.fight.active: meiling_story.fight._end()
	if aya_story.fight.active: aya_story.fight._end()
	var target := shrines.respawn_position()
	var dest: Vector3 = target.pos
	dest.y = _camera_floor(dest) + (MODEL_CLEARANCE if pilot.mounted else 0.0)
	var look: Vector3 = target.get("look", dest + Vector3.FORWARD)
	pilot.snap(dest, look)
	_update_pilot_camera()
	combat.hp = combat.MAX_HP
	combat.freeze_left = 0.0
	combat._notify()
	combat.encounter.publish()
	combat.pool.burst(dest + Vector3.UP * 1.0, false, true)
	combat.pool.flare(dest + Vector3.UP * 1.0, combat.pool.Flare.CANCEL, 4.6, 0.65)
	_update_region()
	_update_position()
	if api:
		var prefix := (reason + " · ") if not reason.is_empty() else ""
		api.message(prefix + "已在「%s」复活（生命 3/3）" % str(target.name))

func _craft(item: int) -> void:
	if suspended or cinematic>0:return
	var station:=""
	for place in places:
		if place.action in ["hotpot","alchemy"] and pilot.position.distance_squared_to(place.pos)<4.5*4.5:
			station=place.action
			break
	if station.is_empty() and shrines.near_activated(pilot.position):
		station = "alchemy"
	if item==Inventory.WIND_RECIPE:
		if not shrines.near_activated(pilot.position):
			if api:api.message("请在已激活的魔法阵炼制疾风红叶刃")
			return
		station="alchemy"
	if pack.craft(item,station):
		_sync_journal()
		if item==Inventory.WIND_RECIPE:
			combat.pool.burst(pilot.position+Vector3.UP,true,true)
			combat._sound("pickup")
			combat._notify()
			if api:
				var msg := "已领悟并装备风符「疾风红叶刃」" if pack.is_skill_equipped("wind") else "已领悟风符「疾风红叶刃」（技能栏已满 4/4，请前往传送点整备更换）"
				api.message(msg)
		elif item in [Inventory.ICE_RECIPE,Inventory.MOON_RECIPE]:
			for place in places:
				if place.action=="alchemy":
					combat.pool.burst(place.pos+Vector3.UP,true,true)
					combat.pool.burst(place.pos+Vector3.UP*.65,false,true)
					break
			combat.encounter.publish()
			combat._sound("ice")
			if api:
				var sid := "moon" if item==Inventory.MOON_RECIPE else "ice"
				var base_msg := "已领悟新魔法：宵暗月光弹" if item==Inventory.MOON_RECIPE else "已领悟新魔法：冰锥攻击"
				if not pack.is_skill_equipped(sid):
					base_msg += "（技能栏已满 4/4，请前往传送点整备更换）"
				api.message(base_msg)
		elif api:api.message("放入背包 · "+Inventory.ITEMS[item])
	elif api:api.message("材料不足，或已离开对应的制作台")

func _use_item(item: int) -> void:
	if suspended or not Inventory.usable(item) or not pack.take_one(item):return
	var healed := 0
	if item in [Inventory.STAR_TONIC,Inventory.SUNSHADE_TONIC]:
		combat.use_tonic(item)
		if item == Inventory.SUNSHADE_TONIC: healed = 2
	elif Inventory.is_attack_potion(item):
		_sync_journal()
		combat.throw_attack_potion(item)
		return
	elif item == Inventory.HOURAI_DEW:
		healed = combat.heal_player(1)
		combat.add_power(50.0)
	else:
		buff=item
		buff_until=elapsed+(70.0 if item in [4,5,6,Inventory.NECTAR] else 45.0)
		if item == 6:
			healed = combat.heal_player(2)
		elif item in [4, 5, 9, Inventory.NECTAR]:
			healed = combat.heal_player(1)
	_sync_journal()
	if api:
		var suffix := (" · 恢复 %d 点生命（%d/%d）" % [healed, combat.hp, combat.MAX_HP]) if healed > 0 else ""
		if item == Inventory.HOURAI_DEW: suffix += " · 灵力+50"
		api.message("已使用 · "+Inventory.ITEMS[item]+suffix)

## Gale tonic: quicker broom turns while it lasts.
func _turn_boost() -> float:
	return 1.2 if buff==Inventory.GALE_TONIC and elapsed<buff_until and pilot.mounted else 1.0

func _bell_echo() -> void:
	sfx.play("bell")
	if api:api.sfx("bell")

## Hakurei offering. With a shiny mon in the bag, the bell rings and Reimu grants a great fortune.
func _offer_coin() -> bool:
	if not pack.take_one(Inventory.COIN):return false
	shrine.ring()
	shrine.offer()
	pack.wild["offerings"]=int(pack.wild.get("offerings",0))+1
	combat.wild.buffs.start_luck()
	var bless_heal: int = combat.heal_player(1)
	_sync_journal()
	sfx.play("coin")
	if api:
		api.sfx("coin")
		get_tree().create_timer(.45).timeout.connect(_bell_echo)
		var lines:=["总算来了个懂事的参拜客，今天就破例给你点好运吧。",
			"叮当——嗯，是真钱。今日运势：大吉，擦弹的时候手脚会格外灵光哦。",
			"魔理莎居然会投赛钱？……好吧，大吉。别把运气全花在偷书上。"]
		var heal_note := " · 神社赐福恢复 1 点生命" if bless_heal > 0 else ""
		api.message("灵梦：「"+lines[drops_rng.randi_range(0,lines.size()-1)]+"」 · 今日运势：大吉（3 分钟，擦弹回 P +50%）" + heal_note)
	return true

func _report_perspective() -> void:
	if api:
		api.camera(pilot.first_person)

func _set_perspective(first:bool) -> void:
	pilot.first_person=first
	_update_pilot_camera()
	_report_perspective()

func _update_pilot_camera(dt: float = 0.0) -> void:
	if overview or cinematic>0:return
	if chests.is_locking_player():
		pilot.view_pivot.visible=true
		chests.update_camera(cam)
		return
	pilot.view_pivot.visible=true
	pilot.combat_aim_weight = 1.0 if (combat.mode != "idle" or combat.held or combat.current_boss().active) else 0.0
	pilot.camera_transform(cam,_land_floor if pilot.swim.active else _camera_floor,_solid_scenery,dt)
	if pilot.swim.active and not pilot.first_person:
		var waterline := _lake_surface.surface_height(cam.position)
		if pilot.swim.submerged:
			# Keep the third-person camera on the swimmer's side of the interface.
			var cap := waterline-.16
			var target := pilot.eye_anchor()
			if cam.position.y>cap:
				var reach := clampf((cap-target.y)/maxf(cam.position.y-target.y,.001),.45,1.)
				cam.position = target.lerp(cam.position,reach)
				cam.position.y = maxf(_land_floor(cam.position)+.22,minf(cap,cam.position.y))
		else:
			cam.position.y = maxf(waterline+.25,cam.position.y)
	if pilot.first_person:cam.near=.065
	elif is_instance_valid(regional):
		var pivot := pilot.eye_anchor()
		var hit := _tree_hit(pivot,cam.global_position,.14)
		if hit.w<=1.: cam.global_position=pivot.lerp(cam.global_position,maxf(0.,hit.w-.025))

func _sign(base:Vector3,caption:String,id:String,label:String) -> void:
	_box(base+Vector3.UP*.79,Vector3(.14,1.58,.14),"6d5038")
	_box(base+Vector3.UP*1.39,Vector3(1.55,.66,.13),"855a3c")
	_box(base+Vector3(0,1.74,0),Vector3(1.72,.115,.21),"634a33")
	_box(base+Vector3(0,1.09,0),Vector3(1.53,.055,.18),"a1845c")
	# The sign face is a small baked texture, keeping the web build free of full CJK fonts.
	var sign_tex:Texture2D
	match id:
		"sign":sign_tex=preload("res://sign_frog.png")
		"to_lake":sign_tex=preload("res://sign_lake.png")
		_:sign_tex=preload("res://sign_forest.png")
	var face:=PlaneMesh.new()
	face.size=Vector2(1.44,.53)
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=sign_tex
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var plaque:=_mesh(face,mat,base+Vector3(0,1.39,.071))
	plaque.rotation.x=PI/2
	places.append({"pos":base+Vector3.UP*1.35,"action":id,"text":label,"name":caption})



func _airlight() -> void:
	var quad:=QuadMesh.new()
	var shader:=preload("res://shaders/airlight.gdshader")
	var mist:=ShaderMaterial.new()
	mist.shader=shader
	mist.set_shader_parameter("canopy_probes", preload("res://canopy_probes.png"))
	mist.set_shader_parameter("span",Vector2(310,7.5))
	var banks:Array[Vector3]=[
		Vector3(-106,3.7,geo.lake_spawn.y-36.), Vector3(185,4.25,geo.lake_spawn.y-83.),
		Vector3(-421,6.5,472), Vector3(306,7.5,330),
		Vector3(-299,6.8,-202), Vector3(166,5.,-318), Vector3(-198,7.2,-975),
	]
	for i in (4 if low else banks.size()):
		var bank:=_mesh(quad,mist,banks[i])
		bank.custom_aabb=AABB(Vector3(-143,-7,-143),Vector3(286,14,286))
		bank.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bank.layers=2
	var upper:=mist.duplicate() as ShaderMaterial
	upper.set_shader_parameter("span",Vector2(420,3.2))
	upper.set_shader_parameter("density",.63)
	for i in (3 if low else 6):
		var wisp:=_mesh(quad,upper,banks[i]+Vector3(66.,0.,-125.))
		wisp.position.y=6.3
		wisp.custom_aabb=AABB(Vector3(-220,-4,-220),Vector3(440,8,440))
		wisp.layers=2
		wisp.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shaft:=ShaderMaterial.new()
	var additive := Shader.new()
	additive.code = shader.code.replace("unshaded,","unshaded, blend_add,")
	shaft.shader=additive
	shaft.set_shader_parameter("canopy_probes", preload("res://canopy_probes.png"))
	shaft.set_shader_parameter("shaft",true)
	shaft.set_shader_parameter("span",Vector2(5.2,23.))
	var broad:=shaft.duplicate() as ShaderMaterial
	broad.set_shader_parameter("span",Vector2(7.7,28.5))
	broad.set_shader_parameter("density",.61)
	for i in (2 if low else 4):
		var godray:=_mesh(quad,broad,Vector3(-52.+i*51.,6.,geo.lake_spawn.y-37.-i*17.))
		godray.layers=2
		godray.custom_aabb=AABB(Vector3(-21,-21,-21),Vector3(42,42,42))
		godray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in (5 if low else 12):
		var uv:=geo.trail.sample_baked(12.+i*8.3)+Vector2(sin(i*2.11)*5.,cos(i*.8)*2.9)
		var ray:=_mesh(quad,broad if i%3==0 else shaft,geo.point(uv)+Vector3(-.5,6.0,0))
		ray.custom_aabb=AABB(Vector3(-18,-18,-18),Vector3(36,36,36))
		ray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


	var scenic_shafts: Array[Vector2] = [
		Vector2(402.0, 712.0), Vector2(436.0, 694.0), Vector2(368.0, 748.0), Vector2(452.0, 756.0),
		Vector2(342.0, -1768.0), Vector2(398.0, -1784.0), Vector2(368.0, -1820.0),
		Vector2(2040.0, 684.0), Vector2(2028.0, 660.0), Vector2(2052.0, 652.0),
		Vector2(-2502.0, -882.0), Vector2(-2538.0, -916.0), Vector2(-2380.0, -992.0),
	]
	for i in scenic_shafts.size():
		if low and i % 2 == 1 and i >= 4:
			continue
		var s_pos:= geo.point(scenic_shafts[i]) + Vector3(0.0, 9.5, 0.0)
		var s_ray:= _mesh(quad, broad if i % 2 == 0 else shaft, s_pos)
		s_ray.custom_aabb = AABB(Vector3(-22, -22, -22), Vector3(44, 44, 44))
		s_ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var rt_mat:= shaft.duplicate() as ShaderMaterial
	rt_mat.set_shader_parameter("canopy_gated", true)
	rt_mat.set_shader_parameter("span", Vector2(6.8, 26.0))
	rt_mat.set_shader_parameter("density", 0.82)
	var rt_quad:= QuadMesh.new()
	rt_quad.material = rt_mat
	var side:= 5 if low else 7
	_rt_shafts_mm = MultiMesh.new()
	_rt_shafts_mm.transform_format = MultiMesh.TRANSFORM_3D
	_rt_shafts_mm.mesh = rt_quad
	_rt_shafts_mm.instance_count = side * side
	_rt_shafts_mm.custom_aabb = AABB(Vector3(-8500.0, -64.0, -5700.0), Vector3(12000.0, 1800.0, 10000.0))
	var rt_batch:= MultiMeshInstance3D.new()
	rt_batch.name = "RayTracedCanopyShafts"
	rt_batch.multimesh = _rt_shafts_mm
	rt_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	land.add_child(rt_batch)
	_rt_shafts_cell = Vector2i(999999, 999999)
	_sync_rt_shafts(cam.global_position)

func _sync_rt_shafts(at: Vector3) -> void:
	if _rt_shafts_mm == null or geo == null:
		return
	const STEP:= 14.0
	var cx:= floori(at.x / STEP)
	var cz:= floori(at.z / STEP)
	var cell:= Vector2i(cx, cz)
	if cell == _rt_shafts_cell:
		return
	_rt_shafts_cell = cell
	var side:= 5 if low else 7
	var half:= side >> 1
	var idx:= 0
	for dz in range( - half, half + 1):
		for dx in range( - half, half + 1):
			var gx:= cx + dx
			var gz:= cz + dz
			var h1:= fposmod(sin(float(gx) * 127.1 + float(gz) * 311.7) * 43758.5453, 1.0)
			var h2:= fposmod(sin(float(gx) * 269.5 + float(gz) * 183.3) * 43758.5453, 1.0)
			var wx:= (float(gx) + 0.5) * STEP + (h1 - 0.5) * 9.0
			var wz:= (float(gz) + 0.5) * STEP + (h2 - 0.5) * 9.0
			var wy:= float(geo.height(Vector2(wx, wz)))
			_rt_shafts_mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(wx, wy, wz)))
			idx += 1

func _dust() -> void:
	dust=CPUParticles3D.new()
	var particles:=dust
	particles.amount=25 if low else 72
	particles.lifetime=8.0
	particles.preprocess=4
	particles.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents=Vector3(14,4.4,16)
	particles.gravity=Vector3(.04,.018,-.02)
	particles.initial_velocity_min=.1
	particles.initial_velocity_max=.38
	particles.direction=Vector3(.68,.17,.3)
	var q:=QuadMesh.new()
	q.size=Vector2(.12,.12)
	var light_particle:=ShaderMaterial.new()
	light_particle.shader=preload("res://shaders/summer_motes.gdshader")
	q.material=light_particle
	particles.mesh=q
	particles.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	land.add_child(particles)
	particles.position=cam.position+Vector3(0,1,-8)

func _spawn_frog(giant:bool) -> void:
	var frog:Node3D=nature.make_frog()
	land.add_child(frog)
	var start:Vector3
	if giant:
		start=Vector3(0,-2,0)
		frog.scale=Vector3.ONE*(3.0/.173)
		if api and region=="lake":api.message("湖心跃起了一只三米巨蛙！")
	else:
		var x:=drops_rng.randf_range(-51,-19)
		var z:=geo.shore_z(x)+drops_rng.randf_range(-.5,1.5)
		start=_point(x,z)
		start.y=maxf(.08,start.y)
		frog.rotation.y=drops_rng.randf_range(-1.0,1.0)
	frog.position=start
	frogs.append({"node":frog,"base":start,"age":0.0,"giant":giant,"life":4.6 if giant else drops_rng.randf_range(14,32),"seed":drops_rng.randf()*TAU})

func _set_hint(t:String) -> void:
	if t!=prompt:
		prompt=t
		if api:api.hint(t)

func _social_host(id: String) -> Node:
	match id:
		"cirno": return combat.encounter
		"rumia": return combat.rumia
		"aya": return aya_story
		"meiling": return meiling_story
	return null

func _social_point(id: String, host: Node) -> Vector3:
	return host.global_position + Vector3.UP*.6 if id == "aya" else host.actor.global_position + Vector3.UP*.6

func _social_available() -> bool:
	return (not combat.current_boss().active and not combat.is_frozen()
		and not pilot.is_summoning() and not tour_running and rhythm == null and not chests.is_locking_player())

func scarlet_front_door() -> Vector3:
	var front := Vector3(370.0, 0.0, -1860.78)
	front.y = _camera_floor(front)
	return front

func _door_available() -> bool:
	return is_instance_valid(scarlet) and _social_available() and pilot.position.distance_to(scarlet_front_door()) < 4.45

func _enter_mansion() -> void:
	if is_instance_valid(mansion_visit): return
	if not pack.quest_flags.get("meiling_defeated", false):
		if api: api.message("红美铃仍守着大门。先和她谈谈。")
		return
	if not ResourceLoader.exists(ScarletVisit.SCENE_PATH):
		if api: api.message("馆内场景暂不可用")
		return
	var scene := load(ScarletVisit.SCENE_PATH) as PackedScene
	if scene == null: return
	var visit := ScarletVisit.new()
	add_child(visit)
	if not visit.build(scene, self):
		visit.queue_free()
		return
	mansion_visit = visit
	visit.left.connect(_leave_mansion)
	visit.room_changed.connect(_on_mansion_room)
	_park_outside()
	lighting.taa.disable(cam)
	lighting.frame.hide()
	_sync_root_viewport()
	_reset_motion_input()
	combat.set_enabled(false)
	_clear_flight_effects()
	pack.mark_quest_flag("scarlet_interior_visited")
	_sync_journal()
	if is_instance_valid(combat.library_magic.overlay): combat.library_magic.overlay.hide()
	if api: api.interior_mode(true)
	visit.shared_hud.bind(visit)

func _on_mansion_room(id: String) -> void:
	if api and (api.has_method("scarletRoom") or (OS.has_feature("web") and api.scarletRoom)): api.scarletRoom(id)
	mansion_visit.shared_hud.refresh(mansion_visit)
	_sync_music()
	_sync_journal()

func _park_outside() -> void:
	# Artwork and AI descendants stop as a group, including the lake mirror.
	# Keep the HUD, audio fader and the active visit outside this sleep set.
	for node in get_children():
		if node==mansion_visit or node==api or node==music or node==sfx or node==journey_overlay: continue
		_parked_children[node] = node.process_mode
		node.process_mode = Node.PROCESS_MODE_DISABLED
		for view: SubViewport in node.find_children("*","SubViewport",true,false):
			_parked_viewports[view] = view.render_target_update_mode
			view.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _wake_outside() -> void:
	for node in _parked_children:
		if is_instance_valid(node): node.process_mode = _parked_children[node]
	for view in _parked_viewports:
		if is_instance_valid(view): view.render_target_update_mode = _parked_viewports[view]
	_parked_viewports.clear()
	_parked_children.clear()
	if is_instance_valid(scarlet): scarlet.set_world_time(world_time)

func _leave_mansion(save := true) -> void:
	if not is_instance_valid(mansion_visit): return
	var visit := mansion_visit
	visit.shared_hud.release(self)
	mansion_visit = null
	visit.hide()
	visit.set_physics_process(false)
	visit.queue_free()
	_sync_root_viewport()
	_reset_motion_input()
	_set_hint("")
	_wake_outside()
	RenderingServer.global_shader_parameter_set("genso_indoor", 0.0)
	_lighting(0.0)
	# Exterior raster budget may have changed while its rendering was parked.
	_apply_tier(visual_budget.tier,true)
	if api:
		api.interior_mode(false)
		api.flightMode(pilot.mounted)
		api.camera(pilot.first_person)
	_sync_music()
	_update_pilot_camera()
	lighting.reset_taa()
	if save: _sync_journal()

# The boot overlay and an indoor visit both veto the outdoor renderer.
# Releasing one must leave the other owner's veto intact.
func finish_boot_render() -> void:
	boot_render_pending = false
	_sync_root_viewport()

func _sync_root_viewport() -> void:
	get_viewport().disable_3d = boot_render_pending or is_instance_valid(mansion_visit)

func _exit_tree() -> void:
	if boot_render_pending or is_instance_valid(mansion_visit):
		get_viewport().disable_3d = false

func _nearby() -> void:
	selected={}
	if _door_available():
		selected = {"action": "scarlet_enter", "text": "推开红魔馆的正门" if pack.quest_flags.get("meiling_defeated", false) else "红魔馆正门 · 门番尚未放行"}
		_set_hint(str(selected.text))
		return
	if _at_drum():
		selected = {"action":"rhythm", "text":"神乐之夜"}
		_set_hint("神乐之夜")
		return
	var best:=INF
	for target in places:
		var reach:=5.5 if target.action=="sign" else 4.0
		var score:=_interaction_score(target.pos,reach)
		if score<best:
			best=score
			selected=target
	if Vector2(pilot.position.x,pilot.position.z).distance_squared_to(Geography.FOREST)<220.*220.:
		for i in items.size():
			var d:=items[i]
			if not is_instance_valid(d.node):continue
			var score:=_interaction_score(d.node.position,3.5)
			if score<best:
				best=score
				selected={"action":"pick","index":i,"text":"采集"+Inventory.ITEMS[d.kind]}

	if _social_available():
		for id: String in ["cirno","rumia","aya","meiling"]:
			var host := _social_host(id)
			if not host.can_rematch(): continue
			var score := _interaction_score(_social_point(id,host),7.)
			if score < best:
				best = score
				selected = {"action":"boss_visit", "id":id, "text":"与%s对话" % BossVisit.NAMES[id]}
		if meiling_story.can_talk():
			var guard_score := _interaction_score(_social_point("meiling",meiling_story),MeilingStory.TALK_RADIUS)
			if guard_score<best:
				best=guard_score
				selected={"action":"meiling_talk","text":"与红美铃对话"}
	if selected.get("action","") in ["boss_visit","meiling_talk"]:
		_set_hint(str(selected.text))
		return
	if combat.rumia.can_talk() and not combat.rumia.can_rematch():
		var fairy_score:=_interaction_score(combat.rumia.actor.global_position,6.)
		if fairy_score<best:selected={"action":"rumia_talk","text":"和露米娅说话"}
	var near_circle := shrines.nearest_interactable(pilot.position)
	if not near_circle.is_empty():
		var cid := str(near_circle.id)
		var label := ("进入 · " + str(near_circle.name)) if shrines.is_activated(cid) else ("激活 · " + str(near_circle.name))
		selected = {"action": "circle", "id": cid, "text": label}
	else:
		var near_chest := chests.nearest_interactable(pilot.position)
		if not near_chest.is_empty():
			selected = near_chest
	if selected.get("action","")=="offer" and pack.amounts[Inventory.COIN]>0:
		_set_hint("摇响铃绳，投入亮晶晶的文钱")
		return
	_set_hint(str(selected.get("text","")))

func _interaction_score(point:Vector3,reach:float)->float:
	var offset:=point-pilot.eye_anchor()
	var squared:=offset.length_squared()
	if squared>reach*reach:return INF
	var distance:=sqrt(squared)
	var view:=offset.dot(-pilot.aiming.z)/maxf(distance,.001)
	return distance*.24+(1.-view)*2.8 if view>=-.2 else INF

func start_dialogue(id: String, lines: Array, choices: Array = []) -> void:
	if dialogue_active: return
	dialogue_active = true
	_dialogue_id = id
	touch_move = Vector2.ZERO
	touch_rise = 0
	drag = false
	touch_turn = Vector2.ZERO
	_reset_motion_input()
	_set_tour(false)
	combat.set_enabled(false)
	if api:
		var payload := {"id":id,"lines":lines}
		if not choices.is_empty(): payload["choices"]=choices
		api.dialogue(JSON.stringify(payload))
	elif choices.is_empty():
		_finish_dialogue(id)

func _finish_dialogue(id: String) -> void:
	var origin := _dialogue_id
	if id.begins_with("meiling_") or origin.begins_with("meiling_"):
		if not dialogue_active: return
		if origin=="meiling_intro":
			if not id in ["meiling_intro","meiling_fight","meiling_leave"]: return
		elif id!=origin or not origin in ["meiling_accept","meiling_decline","meiling_outro"]:
			return
	dialogue_active = false
	_dialogue_id = ""
	if not paused and not suspended and not overview and cinematic <= 0.0:
		combat.set_enabled(true)
	if origin=="meiling_intro":
		meiling_story.accept_choice(id)
	elif id=="meiling_accept":
		meiling_story.finish_accepted()
	elif id=="meiling_decline":
		meiling_story.finish_declined()
	elif id=="meiling_outro":
		meiling_story.finish_reward()
	elif id == "cirno_intro":
		combat.encounter.begin()
	elif id == "rumia_intro":
		combat.rumia.begin_battle()
	elif id == "aya_intro":
		pack.mark_quest_flag("aya_met")
		_sync_journal()
		aya_story.fight.begin()
	elif id == "aya_outro":
		if api:
			api.message("靠近拾取天狗疾风羽和天狗的相机" if pack.camera_drop != Vector3.ZERO else "天狗风壁已散 · 靠近黑羽拾取天狗疾风羽")
	elif id == "tengu_camera" and api:
		api.message("获得天狗的相机 · 在留影中自拍")

func _interact() -> void:
	if is_instance_valid(mansion_visit):
		mansion_visit.interact()
		return
	if paused or suspended or dialogue_active or cinematic>0 or overview or chests.is_locking_player():return
	_nearby()
	if selected.is_empty():return
	match selected.action:
		"scarlet_enter":
			_enter_mansion()
			return
		"chest", "chest_lantern":
			_set_tour(false)
			chests.interact(selected)
			return
		"rhythm":
			_open_rhythm()
			return
		"circle":
			_set_tour(false)
			var cid := str(selected.get("id", ""))
			if shrines.is_activated(cid):
				if api: api.station("circle:" + cid)
			else:
				shrines.begin_activation(cid)
		"boss_visit":
			_open_journey_panel("boss_visit", selected.id)
			return
		"meiling_talk":
			meiling_story.trigger_intro()
			return
		"rumia_talk":combat.rumia.talk()
		"pick":
			var d:=items[int(selected.index)]
			if not pack.store_item(d.kind):
				if api:api.message("未能采集 · "+Inventory.ITEMS[d.kind])
				return
			d.node.queue_free()
			d.node=null
			d.wait=drops_rng.randf_range(40,75)
			_sync_journal()
			if api:api.message("已采集 · "+Inventory.ITEMS[d.kind])
		"hotpot","alchemy":
			_set_tour(false)
			if api:api.station(selected.action)
		"visit":
			_set_tour(false)
			pack.completed.visit=true
			var tea_heal: int = combat.heal_player(combat.MAX_HP)
			_sync_journal()
			if api:
				api.visit(pack.completed.hotpot,pack.completed.alchemy)
				if tea_heal > 0: api.message("在神社缘侧喝茶小憩 · 生命已回满（3/3）")
			else:print("已在缘侧拜访灵梦")
		"bell":
			shrine.ring()
			sfx.play("bell")
			if api:
				api.sfx("bell")
				api.message("铃声回荡在夏日的神社。")
		"offer":
			if _offer_coin():return
			shrine.offer()
			sfx.play("coin")
			if api:
				api.sfx("coin")
				api.message("已投入一枚赛钱")
		"sign":
			if combat.current_boss().active:return
			_set_tour(false)
			cinematic=4.7
			gold_trail.clear()
			pilot.view_pivot.visible=false
			cam.position=Vector3(2.1,2.9,13.5)
			cam.look_at(Vector3(0,2.6,0))
			_spawn_frog(true)
		"village_dragon":
			sfx.play("bell")
			combat.wild.buffs.start_luck()
			if api:
				api.sfx("bell")
				var cover := float(clouds.density) if is_instance_valid(clouds) else 0.35
				var eye_desc := "赤霞微光，似有暮色异变之兆" if (world_time > 390.0 or world_time < 55.0) else ("碧蓝澄澈，天际浮云流转" if cover > 0.5 else "明珠般晴朗通透")
				api.message("龙神像的双眸映出" + eye_desc + " · 龙神庇佑：3 分钟内擦弹回 P +50%！")
		"village_izakaya":
			var healed:= combat.heal_player(combat.MAX_HP)
			combat.add_power(40.0)
			sfx.play("coin")
			_sync_journal()
			if api:
				api.sfx("coin")
				var hp_note:= (" · 生命回满（%d/%d）" % [combat.hp, combat.MAX_HP]) if healed > 0 else ""
				api.message("魔理莎：「夜雀屋台的炭烤八目鳗真香啊，连夜盲都治好啦 DA☆ZE！」" + hp_note + " · 灵力 +40")
		"village_suzunaan":
			sfx.play("coin")
			if api:
				api.message("铃奈庵窗畔贴着《文文。新闻》与贷本返还札，店铃轻响 · 橱窗摆满新到的外来书与妖魔绘卷。")
		"village_notice":
			if api:
				api.message("高札场布告：北通稗田邸与寺子屋，柳桥北岸是铃奈庵与雾雨道具店，南岸是鲵吞亭与火见橹，东出稻荷祠，西临河童旧仓库，南跨太鼓大桥可往魔法森林。")
		"village_kirisame":
			sfx.play("coin")
			if api:
				api.sfx("coin")
				api.message("魔理莎：「老头子的雾雨道具店啊……挂牌擦得倒是挺亮，可惜店里不卖魔法道具，我就不进去打招呼啦 DA☆ZE！」")
		"village_geidontei":
			combat.add_power(25.0)
			sfx.play("coin")
			_sync_journal()
			if api:
				api.sfx("coin")
				api.message("鲵吞亭内飘出麦酒与关东煮的香气 · 看板娘美宵递来一杯清冽甘酒：「欢迎光临鲵吞亭，今夜也要喝得尽兴哦！」 · 灵力 +25")
		"village_hieda":
			sfx.play("bell")
			if api:
				api.sfx("bell")
				api.message("朱漆匾额题着「稗田邸」，门内池泉倒映石灯笼与红枫 · 阿求或许正在书斋里续写新一卷《幻想乡缘起》。")
		"village_terakoya":
			sfx.play("bell")
			if api:
				api.sfx("bell")
				api.message("竹垣内传来孩童朗诵《千字文》的书声 · 上白泽慧音正站在教场前，守护着人间之里绵延的历史。")
		"village_inari":
			combat.add_power(15.0)
			sfx.play("bell")
			_sync_journal()
			if api:
				api.sfx("bell")
				api.message("穿过田端稻荷祠的朱红鸟居，轻轻拍手祈愿 · 五谷丰登，旅途平安 · 灵力 +15")
		"village_kappa_store":
			sfx.play("coin")
			if api:
				api.sfx("coin")
				api.message("茅草屋檐下挂着「立入禁止」木牌，门缝隐约可见河童堆放的铜管给水架与外界显像管……「这儿果然藏着不少稀奇玩意儿 DA☆ZE！」")
	_nearby()

func _input(e:InputEvent) -> void:
	if paused or suspended or dialogue_active:return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_M and not e.shift_pressed:
		if not _native_ui or (api.root.visible and not api.bag.visible and not api.menu_panel.visible):
			_command(["atlas"])
			get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_I,KEY_TAB]:
		_command(["combat","autolock" if e.keycode == KEY_I else "switch_lock"])
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(mansion_visit):
		mansion_visit.handle(e)
		return
	if chests.is_mimic_trapped():
		if (e is InputEventKey and e.pressed and not e.echo) or (e is InputEventMouseButton and e.pressed):
			chests.struggle_mimic()
			return
	if combat.is_frozen():
		if (e is InputEventKey and e.pressed and not e.echo) or (e is InputEventMouseButton and e.pressed):
			combat.struggle_freeze()
			return
	if not api: combat.native_input(e)
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SPACE,KEY_Q,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:_set_tour(false)
		match e.keycode:
			KEY_Y: _open_rhythm()
			KEY_T:combat.command("autofire")
			KEY_O:combat.command("focus")
			KEY_E:_interact()
			KEY_R:_toggle_mount()
			KEY_SPACE:_ask_jump()
			KEY_C: _side_seat(not pilot.side_saddle)
			KEY_V:_set_perspective(not pilot.first_person)
			KEY_L:
				if not api:
					lighting_preview=(lighting_preview+2)%5-1
					_lighting()
			KEY_BRACKETLEFT:
				var label := face.cycle_manual_mood(-1)
				if api: api.message("✦ 表情：" + label + ("（动态自动切换）" if face.manual_mood == 0 else "（按 \\ 恢复自动）"))
			KEY_BRACKETRIGHT:
				var label := face.cycle_manual_mood(1)
				if api: api.message("✦ 表情：" + label + ("（动态自动切换）" if face.manual_mood == 0 else "（按 \\ 恢复自动）"))
			KEY_BACKSLASH:
				face.set_manual_mood(0)
				if api: api.message("✦ 表情：自动（随情境自然变化）")
			KEY_1, KEY_2, KEY_3, KEY_4:
				if not api: _build(["forest", "lake", "shrine", "village"][e.keycode - KEY_1])
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			drag = e.pressed
		elif e.pressed and not overview and cinematic <= 0 and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			pilot.zoom_by(-0.45)
			get_viewport().set_input_as_handled()
		elif e.pressed and not overview and cinematic <= 0 and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			pilot.zoom_by(0.45)
			get_viewport().set_input_as_handled()
	if e is InputEventMouseMotion and drag and not mobile and cinematic<=0:_look(e.relative)


func _look(delta:Vector2) -> void:
	_set_tour(false)
	var size:=get_viewport().get_visible_rect().size
	var radians_per_pixel:=2.75*sensitivity*_turn_boost()/maxf(1.0,minf(size.x,size.y))
	pilot.look(delta*radians_per_pixel)
	overview=false

func _water_view() -> void:
	if not is_instance_valid(_lake_surface): return
	_lake_surface.advance(elapsed, clouds.density if clouds else 0., pilot.swim.active, _perf_tier)
	if is_instance_valid(habitat): habitat.stream(cam.position,_perf_tier,elapsed,_lake_surface._wind)
	var line := _lake_surface.surface_height(cam.position)
	lighting.submersion = maxf(0.,line - cam.position.y) if pilot.swim.active else 0.
	terrain_tiles._material.set_shader_parameter("diving",lighting.submersion>0.)
	var swimming := pilot.swim.active and not pilot.mounted
	if _swim_controls != swimming:
		_swim_controls = swimming
		touch_rise = 0.
		running_touch = false
		if api: api.swimMode(_swim_controls)
	var wet := pilot.swim.active and (swimming or pilot.position.y < _lake_surface.surface_height(pilot.position))
	if wet and not _water_contact: sfx.play("water")
	_water_contact = wet
	var wind_amb := pilot.airspeed_mix if pilot.mounted and not wet else 0.0
	sfx.set_ambient(wind_amb, pilot.swim.active and pilot.swim.submerged)
	breath_meter.update_meter(pilot.swim,mobile,pilot.mounted)

func _lighting(dt:float=0.0) -> void:
	_water_view()
	_sync_rt_shafts(cam.global_position)
	var xz:=Vector2(cam.position.x,cam.position.z)
	var clearance:=cam.position.y-geo.height(xz)
	lighting.dusk_arena=combat.rumia.level
	var stage:=lighting.advance(world_time,lighting_preview,dt,geo.forest_weight(xz),clearance)
	if clouds:
		RenderingServer.global_shader_parameter_set("genso_cloud_flow",Vector4(clouds.drift.x,clouds.drift.y,clouds.density,lighting.cycle.tones.x))
	var lantern_glow:=1.-smoothstep(.13,.81,lighting.cycle.tones.x)
	for lantern in shrine_lights:
		lantern.visible=lantern_glow>.003
		lantern.light_energy=lantern_glow*.86
	if is_instance_valid(village):
		village.set_lantern_glow(lantern_glow)
	if api and displayed_phase!=stage:
		displayed_phase=stage
		api.clockPhase(stage)

func _advance_world_clock(dt: float) -> void:
	var total := world_time+dt
	world_day += floori(total/Lighting.Clock.SECONDS)
	world_time = fposmod(total,Lighting.Clock.SECONDS)

func _process(dt:float) -> void:
	if paused or suspended:return
	if is_instance_valid(mansion_visit):
		_advance_world_clock(dt)
		mansion_visit.set_clock(world_time)
		# Use the current room's frame budget only, not parked outdoor bullets.
		_apply_tier(visual_budget.advance(dt,mansion_visit.raster_load()))
		return
	if dialogue_active:
		meiling_story.step_dialogue(dt)
		return
	combat.set_enabled(not overview and cinematic <= 0.0 and not pilot.is_summoning())
	combat.prepare_pose()
	_advance_world_clock(dt)
	if is_instance_valid(scarlet): scarlet.set_world_time(world_time)
	if clouds: clouds.advance(world_time, dt)
	if is_instance_valid(village): village.residents.step(dt,cam.global_position,world_time>450. or world_time<48.,low)
	if not pack.rest_seconds.is_empty():
		var returned := pack.advance_rest(dt)
		if "rumia" in returned:combat.rumia.revive()
		if "cirno" in returned: combat.encounter.return_to_lake()
		rest_save_elapsed += dt
		if not returned.is_empty() or rest_save_elapsed >= 5.0: _sync_journal()
	elapsed+=dt
	if cinematic<=0 and touch_turn!=Vector2.ZERO:
		pilot.look(touch_turn*sensitivity*_turn_boost())
		overview=false
	touch_turn=Vector2.ZERO
	if cinematic>0:
		cinematic-=dt
		if cinematic<=0:
			_update_pilot_camera()
			_nearby()
	elif tour_running:
		_tour(dt)
	else:
		_move_player(dt)
	combat.advance(dt)
	if meadow:
		meadow.stream(pilot.position)
		meadow_state.advance(dt,pilot.position,combat.wind_strength)
	shrines.step(dt, pilot.position)
	chests.step(dt, pilot.position)
	aya_story.step(dt, pilot.position, paused or suspended or dialogue_active or overview or cinematic > 0.0 or combat.current_boss().active or rhythm != null or chests.is_locking_player())
	meiling_story.step(dt,pilot.position)
	quests.step(dt, pilot.position, combat.current_boss().active)
	_step_perf_governor(dt)
	_lighting(dt)
	var planar_speed:=Vector2(pilot.velocity.x,pilot.velocity.z).length()
	face.focus_mode = combat.focus_weight
	face.diving_submerged = pilot.swim.active and pilot.swim.submerged
	face.oxygen_ratio = clampf(pilot.swim.oxygen / 30.0, 0.0, 1.0)
	face.talking = dialogue_active
	if chests.is_mimic_trapped():
		face.trigger_hit(0.35)
	face.tick(dt, planar_speed, pilot.bank, clampf(pilot.lift_pitch / .16, -1., 1.),
		pilot.mounted, pilot.boost_weight, pilot.summon_smile)
	var powered_flight := pilot.mounted and not pilot.is_summoning() and not overview and cinematic <= 0.0
	var sprint_fov := 4.5 if (not pilot.mounted and not overview and cinematic <= 0.0 and planar_speed > 2.0 and (running_touch if mobile else Input.is_key_pressed(KEY_SHIFT))) else 0.0
	var base_fov := 64.0+sprint_fov
	if powered_flight and not tour_running:
		var rush := 6.2*pilot.airspeed_mix + 4.4*pilot.boost_weight + 1.8*pilot.thrust
		base_fov = 68.5 + rush*(1.-pilot.combat_aim_weight*.78)
	elif pilot.swim.active:
		base_fov = 68. if pilot.swim.submerged else 65.
	cam.fov = lerpf(cam.fov, base_fov + combat.fov_kick, 1.0 - exp(-dt * 4.6))
	var airborne := powered_flight and not _water_contact
	# Velocity-driven flight radial motion blur (zero when walking/idle/swimming, crisp protected center).
	var target_blur := 0.0
	var target_center := Vector2(0.5, 0.47)
	if airborne and not tour_running:
		var spd := pilot.velocity.length()
		var speed_factor := smoothstep(9.0, 44.0, spd)
		var dive_bonus := smoothstep(6.0, 26.0, -pilot.velocity.y) * 0.28
		var raw_blur := clampf(speed_factor * 0.34 + pilot.boost_weight * 0.48 + pilot.thrust * 0.14 + dive_bonus, 0.0, 0.88)
		target_blur = raw_blur * (1.0 - pilot.combat_aim_weight * 0.72)
		target_center = Vector2(
			clampf(0.5 - pilot.bank * 0.08, 0.42, 0.58),
			clampf(0.47 - clampf(pilot.lift_pitch, -0.35, 0.35) * 0.10, 0.40, 0.55)
		)
	_flight_blur = lerpf(_flight_blur, target_blur, 1.0 - exp(-dt * (6.5 if target_blur > _flight_blur else 9.0)))
	_flight_blur_center = _flight_blur_center.lerp(target_center, 1.0 - exp(-dt * 8.0))
	lighting.set_flight_blur(_flight_blur, _flight_blur_center, clampf(0.30 + pilot.boost_weight * 0.42, 0.0, 0.85))
	var allow_taa := not overview and not tour_running and cinematic <= 0.0 and not lighting.portable and not OS.has_feature("android")
	lighting.update_taa(cam, allow_taa)
	var contact := FlightAtmosphere.update(geo, pilot.global_position, pilot.velocity,
		airborne, pilot.launch_origin, pilot.launch_impact, pilot.launch_age, dt)
	flight_spray.update_spray(dt, pilot.global_position, pilot.velocity, contact)
	motion_traces.advance(cam,pilot.velocity,lighting.submersion>0.,powered_flight,_perf_tier)
	var tip:=pilot.broom_visual.to_global(Vector3(0,0,1.25))
	gold_trail.update_trail(dt, tip, airborne,
		pilot.velocity.length(),cam.global_position)
	for i in items.size():
		if items[i].node==null:
			items[i].wait-=dt
			if items[i].wait<=0:_grow(i)
	sim_accum+=dt
	if cinematic>0 or cam.position.distance_squared_to(geo.point(geo.lake_spawn))<250.*250. or sim_accum>.7:
		_lake_life(sim_accum)
		sim_accum=0
	position_tick-=dt
	if position_tick<=0:
		position_tick=.27
		_update_region()
		_update_position()
		var altitude:=cam.position.y-_camera_floor(cam.position)
		if overview or not pilot.first_person:
			cam.near=lerpf(.12,2.8,smoothstep(25,390,altitude))
		dust.emitting=altitude<24 and region!="ridge" and not pilot.swim.submerged
		dust.position=cam.position-cam.global_basis.z*7.0+Vector3.UP*2
	hint_tick-=dt
	if hint_tick<=0:
		hint_tick=.16
		_nearby()

func _notification(what: int) -> void:
	if what == NOTIFICATION_OS_MEMORY_WARNING and not _memory_pressure and is_inside_tree():
		_memory_pressure = true
		android_recovery = true
		_reduce_memory.call_deferred()

func _reduce_memory() -> void:
	if not is_inside_tree() or not is_instance_valid(lighting): return
	lighting.limited_shadows = true
	cam.far = minf(cam.far,1750.)
	_configure_visuals(visual_budget.profile)
	_update_render_scale()

func _configure_visuals(profile: String) -> void:
	var was_portable: bool = lighting.portable
	var changed := visual_budget.profile != profile
	# Windows also launches through AndroidHUD. Control scheme does not identify the GPU.
	lighting.portable = OS.has_feature("android") or _web_handheld or "--native-ui" in OS.get_cmdline_user_args()
	_apply_tier(visual_budget.configure(profile,lighting.portable,android_recovery,_visual_fixed),changed or was_portable != lighting.portable)

func _apply_tier(tier: int, force := false) -> void:
	if _perf_tier == tier and not force: return
	_perf_tier = tier
	if is_instance_valid(mansion_visit):
		var indoor_q: float = [0.92, 0.65, 0.3][tier] if OS.has_feature("android") else Lighting.QUALITY.STRENGTH[tier]
		RenderingServer.global_shader_parameter_set("genso_visual_quality", indoor_q)
		_update_render_scale()
		if not OS.has_feature("android"):
			mansion_visit.apply_quality(tier)
		elif mansion_visit.environment != null:
			mansion_visit.environment.glow_enabled = false
		return
	lighting.set_perf_tier(tier)
	# Order matters: the mobile edge finish overrides the lighting defaults.
	_update_render_scale()
	if is_instance_valid(clouds): clouds.set_perf_tier(tier)
	if is_instance_valid(terrain_tiles): terrain_tiles.set_shadow_budget(tier)
	if is_instance_valid(_lake_surface): _lake_surface.mirror.set_budget(tier)

static func android_safe_scale(tier: int, pixels: Vector2i, base_scale: float) -> float:
	var t := clampi(tier, 0, 2)
	var short_edge := maxi(1, mini(pixels.x, pixels.y))
	var long_edge := maxi(1, maxi(pixels.x, pixels.y))
	var short_cap: float = [900.0, 800.0, 720.0][t]
	var long_cap: float = [2040.0, 1780.0, 1600.0][t]
	return clampf(minf(base_scale, minf(short_cap / float(short_edge), long_cap / float(long_edge))), 0.25, 1.0)

func _apply_deferred_render_scale() -> void:
	var scale := _pending_render_scale
	_pending_render_scale = -1.0
	if not is_inside_tree() or scale <= 0.0: return
	var viewport := get_viewport()
	var pixels := get_window().size
	if pixels.x <= 0 or pixels.y <= 0: return
	var area := pixels.x * pixels.y
	var samples := VisualBudget.samples(_perf_tier, roundi(area * scale * scale), lighting.portable, OS.has_feature("web"), android_recovery)
	# Release samples before enlarging a buffer. Never allocate the intermediate
	# combination of old high MSAA and new 4K size during a settings change.
	if viewport.msaa_3d > samples:
		viewport.msaa_3d = samples
	if not is_equal_approx(viewport.scaling_3d_scale, scale):
		viewport.scaling_3d_scale = scale
	if viewport.msaa_3d != samples:
		viewport.msaa_3d = samples
	if is_instance_valid(mansion_visit):
		mansion_visit.adjust_size()
	# The screen copy is at output size even when the 3D pass is scaled.
	var compact := lighting.portable or _perf_tier == 2
	var can_filter := not android_recovery and visual_budget.profile != "low" and not is_instance_valid(mansion_visit)
	if compact:
		can_filter = can_filter and area <= 2800000 and not lighting.limited_shadows
	lighting.frame.visible = can_filter
	lighting.film.set_shader_parameter("edge_filter", can_filter)
	lighting.film.set_shader_parameter("compact", compact)
	lighting.film.set_shader_parameter("source_scale", scale)

func _update_render_scale() -> void:
	if _perf_tier < 0 or not is_inside_tree(): return
	var pixels := get_window().size
	if pixels.x <= 0 or pixels.y <= 0: return
	var scale := VisualBudget.scale_for(_perf_tier,pixels,lighting.portable,android_recovery,visual_budget.profile=="high")
	if OS.has_feature("android"):
		scale = android_safe_scale(_perf_tier, pixels, scale)
	# Coalesce resize, profile and load updates into a single allocation.
	if _pending_render_scale < 0.: _apply_deferred_render_scale.call_deferred()
	_pending_render_scale = scale
	# Keep the readout honest on resize and on thermal/load-related changes.
	if OS.has_feature("web") and api and api.graphicsTier:
		api.graphicsTier(_perf_tier,roundi(pixels.x*scale),roundi(pixels.y*scale))
	elif api and api.has_method("graphicsTier"):
		api.graphicsTier(_perf_tier)

func _step_perf_governor(dt: float) -> void:
	var shots: int = combat.encounter.field.enemy.count + combat.rumia.field.enemy.count + combat.wild.field.enemy.count + aya_story.fight.field.count + meiling_story.fight.field.count + combat.rainbow.count
	_apply_tier(visual_budget.advance(dt,shots))

func _move_player(dt:float) -> void:
	if chests.is_locking_player():
		_update_pilot_camera(dt)
		return
	if combat.is_frozen() and not pilot.swim.active:
		pilot.velocity = pilot.velocity.lerp(Vector3.ZERO, 1.0 - exp(-dt * 14.0))
		jump_requested = false
		_update_pilot_camera(dt)
		return
	var axes:=touch_move
	var up:=touch_rise
	if not mobile:
		axes.x+=float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
		axes.y+=float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
		var descending := Input.is_key_pressed(KEY_Q)
		if not descending or not pilot.mounted:
			_descent_since = -1
		elif _descent_since<0:
			_descent_since = Time.get_ticks_msec()
		up+=float(Input.is_key_pressed(KEY_SPACE))-float(descending)
	if overview:
		if axes.length_squared()<.003 and absf(up)<.03 and not jump_requested:return
		overview=false
	var before := pilot.position
	pilot.touch_steering = mobile
	if pilot.mounted:
		if combat.is_frozen():
			axes = Vector2.ZERO
			up = 0.
		_fly(dt, axes, up)
	else:
		var bed := _land_floor(before)
		var surface := _lake_surface.surface_height(before) if bed < -.6 else 0.
		if not pilot.swim.active and bed < -1.03 and before.y < surface-.91:
			pilot.swim.enter(pilot,surface,bed)
		if pilot.swim.active:
			# Q remains a spell key. Shift only dives while swimming.
			if not mobile: up = float(Input.is_key_pressed(KEY_SPACE))-float(Input.is_key_pressed(KEY_SHIFT))
			if combat.is_frozen():
				axes = Vector2.ZERO
				up = 0.
			pilot.swim.step(pilot,dt,axes,up,surface,_land_floor,_walk_blocked)
		else:
			var sprint:=running_touch if mobile else Input.is_key_pressed(KEY_SHIFT)
			pilot.step_ground(minf(dt,.09),axes,sprint,jump_requested,_land_floor,_walk_blocked)
	aya_story.fight.constrain(dt)
	meiling_story.fight.constrain(dt)
	limit_rider_motion(before)
	if pilot.mounted: _check_ridge(before,pilot.position)
	jump_requested=false
	_update_pilot_camera(dt)

func _tree_hit(a: Vector3,b: Vector3,radius: float) -> Vector4:
	var hit := regional.tree_contact(a,b,radius)
	var prop := combat.terrain.rider_contact(a,b,radius)
	if prop.w<hit.w: hit=prop
	if is_instance_valid(scarlet):
		var manor := scarlet.contact(a,b,radius)
		if manor.w<hit.w: hit=manor
	if is_instance_valid(village):
		var town:= village.contact(a, b, radius)
		if town.w < hit.w: hit = town
	if is_instance_valid(sunfield):
		var sun_hit:=sunfield.contact(a,b,radius)
		if sun_hit.w<hit.w:hit=sun_hit
	for site in new_sites:
		var detail:=site.contact(a,b,radius)
		if detail.w<hit.w:hit=detail
	return hit

func limit_rider_motion(start: Vector3) -> void:
	var delta := pilot.position-start
	if delta.length_squared()<1e-10: return
	var pos := start
	for attempt in 3:
		var low_sphere := Vector3.UP*(.18 if pilot.mounted else .43)
		var hit := _tree_hit(pos+low_sphere,pos+delta+low_sphere,.39)
		var high_sphere := Vector3.UP*(1.02 if pilot.mounted else 1.28)
		var upper := _tree_hit(pos+high_sphere,pos+delta+high_sphere,.32)
		if upper.w<hit.w: hit=upper
		if hit.w>1.:
			pos+=delta
			break
		var n := Vector3(hit.x,hit.y,hit.z)
		if not pilot.mounted and pilot.grounded and absf(n.y)<.85:
			n.y=0.
			n=n.normalized()
		pos+=delta*maxf(0.,hit.w-.015/maxf(.015,delta.length()))
		delta=(delta*(1.-hit.w)).slide(n)
		if pilot.velocity.dot(n)<0.: pilot.velocity=pilot.velocity.slide(n)
		if delta.length_squared()<1e-7: break
	pilot.position=pos
	var floor_y := _land_floor(pos) if not pilot.mounted or pilot.swim.active else _camera_floor(pos)
	if pilot.mounted: floor_y+=MODEL_CLEARANCE
	pilot.position.y=maxf(floor_y,pos.y)
	if not pilot.mounted and pilot.grounded: pilot.position.y=floor_y

func _side_seat(value: bool) -> void:
	if value and (not pilot.mounted or pilot.is_summoning() or combat.mode in ["charge","spark","laser"]
			or paused or suspended or dialogue_active or combat.is_frozen() or chests.is_locking_player()): return
	pilot.side_saddle = value
	if api: api.seatMode(value)

func _fly(dt:float, axes:Vector2, up:float) -> void:
	var old:=pilot.position
	var water := pilot.swim
	var old_floor := _camera_floor(old)
	var immersed := water.active and old.y < MODEL_CLEARANCE
	var water_drag := smoothstep(0.,1.05,MODEL_CLEARANCE-old.y) if immersed else 0.
	if water.recovering:
		up = 1. if old.y < MODEL_CLEARANCE else maxf(up,0.)
		axes *= .50
	var clearance:=old.y-old_floor
	var haste:=1.
	var buoyancy:=1.
	if elapsed<buff_until:
		if buff in [7,9,Inventory.GALE_TONIC]:haste=1.25
		if buff in [8,9]:buoyancy=1.45
		elif buff in [4,5,6,Inventory.NECTAR]:buoyancy=1.10
	var boost := running_touch if mobile else Input.is_key_pressed(KEY_SHIFT)
	if pilot.side_saddle and combat.mode in ["charge","spark","laser"]: _side_seat(false)
	pilot.step(dt, axes, up, speed_mode, boost and not water.recovering, haste, buoyancy, water_drag)
	if pilot.is_summoning():
		if water.active:
			water.breathe(dt,1.,0.,pilot.FLIGHT_EYES)
			if water.oxygen >= water.CAPACITY: water.reset()
		return
	pilot.position.x=clampf(pilot.position.x,Geography.MIN_BOUND.x,Geography.MAX_BOUND.x)
	pilot.position.z=clampf(pilot.position.z,Geography.MIN_BOUND.y,Geography.MAX_BOUND.y)
	var bed := _land_floor(pilot.position)
	# Keep automatic skimming until the player deliberately presses descend.
	# Permit moving up a sloping bank without snapping to sea level mid-dive.
	# Short Q taps are reserved for the spell. Match its 220 ms threshold.
	var deliberate := up < -.1 and (mobile or (_descent_since>=0 and Time.get_ticks_msec()-_descent_since>=220))
	var diving := bed < 0. and (immersed or (deliberate and bed < -1.03))
	var ground := bed if diving else maxf(0.,bed)
	if diving and pilot.position.y < MODEL_CLEARANCE:
		# Catch fast descents even if a single frame would cross the waterline
		# and hit the bottom. The following steps converge to water speed.
		var start := minf(old.y,MODEL_CLEARANCE)
		pilot.position.y = maxf(pilot.position.y,start-7.2*dt)
		pilot.velocity.y = clampf(pilot.velocity.y,-7.2,7.2)
		water.active = true
	if not diving and absf(up)<.01 and clearance<1.8 and pilot.launch_age > .075:
		# Skim uphill safely. Over a cliff the broom keeps its vertical
		# momentum instead of snapping down onto the falling terrain.
		var rise := ground-old_floor
		pilot.position.y+=maxf(rise,-dt*1.4) if pilot.velocity.y<=.4 else maxf(0.,rise)
	pilot.position.y=clampf(pilot.position.y,ground+MODEL_CLEARANCE,6200.)
	if pilot.position.y <= ground+MODEL_CLEARANCE and pilot.velocity.y<0.: pilot.velocity.y = 0.
	if pilot.position.y >= 6200. and pilot.velocity.y>0.: pilot.velocity.y = 0.
	if water.active:
		var level := _lake_surface.surface_height(pilot.position) if bed < 0. else 0.
		water.breathe(dt,pilot.position.y,level,pilot.FLIGHT_EYES)
		if water.recovering and pilot.position.y >= MODEL_CLEARANCE and pilot.velocity.y>0.:
			pilot.velocity.y = 0.
		if pilot.position.y >= MODEL_CLEARANCE and water.oxygen >= water.CAPACITY:
			water.reset()

func _ask_jump() -> void:
	if not pilot.mounted and not paused and not suspended and cinematic<=0:
		jump_requested=true

func _reset_motion_input() -> void:
	pilot.velocity.x=0.0
	pilot.velocity.z=0.0
	if pilot.mounted or pilot.grounded:
		pilot.velocity.y=0.0
	jump_requested=false

func _toggle_mount() -> void:
	if paused or suspended or dialogue_active or overview or cinematic>0:
		return
	_set_tour(false)
	var floor_y:=_camera_floor(pilot.position)
	if pilot.mounted:
		var estate_obstacle := is_instance_valid(scarlet) and scarlet.blocks(Vector3(pilot.position.x,floor_y,pilot.position.z))
		var village_obstacle:= is_instance_valid(village) and village.blocks(Vector3(pilot.position.x, floor_y, pilot.position.z))
		if pilot.position.y - floor_y > 2.6 or _walk_blocked(pilot.position) or estate_obstacle or village_obstacle:
			if api:api.message("请先贴近地面或水面，再收起扫帚")
			return
		var oxygen := pilot.swim.oxygen
		var recovering := pilot.swim.recovering
		var eyes := pilot.eye_anchor().y
		_set_mount(false)
		var bed := _land_floor(pilot.position)
		pilot.position.y=bed
		if bed < -1.03:
			var level := _lake_surface.surface_height(pilot.position)
			pilot.swim.enter(pilot,level,bed)
			pilot.position.y = maxf(bed,minf(pilot.position.y,eyes-pilot.GROUND_EYES))
			pilot.swim.oxygen = oxygen
			pilot.swim.recovering = recovering
			pilot.swim.breathe(0.,pilot.position.y,level,pilot.GROUND_EYES)
	elif pilot.swim.active:
		if pilot.swim.submerged or pilot.swim.recovering:
			if api: api.message("请先回到水面换气")
			return
		pilot.position.y = floor_y
		var oxygen := pilot.swim.oxygen
		_set_mount(true,true)
		if oxygen < pilot.swim.CAPACITY:
			pilot.swim.active = true
			pilot.swim.oxygen = oxygen
	elif pilot.grounded:
		pilot.position.y = floor_y
		_set_mount(true, true)
	_update_pilot_camera()

func _set_mount(mounted: bool, animate: bool = false) -> void:
	if pilot.side_saddle: _side_seat(false)
	pilot.set_mounted(mounted, animate)
	if mounted and animate: sfx.play("broom_mount")
	running_touch=false
	jump_requested=false
	touch_rise=0.0
	if api:api.flightMode(mounted)

func _walk_blocked(pos:Vector3) -> bool:
	var xz:=Vector2(pos.x,pos.z)
	if not Rect2(Geography.MIN_BOUND,Geography.MAX_BOUND-Geography.MIN_BOUND).has_point(xz):
		return true
	return _solid_scenery(pos)

func _solid_scenery(pos:Vector3) -> bool:
	if is_instance_valid(sunfield) and sunfield.blocks(pos):return true
	for site in new_sites:
		if site.blocks(pos):return true
	if is_instance_valid(scarlet) and scarlet.blocks(pos): return true
	if is_instance_valid(village) and village.blocks(pos): return true
	var local:=pos-shrine.position
	if absf(local.y - Shrine.DRUM.y) < 1.35 and Vector2(local.x - Shrine.DRUM.x,local.z - Shrine.DRUM.z).length_squared() < .95:
		return true
	if local.y>4.25:
		return false
	var p:=Vector2(local.x,local.z)
	if Rect2(-4.5,-7.6,9.0,7.9).has_point(p):
		return true
	if p.x>17.98 and p.x<40.26 and p.y>-21.61 and p.y< -12.23:
		var wall:=p.x<18.26 or p.x>39.97 or p.y< -21.28
		return wall or (p.y> -12.53 and (p.x<27.65 or p.x>30.48))
	return false

func _camera_floor(pos:Vector3)->float:
	return maxf(0.,_land_floor(pos))

func _land_floor(pos:Vector3)->float:
	var floor_y:=_height(pos.x,pos.z)
	if is_instance_valid(sunfield):floor_y=maxf(floor_y,sunfield.walk_height(pos))
	for site in new_sites:
		floor_y=maxf(floor_y,site.walk_height(pos))
	if is_instance_valid(scarlet):
		if Geography.Scarlet.on_deck(Vector2(pos.x,pos.z)):
			return maxf(floor_y,scarlet.walk_height(pos))
		var p := Vector2(pos.x,pos.z)-Geography.Scarlet.ORIGIN
		var gate_edge := Geography.Scarlet.FRONT
		if absf(p.x)<2.37 and p.y>gate_edge and p.y<gate_edge+1.75:
			return maxf(floor_y,lerpf(Geography.Scarlet.DECK,floor_y,smoothstep(gate_edge,gate_edge+1.75,p.y)))
	if is_instance_valid(village):
		var vh:= village.walk_height(pos)
		if vh > -900.0:
			floor_y = maxf(floor_y, vh)
	var local:=pos-shrine.position
	if shrine.contains_floor(local.x,local.z):
		floor_y=maxf(floor_y,shrine.position.y+shrine.ground_height(local.x,local.z))
	return floor_y

func _lake_life(dt:float) -> void:
	frog_tick-=dt
	if frog_tick<=0:
		frog_tick=drops_rng.randf_range(8,18)
		_spawn_frog(drops_rng.randf()<.005)
	for i in range(frogs.size()-1,-1,-1):
		var f:=frogs[i]
		f.age+=dt
		if f.age>=f.life:
			f.node.queue_free()
			frogs.remove_at(i)
			continue
		var base:Vector3=f.base
		if f.giant:
			var t:float=f.age/f.life
			f.node.position=base+Vector3(0,6.7*sin(t*PI),t*3.3)
			f.node.rotation.x=cos(t*PI)*-.22
		else:
			var t:=fmod(float(f.age)+float(f.seed),4.6)
			var hop:=sin(PI*clampf(t/.75,0,1))
			f.node.position=base+Vector3(sin(f.age*.32)*.39,hop*.31,cos(f.age*.32)*.44)
	for f in fishes:
		var a:float=elapsed*.42+f.phase
		f.node.position=f.origin+Vector3(cos(a)*.72,0,sin(a)*.37)
		f.node.rotation.y=atan2(-sin(a)*.72,cos(a)*.37)


func _update_position() -> void:
	_sync_rt_shafts(cam.global_position)
	if api:
		api.position(pilot.position.x,pilot.position.z,pilot.yaw)
		var remaining:=maxf(0.0,buff_until-elapsed)
		api.telemetry(pilot.position.y,pilot.velocity.length(),remaining,buff,combat.wild.status())
		if api.has_method("radar") or OS.has_feature("web"):
			var pts: Array = combat.radar_points(pilot.position)
			for id: String in ["cirno","rumia","aya","meiling"]:
				var host := _social_host(id)
				if not host.can_rematch(): continue
				var p := _social_point(id,host)
				if Vector2(p.x-pilot.position.x,p.z-pilot.position.z).length_squared() <= 420.*420.:
					pts.append([roundi(p.x),roundi(p.z),7])
			pts.append_array(shrines.radar_entries(pilot.position))
			pts.append_array(chests.radar_entries(pilot.position))
			if not aya_story.can_rematch(): pts.append_array(aya_story.radar_entries(pilot.position))
			if not meiling_story.can_rematch(): pts.append_array(meiling_story.radar_entries(pilot.position))
			pts.append_array(quests.radar_entry())
			api.radar(JSON.stringify(pts))

func _set_tour(enable:bool) -> void:
	if enable==tour_running:return
	if enable and (pilot.swim.submerged or pilot.swim.recovering): return
	tour_running=enable
	if enable:
		if not pilot.mounted or pilot.is_summoning():
			_set_mount(true)
			pilot.position.y=maxf(pilot.position.y,_camera_floor(pilot.position)+MODEL_CLEARANCE)
		tour_offset=geo.trail.get_closest_offset(Vector2(pilot.position.x,pilot.position.z))
		tour_direction=-1.0 if tour_offset>geo.trail.get_baked_length()*.86 else 1.0
		tour_time=0.0
		tour_entry=pilot.position
		overview=false
		pilot.velocity=Vector3.ZERO
	if api:api.touring(tour_running)

func _tour(dt:float) -> void:
	var length:=geo.trail.get_baked_length()
	tour_time+=dt
	var closest:=minf(tour_offset,minf(absf(tour_offset-geo.lake_offset),length-tour_offset))
	var cruise:=smoothstep(30,300,closest)
	var speed:=lerpf(7.4,91,cruise)
	tour_offset=clampf(tour_offset+tour_direction*dt*speed,0,length)
	var uv:=geo.trail.sample_baked(tour_offset,true)
	var ahead:=geo.trail.sample_baked(clampf(tour_offset+tour_direction*lerpf(11,95,cruise),0,length),true)
	var shore_view:=1.-smoothstep(18,150,absf(tour_offset-geo.lake_offset))
	var approach:=smoothstep(length-61.0,length-24.0,tour_offset)
	var height:=lerpf(3.4+shore_view*10.6+cruise*54.,2.05,approach)
	var target:=geo.point(uv)+Vector3.UP*height
	var blend:=smoothstep(0,2.5,tour_time)
	var seat:=tour_entry.lerp(target,blend)
	var look:=geo.point(ahead)+Vector3.UP*(height*.76)
	look=look.lerp(Vector3(18,9.,geo.lake_spawn.y-140.),shore_view*.44*(1.0-approach))
	if tour_direction>0:
		look=look.lerp(shrine.position+Vector3(0,2.35,-2),smoothstep(length-31,length-4,tour_offset))
	if seat.distance_squared_to(look)>.01:
		var previous:=pilot.position
		pilot.snap(seat,look)
		pilot.velocity=(seat-previous)/maxf(dt,.001)
		if pilot.pose_rider.is_valid():
			pilot.pose_rider.call(dt,0.0,0.0,pilot.velocity.length())
	_update_pilot_camera()
	if tour_offset<=.01 or tour_offset>=length-.01:_set_tour(false)

func _return_to_title() -> void:
	if is_instance_valid(journey_overlay) or dialogue_active: return
	_sync_journal()
	if api and not api.last_save_ok:
		api.message("存档失败")
		return
	_command(["pause",true])
	get_tree().change_scene_to_file.call_deferred("res://title.tscn")

func _open_journey_panel(kind: String, id := "") -> void:
	if is_instance_valid(journey_overlay) or dialogue_active or suspended: return
	if kind == "boss_visit":
		if not _social_available(): return
		var host := _social_host(id)
		if host == null or not host.can_rematch() or _interaction_score(_social_point(id,host),7.) == INF: return
	elif not api and kind != "atlas": return
	if kind == "photo" and (chests.is_locking_player() or pilot.is_summoning()): return
	_set_tour(false)
	_command(["pause",true])
	if kind == "atlas":
		touch_move = Vector2.ZERO
		touch_rise = 0.
		if _native_ui: api.release_controls()
	if api:
		if kind == "atlas" and OS.has_feature("web"): api.atlasMode(true)
		else: api.photoMode(true)
	Input.emulate_mouse_from_touch = kind != "atlas"
	journey_overlay = CanvasLayer.new()
	journey_overlay.layer = 50
	add_child(journey_overlay)
	var surface := Control.new()
	journey_overlay.add_child(surface)
	var metrics := get_viewport()
	var fit := func():
		var viewport := metrics.get_visible_rect().size
		if kind == "boss_visit":
			# Fit for portrait mobile Web as well as landscape. Keep large tap targets.
			var k := minf(viewport.x / 423., viewport.y / 540.)
			if k > 0.:
				surface.size = viewport/k
				surface.scale = Vector2.ONE*k
		else:
			preload("res://scripts/ui/journey_style.gd").fit(surface,viewport)
	surface.tree_exiting.connect(func(): metrics.size_changed.disconnect(fit))
	metrics.size_changed.connect(fit)
	fit.call()
	if kind == "atlas":
		atlas = TravelAtlas.new()
		atlas.setup(self)
		surface.add_child(atlas)
		atlas.closed.connect(_close_journey_panel)
	elif kind == "save":
		var slots := preload("res://scripts/ui/save_slots.gd").new()
		slots.writing = true
		surface.add_child(slots)
		slots.cancelled.connect(_close_journey_panel)
		slots.chosen.connect(func(slot: int):
			_sync_journal(false)
			var voyage := get_node("/root/Voyage")
			if not voyage.write_slot(slot,JSON.stringify(journal_snapshot)):
				slots.note.text = "存档失败"
				return
			_close_journey_panel()
			api.message("已保存至存档 0%d" % slot))
	elif kind == "boss_visit":
		var visit := BossVisit.new()
		visit.boss_id = id
		surface.add_child(visit)
		visit.chosen.connect(_finish_boss_visit.bind(id))
	else:
		var camera := preload("res://scripts/ui/field_camera.gd").new()
		camera.stage = self
		surface.add_child(camera)
		camera.closed.connect(_close_journey_panel)

func _finish_boss_visit(action: String, tier: int, id: String) -> void:
	var host := _social_host(id)
	_close_journey_panel()
	if action == "leave" or not is_instance_valid(host) or not _social_available() or not host.can_rematch(): return
	if _interaction_score(_social_point(id,host),7.) == INF: return
	if action == "chat":
		var number := int(boss_chats.get(id,0))
		boss_chats[id] = number + 1
		start_dialogue("boss_chat_"+id, BossVisit.chat_lines(id,number))
	elif action == "fight" and tier >= 1 and tier <= 3:
		host.begin_rematch(tier)
		_set_hint("")
		selected = {}

func _close_journey_panel() -> void:
	journey_overlay.hide()
	journey_overlay.queue_free()
	journey_overlay = null
	Input.emulate_mouse_from_touch = not _native_ui
	var was_atlas := is_instance_valid(atlas)
	atlas = null
	_command(["pause",false])
	if api:
		if was_atlas and OS.has_feature("web"): api.atlasMode(false)
		else: api.photoMode(false)

func _save_photo() -> bool:
	await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	if not picture or picture.is_empty(): return false
	if OS.has_feature("web") and api:
		api.photo(Marshalls.raw_to_base64(picture.save_jpg_to_buffer(.92)))
		return true
	if _native_ui and api:
		var path := "user://幻想乡留影-%d.jpg" % int(Time.get_unix_time_from_system()*1000.)
		if picture.save_jpg(path,.92)==OK:
			api.remember_photo(path)
			return true
	return false
