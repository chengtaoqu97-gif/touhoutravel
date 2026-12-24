extends RefCounted
## Adapter only: the active room owns input, the same outdoor combat and inventory
## own player stats, and the encounter owns its own timings and collision state.
const Day = preload("res://scripts/env/day_cycle.gd")
const BOSS := "帕秋莉·诺蕾姬"
const PINS := ["ExitPoint", "LibraryPoint", "FeastPoint", "RemiliaPoint", "FlandrePoint", "TeaPoint", "KitchenPoint"]
var enabled := false
var _api: Object
var _room := ""
var _mode := ""
var _pins := []
var _last := []
var _wait := 0.

func bind(visit: CanvasLayer) -> void:
	var api: Object = visit.stage.api
	if not api: return
	# Older shells and standalone builds retain the self-contained CanvasLayer.
	enabled = api.has_method("indoorHud") and api.has_method("combatState") and api.has_method("bossState")
	if not enabled and OS.has_feature("web"):
		enabled = api.indoorHud != null and api.combatState != null and api.bossState != null
	if not enabled: return
	_api = api
	refresh(visit)

func _pin_room(visit: CanvasLayer) -> void:
	_room = visit.room_id
	_pins.clear()
	for id: String in PINS:
		var node: Marker3D = visit.point(id)
		if node:
			var pos := node.global_position
			_pins.append([pos.x, pos.z, 5 if id == "ExitPoint" else 6])

func _skills(pack: RefCounted) -> Dictionary:
	var skills := {"laser":pack.is_skill_equipped("laser"), "spark":pack.is_skill_equipped("spark"), "potion":false}
	for key: String in ["ice", "moon", "wind", "rainbow"]:
		skills[key] = pack.get(key + "_unlocked") and pack.is_skill_equipped(key)
	for id in range(pack.POTION_STARBOMB, pack.POTION_METEOR + 1):
		if pack.amounts[id] > 0:
			skills.potion = true
			break
	return skills

func refresh(visit: CanvasLayer, dt := 0.) -> void:
	if not enabled or not is_instance_valid(_api): return
	var encounter: Node = visit.encounter
	var mode := "peace"
	if visit._frozen():
		mode = "modal"
	elif is_instance_valid(encounter) and encounter.state in ["reading", "fight"]:
		mode = encounter.state
	# State/room changes are immediate; otherwise refresh together at most 10 Hz.
	_wait -= dt
	if dt > 0. and mode == _mode and _room == visit.room_id and _wait > 0.: return
	_wait = 0.1
	_mode = mode
	if _room != visit.room_id: _pin_room(visit)
	var user: Node = visit.stage.combat
	var pack: RefCounted = visit.stage.pack
	var study: RefCounted = pack.study
	var fight := mode == "fight"
	var battle: Node = encounter.battle if fight else null
	var skills := _skills(pack)
	var prep := ceili(battle.prep * 10.) * 0.1 if fight else 0.
	var cooldown := ceili(battle.skill_cd * 10.) * 0.1 if fight else 0.
	var wait := maxf(prep, cooldown)
	var pos: Vector3 = visit.walker.position
	var speed: Vector3 = visit.walker.velocity
	var radar := _pins.duplicate()
	if is_instance_valid(encounter):
		var target: Vector3 = encounter.actor_base.position
		radar.append([snappedf(target.x,0.1), snappedf(target.z,0.1), 2 if fight else 7])
	# Local coordinates stay out of the overworld position/save callbacks.
	var metadata := {
		"room":_room, "phase":Day.phase_at(visit.clock), "skillCd":cooldown, "prep":prep, "skills":skills,
		"x":snappedf(pos.x,0.01), "y":snappedf(pos.y,0.01), "z":snappedf(pos.z,0.01),
		"yaw":snappedf(visit.look_yaw,0.001), "speed":snappedf(Vector2(speed.x,speed.z).length(),0.1), "radar":radar,
		"book":{"learned":study.learned, "selected":study.selected, "cost":study.cost(),
			"label":study.BOOKS[study.selected] if study.has_book(study.selected) else "",
			"cd":ceili(study.cooldown*10.) * 0.1}
	}
	# Each library phase has an independent HP pool; the shared boss widget uses
	# one continuous bar, including all unopened phases, and one-based phase IDs.
	var phase: int = battle.phase + 1 if fight else 1
	var total: int = battle.max_health * 6 if fight else 1
	var left: int = battle.health + (6 - phase) * battle.max_health if fight else 0
	var grazes: int = encounter.grazes if fight else 0
	var stamp := [mode, metadata, user.hp, floori(user.power + 0.00001), user.auto_fire, user.auto_lock, phase, total, left, grazes]
	if stamp == _last: return
	_last = stamp
	_api.indoorHud(mode, JSON.stringify(metadata))
	if OS.has_feature("web") or _api.has_method("lockState"):
		_api.lockState(user.auto_lock,1 if fight else 0,1 if fight else 0)
	_api.combatState(user.power, 0., wait, wait, "idle", mode in ["reading","fight"], user.hp,
		user.MAX_HP, user.auto_fire, BOSS if fight and user.auto_lock else "", 0., skills.wind, wait, -1., skills.rainbow, wait)
	_api.bossState(fight, left, total, phase, user.hp, grazes,
		battle.TITLES[phase-1] if fight and prep <= 0. else "", skills.ice, wait, BOSS, skills.moon, wait)

func release(world: Node) -> void:
	if not enabled or not is_instance_valid(_api): return
	enabled = false
	_api.bossState(false, 0, 1, 1, world.combat.hp, 0, "", false, 0., BOSS, false, 0.)
	_api.indoorHud("outside", "{}")
	# The outdoor caches may match their last parked values even though a
	# different HUD was visible during this visit. Force their first full update.
	world.combat._previous_hud.clear()
	world.combat.encounter.hud.clear()
	_api = null
