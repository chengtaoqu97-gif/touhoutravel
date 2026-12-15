extends RefCounted
## Controls the expensive raster features independently of gameplay and geometry.
## 0=refined, 1=balanced, 2=smooth. User preference is a ceiling, not an FPS promise.
const PROFILES := ["auto","high","balanced","low"]
const LABELS := {"auto":"自动", "high":"精致", "balanced":"均衡", "low":"流畅"}
const TIER_LABELS := ["精致","均衡","流畅"]
const STRENGTH := [1.0, .65, 0.0]
const SCALE := [1.0, .90, .74]
const DESKTOP_PIXELS := [1920.*1080., 1600.*900., 1280.*720.]
const PHONE_PIXELS := [1600.*900., 1440.*810., 1280.*720.]

var profile := "auto"
var tier := 1
var best_allowed := 0
var locked := false
var avg := .022
var pressure := 0.
var headroom := 0.
var cooldown := .65
var repeated_stalls := 0

func configure(name: String, portable: bool, emergency: bool, fixed := -1) -> int:
	profile = name if name in PROFILES else "auto"
	best_allowed = 0 if not portable else 1
	var start := 2 if portable else 1
	match profile:
		"low":
			best_allowed = 2
			start = 2
		"balanced":
			best_allowed = 1
			start = 1
		"high":
			best_allowed = 0
			start = 1 if portable else 0
	locked = emergency or fixed in [0,1,2]
	if emergency: start = 2
	elif locked: start = fixed
	set_tier(start, .65)
	return tier

func set_tier(new_tier: int, delay := .65) -> void:
	tier = clampi(new_tier,0,2)
	avg = .022
	pressure = 0.
	headroom = 0.
	cooldown = delay

func advance(delta: float, shots: int) -> int:
	if locked or delta <= 0.: return tier
	if delta > .20:
		repeated_stalls += 1
		headroom = 0.
		if repeated_stalls < 3: return tier
	else:
		repeated_stalls = 0
	var frame := minf(delta,.086)
	cooldown = maxf(0.,cooldown-frame)
	avg = lerpf(avg,frame,1.-exp(-frame*4.7))
	if cooldown > 0.: return tier
	var dense := shots >= 150
	var over := .030 if dense else .036
	if avg > over:
		pressure += frame
		headroom = 0.
	else:
		pressure = maxf(0.,pressure-2.*frame)
		# No re-escalation in bullet-heavy phases. Faster display does not
		# immediately switch on MSAA, extra lobes and film grading after a dip.
		headroom = headroom+frame if avg < .0196 and shots < 88 else 0.
	if tier < 2 and pressure >= (.44 if dense else .86):
		set_tier(tier+1, .58)
	elif tier > best_allowed and headroom > 5.5:
		set_tier(tier-1, 1.05)
	return tier

static func scale_for(current_tier: int, pixels: Vector2i, portable: bool, emergency: bool) -> float:
	var cap: float = (PHONE_PIXELS if portable else DESKTOP_PIXELS)[current_tier]
	var scale: float = SCALE[current_tier]
	if emergency:
		scale = .58
		cap = 960.*540.
	return clampf(minf(scale,sqrt(cap/maxf(1.,float(pixels.x)*float(pixels.y)))),.25,1.)
