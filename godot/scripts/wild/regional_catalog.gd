extends RefCounted
## Stable save keys. Each habitat owns four contiguous entries after the shared species.
const FIRST := 4
const PER_AREA := 4
const AREAS := ["forest", "lake", "shrine", "scarlet", "mountain", "meadow"]
const KEYS := [
	"cap_spirit", "leaf_tanuki", "pollen_moth", "pine_cone",
	"bubble_fish", "frost_snail", "lotus_frog", "mist_jelly",
	"paper_crane", "brass_bell", "charm_fox", "red_lantern",
	"velvet_bat", "candle_wisp", "thorn_rose", "clock_guard",
	"wind_kite", "rock_horn", "maple_finch", "storm_drum",
	"seed_fluff", "river_darter", "wheat_mouse", "stone_beetle",
]
const NAMES := [
	"菌伞灵", "双叶狸", "花粉蛾", "松果精",
	"泡泡鱼", "冰晶螺", "荷叶蛙", "雾水母",
	"纸鹤灵", "铜铃精", "御札狐", "灯笼妖",
	"绒翼蝠", "烛火灵", "荆棘蔷薇", "发条卫兵",
	"风鸢", "岩角兽", "枫叶雀", "雷鼓灵",
	"蒲绒灵", "河谷蜻蜓", "麦穗鼠", "石甲虫",
]

static func area_of(species: int) -> String:
	if species < FIRST or species >= FIRST + KEYS.size():
		return ""
	return AREAS[(species - FIRST) / PER_AREA]
