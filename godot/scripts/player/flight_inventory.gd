extends RefCounted
## An item occupies one place even when several of the same kind share a row.
const CAPACITY := 24
const CRYSTAL := 10
const ICE_RECIPE := 11
const DUSK := 11
const MOON_RECIPE := 12
const ITEMS := ["米色普通蘑菇", "红色帽蘑菇", "蓝色帽蘑菇", "彩虹色奇幻蘑菇", "苹果", "梨", "蘑菇火锅", "疾风药", "浮空药", "虹彩药", "琪露诺的冰晶","宵暗结晶"]
const RECIPES := {
	6: {"station": "hotpot", "parts": {0: 3}},
	7: {"station": "alchemy", "parts": {1: 2}},
	8: {"station": "alchemy", "parts": {2: 2}},
	9: {"station": "alchemy", "parts": {3: 1}},
}
const GOALS := ["hotpot", "alchemy", "ridge", "visit"]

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
var moon_unlocked := false
var ice_unlocked := false

func _init() -> void:
	amounts.resize(ITEMS.size())
	for goal in GOALS:
		completed[goal] = false

func restore(data: Dictionary, legacy: Variant = null) -> void:
	var source: Variant = data.get("items", legacy)
	if source is Array:
		for i in mini(source.size(), ITEMS.size()):
			if source[i] is float or source[i] is int:
				amounts[i] = clampi(int(source[i]), 0, 10000)
	moon_unlocked = data.get("moon_unlocked",false)==true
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
	var tasks: Variant = data.get("goals", {})
	if tasks is Dictionary:
		for goal in GOALS:
			completed[goal] = tasks.get(goal, false) == true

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
	if item==DUSK:return moon_unlocked or amounts[DUSK]>1
	return item != CRYSTAL or ice_unlocked or amounts[CRYSTAL] > 1

func total() -> int:
	var used := 0
	for amount in amounts:
		used += amount
	return used

func store_item(item: int) -> bool:
	if item < 0 or item >= ITEMS.size() or total() >= CAPACITY:
		return false
	amounts[item] += 1
	return true

func craft(item: int, station: String) -> bool:
	if item==MOON_RECIPE:
		if station!="alchemy" or moon_unlocked or not take_one(DUSK):return false
		moon_unlocked=true
		return true
	if item==ICE_RECIPE:
		if station!="alchemy" or ice_unlocked or not take_one(CRYSTAL):return false
		ice_unlocked = true
		return true
	if not RECIPES.has(item): return false
	var recipe: Dictionary = RECIPES[item]
	if recipe.station != station: return false
	for ingredient in recipe.parts:
		if amounts[ingredient] < recipe.parts[ingredient]: return false
	for ingredient in recipe.parts:
		amounts[ingredient] -= recipe.parts[ingredient]
	amounts[item] += 1
	completed[station] = true
	return true

func take_one(item: int) -> bool:
	if item < 0 or item >= ITEMS.size() or amounts[item] <= 0: return false
	amounts[item] -= 1
	return true

func snapshot() -> Dictionary:
	return {"dusk_drops":dusk_drops,"moon_unlocked":moon_unlocked,"dusk_pos":[dusk_pos.x,dusk_pos.y,dusk_pos.z],"rest_seconds":rest_seconds.duplicate(),"pending_crystals":pending_crystals,"ice_unlocked":ice_unlocked,"crystal_pending":crystal_pending,"crystal_pos":[crystal_pos.x,crystal_pos.y,crystal_pos.z],"items": Array(amounts), "capacity": CAPACITY, "used": total(), "goals": completed.duplicate()}
