extends RefCounted
## Backpack capacity is unlimited (0 denotes no slot cap in v0.22.5+).
const CAPACITY := 0
const CRYSTAL := 10
const ICE_RECIPE := 11
const DUSK := 11
const MOON_RECIPE := 12
# Wild drops (12-16) and the tonics brewed from them (17-19). Craft command 12 still means
# the moon spell; item 12 itself is only ever collected, never crafted.
const DEW := 12
const COIN := 13
const FLUFF := 14
const NECTAR := 15
const ECTOPLASM := 16
const STAR_TONIC := 17
const GALE_TONIC := 18
const SUNSHADE_TONIC := 19
const FEATHER := 20
const WIND_RECIPE := 21
const FEATHER_NOTE := "幻想乡最快鸦天狗掉下的黑羽，拿在手里都感觉轻飘飘的，炼成魔法肯定快得离谱！"
# Chest treasure materials (21-26) & craftable offensive attack potions (27-30)
const STAR_DUST := 21
const SCARLET_PEPPER := 22
const FROST_ESSENCE := 23
const TENGU_SPARK := 24
const HOURAI_DEW := 25
const PHANTASM_CORE := 26
const POTION_STARBOMB := 27
const POTION_FROSTBOMB := 28
const POTION_THUNDER := 29
const POTION_METEOR := 30
const TENGU_CAMERA := 31
const ITEMS := ["米色普通蘑菇", "红色帽蘑菇", "蓝色帽蘑菇", "彩虹色奇幻蘑菇", "苹果", "梨", "蘑菇火锅", "疾风药", "浮空药", "虹彩药", "琪露诺的冰晶","宵暗结晶",
	"自然灵露", "亮晶晶的文钱", "软绵魔力绒球", "日向花蜜", "冰冷灵质", "星辉回灵药", "疾风轻身药", "日影护身药", "天狗疾风羽",
	"星屑矿砂", "红魔胡椒粉", "霜华冰魄", "天狗雷羽屑", "蓬莱玉露珠", "幻想星辉核",
	"爆裂星火药", "极寒冰爆瓶", "疾雷连锁瓶", "八卦星陨瓶", "天狗的相机"]
const RECIPES := {
	6: {"station": "hotpot", "parts": {0: 3}},
	7: {"station": "alchemy", "parts": {1: 2}},
	8: {"station": "alchemy", "parts": {2: 2}},
	9: {"station": "alchemy", "parts": {3: 1}},
	17: {"station": "alchemy", "parts": {12: 1, 2: 1}},
	18: {"station": "alchemy", "parts": {14: 1, 1: 1}},
	19: {"station": "alchemy", "parts": {15: 1, 16: 1, 3: 1}},
	27: {"station": "alchemy", "parts": {21: 2, 22: 1}},
	28: {"station": "alchemy", "parts": {23: 2, 12: 1}},
	29: {"station": "alchemy", "parts": {24: 2, 14: 1}},
	30: {"station": "alchemy", "parts": {26: 1, 25: 1, 22: 1}},
}
static var WILD_KEYS := ["points", "fairy", "kedama", "sunflower", "phantom", "offerings"] + preload("res://scripts/wild/regional_catalog.gd").KEYS
const GOALS := ["hotpot", "alchemy", "ridge", "visit"]

var study := preload("res://scripts/patchouli/study.gd").new()
var amounts := PackedInt32Array()
var completed := {}
const DAY_SECONDS := preload("res://scripts/env/day_cycle.gd").SECONDS
var rest_seconds: Dictionary = {}
var pending_crystals := 0
var crystal_pending: bool:
	get: return pending_crystals > 0
var crystal_pos := Vector3.ZERO
var dusk_drops := 0
var dusk_pos := Vector3.ZERO
var wind_unlocked := false
var rainbow_unlocked := false
var feather_drops := 0
var feather_pos := Vector3.ZERO
var camera_drop := Vector3.ZERO
var moon_unlocked := false
var ice_unlocked := false
## Rumia night-battle prerequisite: must talk to Rumia by Misty Lake during daytime first.
var rumia_met_day := false
## Activated teleport magic circles and last teleported/activated respawn shrine.
var activated_circles: Dictionary = {}
var last_circle := ""
const MAX_EQUIPPED_SKILLS := 4
const SKILL_IDS := ["laser", "spark", "ice", "moon", "wind", "rainbow"]
## Equipped combat skills & spellcards (up to 4 at a time; swap at any activated magic circle).
var equipped_skills: Dictionary = {"laser": true, "spark": true, "ice": false, "moon": false, "wind": false, "rainbow": false}
## Extensible quest progress flags and currently tracked quest id.
var quest_flags: Dictionary = {}
var tracked_quest := "main_anomaly_cirno"
## Opened and unsealed world treasure chests / mimics.
var opened_chests: Dictionary = {}
var unsealed_chests: Dictionary = {}
## Journal statistics for the wild ecology: blue points, defeats per species, shrine offerings.
var wild := {}
## Item indices Marisa has ever held, for the journal's field notes.
var seen := {}

