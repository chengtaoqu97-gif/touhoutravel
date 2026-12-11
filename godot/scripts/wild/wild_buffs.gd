extends RefCounted
## Short combat blessings from tonics and the shrine. Times are active game seconds.
const REGEN_SECONDS := 30.0
const REGEN_RATE := 5.0
const SHIELD_SECONDS := 30.0
const LUCK_SECONDS := 180.0
const LUCK_GRAZE := 1.5

var regen_left := 0.0
var shield_left := 0.0
var luck_left := 0.0

func reset() -> void:
	regen_left = 0.0
	shield_left = 0.0
	luck_left = 0.0

func advance(dt: float) -> void:
	regen_left = maxf(0.0, regen_left - dt)
	shield_left = maxf(0.0, shield_left - dt)
	luck_left = maxf(0.0, luck_left - dt)

func start_regen() -> void:
	regen_left = REGEN_SECONDS

func start_shield() -> void:
	shield_left = SHIELD_SECONDS

func start_luck() -> void:
	luck_left = LUCK_SECONDS

func regen_rate() -> float:
	return REGEN_RATE if regen_left > 0.0 else 0.0

func graze_scale() -> float:
	return LUCK_GRAZE if luck_left > 0.0 else 1.0

## Spends the star shield on one hit.
func absorb() -> bool:
	if shield_left <= 0.0:
		return false
	shield_left = 0.0
	return true

func summary() -> String:
	var parts: PackedStringArray = []
	if regen_left > 0.0: parts.append("星辉回灵 %d秒" % ceili(regen_left))
	if shield_left > 0.0: parts.append("星光护盾 %d秒" % ceili(shield_left))
	if luck_left > 0.0: parts.append("今日运势：大吉 %d:%02d" % [floori(ceilf(luck_left) / 60.0), int(ceilf(luck_left)) % 60])
	return " · ".join(parts)
