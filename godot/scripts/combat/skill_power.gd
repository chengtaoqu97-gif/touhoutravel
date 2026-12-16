extends RefCounted
## A successful cast costs once, not per projectile. Item use and primary fire are free.
const MAX_POWER := 200.0
const SKILL_COST := 10.0
const SPARK_COST := 100.0
const HEAL_COST := 50.0
const RAINBOW_COST := SKILL_COST
const EXTRA_GRAZE := 1.0

static func cost(action: String) -> float:
	match action:
		"spark": return SPARK_COST
		"heal": return HEAL_COST
		"rainbow": return RAINBOW_COST
		_: return SKILL_COST

static func primary_count(power: float) -> int:
	return 5 if power >= MAX_POWER else 3

static func graze_gain(fortune_scale: float) -> float:
	return 4.0 * fortune_scale + EXTRA_GRAZE