func _init() -> void:
	amounts.resize(ITEMS.size())
	for goal in GOALS:
		completed[goal] = false
	for key: String in WILD_KEYS:
		wild[key] = 0

## Items that can be eaten, drunk, or thrown as attack potions from the bag.
static func usable(item: int) -> bool:
	return (item >= 4 and item < CRYSTAL) or item == NECTAR or (item >= STAR_TONIC and item <= SUNSHADE_TONIC) or item == HOURAI_DEW or (item >= POTION_STARBOMB and item <= POTION_METEOR)

static func is_attack_potion(item: int) -> bool:
	return item >= POTION_STARBOMB and item <= POTION_METEOR

func restore(data: Dictionary, legacy: Variant = null) -> void:
	study.restore(data.get("patchouli_study", {}))
	var source: Variant = data.get("items", legacy)
	if source is Array:
		for i in mini(source.size(), ITEMS.size()):
			if source[i] is float or source[i] is int:
				amounts[i] = clampi(int(source[i]), 0, 10000)
	amounts[TENGU_CAMERA] = mini(1, amounts[TENGU_CAMERA])
	camera_drop = Vector3.ZERO
	var cp: Variant = data.get("camera_drop", [])
	if cp is Array and cp.size() == 3 and amounts[TENGU_CAMERA] == 0:
		camera_drop = Vector3(float(cp[0]), float(cp[1]), float(cp[2]))
	wind_unlocked = data.get("wind_unlocked",false)==true
	rainbow_unlocked = data.get("rainbow_unlocked", false) == true
	feather_drops = clampi(int(data.get("feather_drops",0)),0,10000)
	feather_pos = Vector3.ZERO
	var fp: Variant = data.get("feather_pos",[])
	if fp is Array and fp.size()==3:
		feather_pos = Vector3(float(fp[0]),float(fp[1]),float(fp[2]))
	moon_unlocked = data.get("moon_unlocked",false)==true
	rumia_met_day = data.get("rumia_met_day",false)==true
	dusk_drops=maxi(0,int(data.get("dusk_drops",0)))
	var dp: Variant=data.get("dusk_pos",[])
	if dp is Array and dp.size()==3:dusk_pos=Vector3(float(dp[0]),float(dp[1]),float(dp[2]))
	ice_unlocked = data.get("ice_unlocked",false) == true
	var drop: Variant = data.get("crystal_pos",[])
	if drop is Array and drop.size()==3:
		crystal_pos = Vector3(float(drop[0]),float(drop[1]),float(drop[2]))
	pending_crystals = maxi(0, int(data.get("pending_crystals", 1 if data.get("crystal_pending", false) else 0)))
	rest_seconds.clear()
	var rests: Variant = data.get("rest_seconds", {})
	if rests is Dictionary:
		for id: String in rests:
			var value: Variant = rests[id]
			if (value is float or value is int) and float(value) > 0.0:
				rest_seconds[id] = minf(float(value), DAY_SECONDS)
	var tally: Variant = data.get("wild", {})
	for key: String in WILD_KEYS:
		wild[key] = maxi(0, int(tally.get(key, 0))) if tally is Dictionary else 0
	seen.clear()
	var known: Variant = data.get("seen", [])
	if known is Array:
		for id: Variant in known:
			if (id is int or id is float) and int(id) >= 0 and int(id) < ITEMS.size():
				seen[int(id)] = true
	for i in ITEMS.size():
		if amounts[i] > 0:
			seen[i] = true
	var tasks: Variant = data.get("goals", {})
	if tasks is Dictionary:
		for goal in GOALS:
			completed[goal] = tasks.get(goal, false) == true
	activated_circles.clear()
	var circles_raw: Variant = data.get("activated_circles", {})
	if circles_raw is Dictionary:
		for cid: String in circles_raw:
			if circles_raw[cid] == true:
				activated_circles[cid] = true
	last_circle = str(data.get("last_circle", ""))
	var eq_raw: Variant = data.get("equipped_skills", {})
	for sk: String in SKILL_IDS:
		var unlocked := is_skill_unlocked(sk)
		var fallback := unlocked if sk in ["laser", "spark", "ice", "moon", "wind", "rainbow"] else false
		equipped_skills[sk] = (eq_raw.get(sk, fallback) == true) if eq_raw is Dictionary else fallback
	enforce_skill_limit()
	quest_flags.clear()
	var qf_raw: Variant = data.get("quest_flags", {})
	if qf_raw is Dictionary:
		for k: String in qf_raw:
			if qf_raw[k] == true:
				quest_flags[k] = true
	# Backwards-compat inference: if player already obtained ice/dusk rewards before v0.21, mark defeated.
	if ice_unlocked or amounts[CRYSTAL] > 0 or rest_seconds.has("cirno"):
		quest_flags["cirno_defeated"] = true
	if moon_unlocked or amounts[DUSK] > 0 or rest_seconds.has("rumia"):
		quest_flags["rumia_defeated"] = true
	# Step 3 saves already earned a feather. Migrate once, even if the bag is full.
	if quest_flags.has("aya_defeated") and not quest_flags.has("aya_rewarded"):
		if feather_drops==0 and not wind_unlocked and amounts[FEATHER]==0:
			if not store_item(FEATHER): feather_drops=1
		mark_quest_flag("aya_rewarded")
	tracked_quest = str(data.get("tracked_quest", "main_anomaly_cirno"))
	if tracked_quest.is_empty():
		tracked_quest = "main_anomaly_cirno"
	opened_chests.clear()
	var oc_raw: Variant = data.get("opened_chests", {})
	if oc_raw is Dictionary:
		for k: String in oc_raw:
			if oc_raw[k] == true:
				opened_chests[k] = true
	unsealed_chests.clear()
	var uc_raw: Variant = data.get("unsealed_chests", {})
	if uc_raw is Dictionary:
		for k: String in uc_raw:
			if uc_raw[k] == true:
				unsealed_chests[k] = true

