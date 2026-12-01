extends RefCounted
## An item occupies one place even when several of the same kind share a row.
const CAPACITY := 24
const ITEMS := ["米色普通蘑菇", "红色帽蘑菇", "蓝色帽蘑菇", "彩虹色奇幻蘑菇", "苹果", "梨", "蘑菇火锅", "疾风药", "浮空药", "虹彩药"]
const RECIPES := {
	6: {"station": "hotpot", "parts": {0: 3}},
	7: {"station": "alchemy", "parts": {1: 2}},
	8: {"station": "alchemy", "parts": {2: 2}},
	9: {"station": "alchemy", "parts": {3: 1}},
}
const GOALS := ["hotpot", "alchemy", "ridge", "visit"]

var amounts := PackedInt32Array()
var completed := {}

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
	var tasks: Variant = data.get("goals", {})
	if tasks is Dictionary:
		for goal in GOALS:
			completed[goal] = tasks.get(goal, false) == true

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
	return {"items": Array(amounts), "capacity": CAPACITY, "used": total(), "goals": completed.duplicate()}
