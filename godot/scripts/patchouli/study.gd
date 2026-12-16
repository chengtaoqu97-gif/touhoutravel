extends RefCounted
## One ledger per inventory/slot. The caller supplies the game's monotonic day,
## never the device's wall clock. Rental is a one-off purchase of the lesson.
const BASIC_COST := 0
const CARD_COST := 100
const MAX_TRUST := 120
const DAILY_LIMIT := 30
const BOOKS := [
	"灯心火", "水镜针", "常春藤", "金砂扇", "碎岩弹",
	"赤铜双环", "雾雨星列", "旋叶回廊", "磁石十字", "冰晶花冠",
	"魔符「银河」", "魔空「小行星带」", "魔符「星尘幻想」", "光符「地球光」", "恋心「二重火花」"
]
const NOTES := [
	"灼热火星沿直线连发", "三枚水针并行穿刺", "双叶交替划出弧线", "金砂向前方铺开", "缓慢而沉重的岩核",
	"两环星火向准心收束", "水滴分列从高处落下", "交错的螺旋叶刃", "十字星阵聚射", "六角晶花逐层绽开",
	"两条相缠的星河", "一圈圈小行星雨", "旋转的五芒星簇", "从地面升起光柱", "两束平行的贯穿星光"
]
const PRICES := [1, 1, 1, 1, 1, 2, 2, 2, 2, 2, 4, 4, 4, 4, 4]
const COOLDOWNS := [2.0, 2.2, 2.4, 2.5, 2.8, 3.7, 4.0, 3.8, 4.2, 4.5, 6.7, 6.3, 6.4, 6.5, 7.0]
var trust := 0
var day := -1
var today := 0
var learned := 0
var selected := -1
var conversations := 0
var cooldown := 0.0

func reset_day(now: int) -> void:
	if now > day:
		day = now
		today = 0

func chat(now: int) -> int:
	reset_day(now)
	conversations += 1
	var gain := mini(10, mini(MAX_TRUST - trust, DAILY_LIMIT - today))
	trust += gain
	today += gain
	return gain

func tier() -> int:
	return mini(3, 1 + floori(trust / 60.0))

func has_book(i: int) -> bool:
	return i >= 0 and i < BOOKS.size() and (learned & (1 << i)) != 0

func borrow(pack: RefCounted, i: int) -> bool:
	if not pack.quest_flags.get("patchouli_defeated", false): return false
	if i < 0 or i >= tier() * 5: return false
	if not has_book(i):
		if pack.amounts[pack.COIN] < PRICES[i]: return false
		pack.amounts[pack.COIN] -= PRICES[i]
		learned |= 1 << i
	selected = i
	return true

func cycle() -> void:
	for offset in range(1, 16):
		var idx := (selected + offset) % 15
		if has_book(idx):
			selected = idx
			return

func cost() -> int:
	return CARD_COST if selected >= 10 else BASIC_COST

func pay(combat: Node) -> bool:
	if not has_book(selected) or cooldown > 0.0: return false
	if selected < 10 and combat.has_method("spend_skill_power"):
		if not combat.spend_skill_power("book_" + str(selected)): return false
	else:
		if combat.power < cost(): return false
		combat.add_power(-cost())
	cooldown = COOLDOWNS[selected]
	return true

func save() -> Dictionary:
	return {"trust":trust, "today":today, "day":day, "learned":learned, "selected":selected, "chats":conversations}

func restore(raw: Variant) -> void:
	var data: Dictionary = raw if raw is Dictionary else {}
	trust = clampi(int(data.get("trust", 0)), 0, MAX_TRUST)
	day = maxi(-1, int(data.get("day", -1)))
	today = clampi(int(data.get("today", 0)), 0, mini(DAILY_LIMIT, trust))
	conversations = maxi(0, int(data.get("chats", 0)))
	learned = clampi(int(data.get("learned", 0)), 0, 32767) & ((1 << (tier() * 5)) - 1)
	selected = int(data.get("selected", -1))
	cooldown = 0.0
	if not has_book(selected):
		selected = -1
		cycle()