func mark_chest_opened(id: String) -> void:
	opened_chests[id] = true

func mark_chest_unsealed(id: String) -> void:
	unsealed_chests[id] = true

func mark_quest_flag(flag: String) -> void:
	quest_flags[flag] = true

func activate_circle(id: String) -> void:
	activated_circles[id] = true
	last_circle = id

func is_skill_unlocked(skill_id: String) -> bool:
	match skill_id:
		"laser", "spark": return true
		"ice": return ice_unlocked
		"moon": return moon_unlocked
		"wind": return wind_unlocked
		"rainbow": return rainbow_unlocked
	return false

func equipped_skill_count() -> int:
	var n := 0
	for sk: String in SKILL_IDS:
		if is_skill_unlocked(sk) and is_skill_equipped(sk):
			n += 1
	return n

func can_equip_skill(skill_id: String) -> bool:
	return is_skill_unlocked(skill_id) and (is_skill_equipped(skill_id) or equipped_skill_count() < MAX_EQUIPPED_SKILLS)

func enforce_skill_limit() -> void:
	var kept := 0
	for sk: String in SKILL_IDS:
		if not is_skill_unlocked(sk):
			equipped_skills[sk] = false
		elif equipped_skills.get(sk, false) == true:
			if kept < MAX_EQUIPPED_SKILLS:
				kept += 1
			else:
				equipped_skills[sk] = false

func _auto_equip_if_room(skill_id: String) -> bool:
	if equipped_skill_count() < MAX_EQUIPPED_SKILLS:
		equipped_skills[skill_id] = true
		return true
	equipped_skills[skill_id] = false
	return false

## First reward only. Rematches must not override a player's loadout.
func unlock_rainbow() -> bool:
	if rainbow_unlocked:
		return false
	rainbow_unlocked = true
	_auto_equip_if_room("rainbow")
	return true

func set_skill_equipped(skill_id: String, equipped: bool) -> bool:
	if not (skill_id in SKILL_IDS):
		return false
	if not equipped:
		equipped_skills[skill_id] = false
		return true
	if not is_skill_unlocked(skill_id):
		return false
	if equipped_skills.get(skill_id, false) == true:
		return true
	if equipped_skill_count() >= MAX_EQUIPPED_SKILLS:
		return false
	equipped_skills[skill_id] = true
	return true

