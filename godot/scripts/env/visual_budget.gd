extends RefCounted
## Controls the expensive raster features independently of gameplay and geometry.
## 0=refined, 1=balanced, 2=smooth. User preference is a ceiling, not an FPS promise.
const PROFILES := ["auto","high","balanced","low"]
const LABELS := {"auto":"自动", "high":"精致", "balanced":"均衡", "low":"流畅"}
const TIER_LABELS := ["精致","均衡","流畅"]
const STRENGTH := [1.0, .65, 0.0]
const DESKTOP_PIXELS := [1920.*1080., 1920.*1080., 1600.*900.]
# Native and mobile Web share a true short-axis budget. On ultrawide
# displays guard the long axis too. Never supersample a smaller panel.
const PHONE_EDGES := [1080., 900., 720.]
const PHONE_WIDTHS := [2560., 2000., 1600.]

var profile := "auto"
var tier := 1
var best_allowed := 0
var locked := false
var avg := .022
var pressure := 0.
var headroom := 0.
var cooldown := .65
var repeated_stalls := 0
var promotion_age := INF
var promotion_wait := 5.5

func configure(name: String, _portable: bool, emergency: bool, fixed := -1) -> int:
	profile = name if name in PROFILES else "auto"
	best_allowed = 0
	var start := 1  # Avoid allocating full-resolution buffers during world construction.
	promotion_age = INF
	promotion_wait = 5.5
	repeated_stalls = 0
	match profile:
		"low":
			best_allowed = 2
			start = 2
		"balanced":
			best_allowed = 1
			start = 1
		"high":
			best_allowed = 0
			start = 0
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
	promotion_age += frame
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
		# A 40/45 Hz panel can recover medium resolution after combat.
		var recover_below := .027 if tier == 2 else .021
		headroom = headroom+frame if avg < recover_below and shots < 88 else 0.
	if tier < 2 and pressure >= (.44 if dense else .86):
		# If a larger render target immediately overloads this device,
		# don't reallocate it every six seconds on a borderline GPU.
		promotion_wait = minf(44.,promotion_wait*2.) if promotion_age < 6. else 5.5
		promotion_age = INF
		set_tier(tier+1, .58)
	elif tier > best_allowed and headroom > promotion_wait:
		promotion_age = 0.
		set_tier(tier-1, 1.05)
	return tier

static func scale_for(current_tier: int, pixels: Vector2i, portable: bool, emergency: bool, full_detail := false) -> float:
	if portable and not emergency:
		var short_edge := maxi(1,mini(pixels.x,pixels.y))
		var long_edge := maxi(1,maxi(pixels.x,pixels.y))
		var scale_y: float = PHONE_EDGES[current_tier]/float(short_edge)
		var scale_x: float = PHONE_WIDTHS[current_tier]/float(long_edge)
		return clampf(minf(scale_x,scale_y),.25,1.)
	var cap: float = DESKTOP_PIXELS[current_tier]
	# Only an explicit high profile can opt into a full-size desktop canvas.
	# Falling back one tier reinstates the normal frame budget.
	if full_detail and current_tier==0 and not portable: cap = 3840.*2160.
	# Keep smaller displays native. Medium drops lighting cost before detail.
	var scale := 1.0
	if emergency:
		scale = .58
		cap = 960.*540.
	return clampf(minf(scale,sqrt(cap/maxf(1.,float(pixels.x)*float(pixels.y)))),.25,1.)


# Budget the multisampled attachment separately from the final display.
# No multisample FBO on tile-based mobile paths or in recovery.
static func samples(current_tier: int, area: int, portable: bool, web: bool, emergency: bool) -> int:
	if emergency or portable or current_tier >= 2:
		return Viewport.MSAA_DISABLED
	if web:
		return Viewport.MSAA_2X if current_tier == 0 and area <= 2073600 else Viewport.MSAA_DISABLED
	var cap := 8 if current_tier == 0 else 4
	if area * cap > 8 * 1920 * 1080:
		cap = 4 if area <= 2560 * 1440 else 2
	return Viewport.MSAA_8X if cap == 8 else (Viewport.MSAA_4X if cap == 4 else Viewport.MSAA_2X)