func is_skill_equipped(skill_id: String) -> bool:
	return equipped_skills.get(skill_id, false) == true

func begin_rest(id: String) -> void:
	rest_seconds[id] = DAY_SECONDS

func advance_rest(dt: float) -> Array[String]:
	var returned: Array[String] = []
	for id: String in rest_seconds.keys():
		var remaining := float(rest_seconds[id]) - dt
		if remaining <= 0.00001:
			rest_seconds.erase(id)
			returned.append(id)
		else:
			rest_seconds[id] = remaining
	return returned

func can_discard(item: int) -> bool:
	if item == TENGU_CAMERA: return false
	if item==FEATHER:return wind_unlocked or amounts[FEATHER]>1
	if item==DUSK:return moon_unlocked or amounts[DUSK]>1
	return item != CRYSTAL or ice_unlocked or amounts[CRYSTAL] > 1

func total() -> int:
	var used := 0
	for amount in amounts:
		used += amount
	return used

func store_item(item: int) -> bool:
	if item < 0 or item >= ITEMS.size():
		return false
	amounts[item] = mini(999999, amounts[item] + 1)
	seen[item] = true
	return true

func store_item_overflow(item: int, count: int = 1) -> bool:
	if item < 0 or item >= ITEMS.size() or count <= 0:
		return false
	amounts[item] = mini(10000, amounts[item] + count)
	seen[item] = true
	return true

func record_defeat(species: String) -> void:
	wild[species] = int(wild.get(species, 0)) + 1

func add_points(amount: int) -> void:
	wild["points"] = int(wild.get("points", 0)) + amount

func craft(item: int, station: String) -> bool:
	if item==WIND_RECIPE:
		if station!="alchemy" or wind_unlocked or not take_one(FEATHER):return false
		wind_unlocked=true
		_auto_equip_if_room("wind")
		return true
	if item==MOON_RECIPE:
		if station!="alchemy" or moon_unlocked or not take_one(DUSK):return false
		moon_unlocked=true
		_auto_equip_if_room("moon")
		return true
	if item==ICE_RECIPE:
		if station!="alchemy" or ice_unlocked or not take_one(CRYSTAL):return false
		ice_unlocked = true
		_auto_equip_if_room("ice")
		return true
	if not RECIPES.has(item): return false
	var recipe: Dictionary = RECIPES[item]
	if recipe.station != station: return false
	for ingredient in recipe.parts:
		if amounts[ingredient] < recipe.parts[ingredient]: return false
	for ingredient in recipe.parts:
		amounts[ingredient] -= recipe.parts[ingredient]
	amounts[item] += 1
	seen[item] = true
	completed[station] = true
	return true

func take_one(item: int) -> bool:
	if item < 0 or item >= ITEMS.size() or amounts[item] <= 0: return false
	amounts[item] -= 1
	return true

static func category_of(item: int) -> String:
	if item == TENGU_CAMERA or item == CRYSTAL or item == DUSK or item == FEATHER or item == PHANTASM_CORE:
		return "key"
	if usable(item):
		return "consumable"
	return "daily"

func snapshot() -> Dictionary:
	return {"patchouli_study":study.save(), "camera_drop":[camera_drop.x,camera_drop.y,camera_drop.z], "wind_unlocked":wind_unlocked, "rainbow_unlocked":rainbow_unlocked, "feather_drops":feather_drops,
		"feather_pos":[feather_pos.x,feather_pos.y,feather_pos.z],
		"dusk_drops":dusk_drops,"moon_unlocked":moon_unlocked,"rumia_met_day":rumia_met_day,"dusk_pos":[dusk_pos.x,dusk_pos.y,dusk_pos.z],"rest_seconds":rest_seconds.duplicate(),"pending_crystals":pending_crystals,"ice_unlocked":ice_unlocked,"crystal_pending":crystal_pending,"crystal_pos":[crystal_pos.x,crystal_pos.y,crystal_pos.z],"items": Array(amounts), "wild": wild.duplicate(), "seen": seen.keys(), "capacity": CAPACITY, "used": total(), "goals": completed.duplicate(), "activated_circles": activated_circles.duplicate(), "last_circle": last_circle, "equipped_skills": equipped_skills.duplicate(), "quest_flags": quest_flags.duplicate(), "tracked_quest": tracked_quest, "opened_chests": opened_chests.duplicate(), "unsealed_chests": unsealed_chests.duplicate()}
