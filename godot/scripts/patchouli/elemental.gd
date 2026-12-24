extends Node3D
## Original 3D patterns. Source spell names: TH06 stage 4 (fire/water/wood)
## and TH06 Extra midboss (moon/sun/five elements). No game assets imported.
const TITLES := [
	"火符「火神之光」", "水符「水精公主」", "木符「风灵的角笛」",
	"月符「沉静的月神」", "日符「皇家烈焰」", "火水木金土符「贤者之石」"
]
const INKS := [
	Color("#ff6643"), Color("#55d8ff"), Color("#78edaa"), Color("#bd94ff"), Color("#ffcd51"), Color("#f092ff")
]
const ELEMENTS := [Color("#ff623d"),Color("#4fd5ff"),Color("#83fc9d"),Color("#ffdd55"),Color("#e58b6e")]
const INTERVALS := [0.69,0.52,0.46,0.65,0.54,0.39]
const FIELD_RADIUS := 13.1
const Pool = preload("res://scripts/patchouli/orb_pool.gd")
const Folio = preload("res://scripts/patchouli/folio.gd")
var enemy := Pool.new()
var stars := Pool.new()
var folio := Folio.new()
var array := MultiMesh.new()
var phase := 0
var n := 0
var prep := 0.0
var time := 0.0
var wait := 0.0
var tier := 1
var health := 0
var max_health := 0
var center := Vector3.ZERO
var origin := Vector3.ZERO
var aim_camera: Camera3D
var old_origin := Vector3.ZERO
var previous := Vector3.ZERO
var invincible := 0.0
var firing := false
var fire_once := false
var fire_cd := 0.0
var skill_cd := 0.0
var skill := ""
var repeats := 0
var repeat_cd := 0.0
var damaged := false
var live := false
var graze_glow := 0.0
var combat: Node
var inventory: RefCounted
var cast_flash := 0.0
var used_power := 0

func _ready() -> void:
	hide()
	add_child(enemy)
	enemy.init_pool(1600)
	add_child(stars)
	stars.init_pool(320)
	add_child(folio)
	# Brass filament rings, petals and boundary all share one mesh/material.
	array.transform_format = MultiMesh.TRANSFORM_3D
	array.use_colors = true
	var bar := BoxMesh.new()
	bar.size = Vector3.ONE
	array.mesh = bar
	array.instance_count = 520
	array.visible_instance_count = 0
	var draw := MultiMeshInstance3D.new()
	draw.multimesh = array
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	draw.material_override = mat
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(draw)

func begin(player: Vector3, difficulty: int) -> void:
	tier = clampi(difficulty, 1, 3)
	max_health = 260 * tier
	previous = player
	live = true
	firing = false
	fire_once = false
	fire_cd = 0.0
	skill_cd = 0.0
	invincible = 1.0
	graze_glow = 0.0
	show()
	change(0)

func change(i: int) -> void:
	enemy.clear()
	stars.clear()
	folio.reset()
	repeats = 0
	damaged = false
	phase = i
	health = max_health
	n = 0
	time = 0.0
	prep = 1.55
	wait = 0.0
	origin = center + Vector3(0, 1.65, -1.0)
	old_origin = origin

func end() -> void:
	enemy.clear()
	stars.clear()
	folio.reset()
	live = false
	hide()

func _fire(p: Vector3, dir: Vector3, speed: float, ink: Color, size := 0.17, star := false, turn := 0.0, gravity := 0.0) -> void:
	if dir.is_zero_approx(): return
	enemy.launch(p, dir.normalized() * speed, ink, 3.85, size, star, turn, gravity)

func _volley(target: Vector3) -> void:
	var aim := origin.direction_to(target)
	if aim.is_zero_approx(): aim = Vector3.BACK
	var side := aim.cross(Vector3.UP).normalized()
	if side.is_zero_approx(): side = Vector3.RIGHT
	var up := side.cross(aim)
	var amp := 1.0 + 0.5 * (tier - 1)
	var color: Color = INKS[phase]
	cast_flash = 0.38
	match phase:
		0: # Fire: alternating odd/even flame chevron fans on waist plane + ornamental cathedral flame arcs + aimed solar spear.
			var width := roundi(6 * amp)
			var half_shift := 0.0 if n % 2 == 0 else 0.5
			for j in range(-width, width + 1):
				var a := (float(j) + half_shift) * (0.19 / amp) + sin(n * 0.85) * 0.07
				_fire(origin, aim.rotated(Vector3.UP, a), 6.8, color.lerp(Color("#ffe26a"), 0.42), 0.155, true)
			# Ornamental upper/lower temple-of-fire flame sheets preserve 3D richness without cluttering the dodge lane.
			for layer_sign: float in [-1.0, 1.0]:
				var rim_w := roundi(5 * amp)
				for j in range(-rim_w, rim_w + 1):
					var a := float(j) * (0.21 / amp) + layer_sign * 0.08
					_fire(origin, aim.rotated(Vector3.UP, a) + up * layer_sign * 0.24,
						6.2 + (0.65 if layer_sign > 0.0 else 0.0), color.lerp(Color("#ff9848"), 0.5 + 0.3 * layer_sign), 0.145, false)
			for hand: float in [-1.0, 1.0]:
				var flare_base := origin + side * hand * 1.75 + up * 0.45
				var spokes := roundi(4 * amp)
				for j in spokes:
					var ang := hand * (n * 0.36 + j * 0.34)
					_fire(flare_base, aim.rotated(Vector3.UP, ang * 0.35) + up * 0.14,
						7.6 + 0.48 * j, Color("#ffae42").lerp(Color("#ff3d2e"), float(j) / maxf(spokes, 1.0)), 0.14, true, hand * 0.09)
			_fire(origin, aim, 9.4, Color("#fff0a8"), 0.27, true)
		1: # Water: rippling droplet shells with rhythmic open gates and gentler, predictable parabolic arc.
			for shell in 2:
				var size := roundi(22.0 * amp)
				for j in size:
					# Leave two clean symmetric gates per shell so players read & weave through the water curtain!
					var phase_idx := (j + n) % maxi(6, size / 2)
					if shell == 0 and phase_idx < 2: continue
					var a := j * TAU / size + n * 0.24
					var spoke := side * cos(a) + up * sin(a)
					var tilt := 0.20 + 0.13 * shell + 0.06 * sin(4.0 * a + time)
					_fire(origin + spoke * 0.22, aim + spoke * tilt + up * 0.11,
						6.5 + 1.25 * shell, color.lerp(Color("#d4f3ff"), float(shell) * 0.60), 0.145, shell == 1 and j % 3 == 0, 0.0, 0.88)
			for hand: float in [-1.0, 1.0]:
				var nozzle := origin + side * hand * 2.0 + up * 0.72
				for j in roundi(4 * amp):
					var f := float(j) / maxf(4.0 * amp, 1.0)
					_fire(nozzle, aim + side * (-hand * 0.14 + hand * 0.30 * f) + up * (0.26 + 0.12 * sin(n * 0.8 + j)),
						7.0 + 0.9 * f, Color("#7ef9ff").lerp(Color("#4377ff"), f), 0.145, false, -hand * 0.06, 1.05)
			if n % 2 == 0:
				_fire(origin, aim, 8.6, Color("#66a3ff"), 0.24, true)
		2: # Wood: twin interlocking emerald helices with guaranteed central breathing gap + blooming petal ring.
			for hand: float in [-1.0, 1.0]:
				for j in roundi(17.0 * amp):
					var a := hand * (n * 0.32 + j * 0.31 / amp)
					var spoke := side * cos(a) + up * sin(a)
					var b := 0.15 + 0.024 * j / amp
					_fire(origin + spoke * 0.58, aim + spoke * b, 5.9 + j * 0.12 / amp,
						color.lerp(Color("#e8ff85"), absf(sin(a))), 0.165, true, hand * 0.11)
			if n % 2 == 0:
				var petals := roundi(10 * amp)
				for j in petals:
					var a := TAU * j / petals + time * 0.65
					var spoke := side * cos(a) + up * sin(a)
					_fire(origin + spoke * 0.92, aim + spoke * 0.34, 7.2, Color("#b5ff9d").lerp(Color("#54d8a3"), fmod(j * 0.37, 1.0)), 0.14, false, 0.14 * sin(a))
			if n % 3 != 2:
				for j in range(-2, 3):
					_fire(origin, aim + side * j * 0.16, 8.8, Color("#dbff8f"), 0.135, true)
		3: # Moon: twin sweeping lavender crescents opening rhythmic diamond cross-lanes + high cathedral star-veil.
			for hand: float in [-1.0, 1.0]:
				var source := origin + side * hand * 2.35 + up * 0.65
				var width := roundi(12 * amp)
				for j in range(-width, width + 1):
					var a := j * 0.135 / amp
					var p := source + (side * hand * cos(a) + up * sin(a)) * 1.25
					var goal := target + side * (a * 2.85 + hand * 0.65)
					_fire(p, p.direction_to(goal), 6.2 + absf(a) * 0.85 + fposmod(0.35 * n, 0.85),
						color.lerp(Color("#fff5d8"), absf(a) / 2.0), 0.15, j % 2 == 0)
			# Elevated cathedral star-veil arches gracefully overhead for pure visual splendor.
			var veil := roundi(7 * amp)
			for j in range(-veil, veil + 1):
				var u := float(j) / maxf(veil, 1.0)
				var arc_p := origin + side * u * 3.2 + up * (1.60 - 0.45 * u * u)
				_fire(arc_p, aim + side * u * 0.24 + up * 0.08, 6.8 + 0.55 * absf(u),
					Color("#d7c4ff").lerp(Color("#fff2c2"), absf(u)), 0.135, true, -u * 0.075)
		4: # Sun: iconic rotating golden clockwork spokes with distinct speed tiers + elevated solar corona.
			var arms := roundi(20 * amp)
			for j in arms:
				var a := TAU * j / arms + 0.22 * n
				var axis := Vector3(sin(a), 0.0, cos(a))
				for k in 3:
					_fire(origin, axis - Vector3.UP * (0.07 + 0.032 * k), 5.6 + k * 1.12,
						color.lerp(Color("#ff5226"), k * 0.36), 0.165, k == 1, 0.06 * cos(float(n)))
			if n % 2 == 0:
				var corona := roundi(12 * amp)
				for j in corona:
					var a := TAU * j / corona - time * 0.78
					var spoke := side * cos(a) + up * sin(a)
					_fire(origin + spoke * 1.15, aim + spoke * 0.28 + up * 0.14, 7.6, Color("#ffe873").lerp(Color("#ff8e3c"), 0.5 + 0.5 * sin(a * 3.0)), 0.145, true)
			for j in range(-2, 3):
				_fire(origin, aim + side * j * 0.21, 8.6, Color("#fff5c8"), 0.155, j == 0)
		5: # Philosopher's Stone: five distinct elemental emitters cycling harmoniously around the pentagram.
			for k in 5:
				var a := TAU * k / 5 + time * 0.50
				var spoke := side * cos(a) + up * sin(a)
				var p := origin + spoke * 1.68
				var width := roundi(4 * amp)
				for j in range(-width, width + 1):
					var u := float(j) / maxf(width, 1.0)
					var direction := p.direction_to(target) if (k + n) % 5 < 2 else aim + spoke * 0.30
					_fire(p, direction + side * u * 0.62 + up * sin(u * PI + a) * 0.065, 6.6 + 0.38 * k,
						ELEMENTS[k], 0.145 if j != 0 else 0.23, j % 2 == 0, 0.055 * sin(a))
			if n % 2 == 0:
				for k in 5:
					var b := TAU * k / 5 - time * 0.72 + PI * 0.2
					var spoke_b := side * cos(b) + up * sin(b)
					_fire(origin + spoke_b * 0.76, aim + spoke_b * 0.38, 8.0,
						ELEMENTS[(k + n) % 5].lerp(Color.WHITE, 0.32), 0.165, true, -0.085)
	n += 1

func _bar(i: int, a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var v := b - a
	var q := Basis(Quaternion(Vector3.RIGHT, v.normalized()))
	array.set_instance_transform(i, Transform3D(q.scaled_local(Vector3(v.length(), width, width)), a.lerp(b, 0.5)))
	array.set_instance_color(i, color)

func _seals(player: Vector3) -> void:
	var ink: Color = INKS[phase]
	var bright := ink.lerp(Color.WHITE, 0.68)
	var accent: Color = ELEMENTS[(phase + 1) % 5].lerp(Color.WHITE, 0.35)
	var forward := origin.direction_to(player)
	var side := forward.cross(Vector3.UP).normalized()
	if side.is_zero_approx(): side = Vector3.RIGHT
	var up := side.cross(forward)
	var anchor := origin - forward * 0.72
	var f := 1.0 + cast_flash * 1.15
	var idx := 0
	var outer := center + Vector3.UP * 0.049
	for j in 72:
		var a := TAU * j / 72.0
		var b := a + TAU / 72.0
		_bar(idx, outer + Vector3(cos(a), 0, sin(a)) * FIELD_RADIUS, outer + Vector3(cos(b), 0, sin(b)) * FIELD_RADIUS, 0.055, ink)
		idx += 1
		var d := side * cos(a) + up * sin(a)
		var e := side * cos(b) + up * sin(b)
		for k in 2:
			var r := f * (1.40 + k * 0.18)
			_bar(idx, anchor + d * r, anchor + e * r, 0.017 + k * 0.008, ink if k == 0 else bright)
			idx += 1
		if j % 2 == 0:
			_bar(idx, anchor + d * f * 1.60, anchor + d * f * (1.92 if j % 6 == 0 else 1.72), 0.036, bright)
			idx += 1
	# Counter-rotating inner arcane ring.
	for j in 36:
		var a := TAU * j / 36.0 - time * 0.42
		var b := a + TAU / 36.0
		var r_in := f * 0.96
		_bar(idx, anchor + (side * cos(a) + up * sin(a)) * r_in, anchor + (side * cos(b) + up * sin(b)) * r_in, 0.018, accent)
		idx += 1
	# Counter-rotating hexagram inside the seal.
	for j in 6:
		var a := TAU * j / 6.0 - time * 0.36
		var b := a + 2.0 * TAU / 6.0
		_bar(idx, anchor + (side * cos(a) + up * sin(a)) * f * 1.12, anchor + (side * cos(b) + up * sin(b)) * f * 1.12, 0.021, bright)
		idx += 1
	# Outer rotating pentagram & 5 elemental satellite nodes.
	for j in 5:
		var a := TAU * j / 5.0 + time * 0.56
		var b := a + 2.0 * TAU / 5.0
		var spoke := side * cos(a) + up * sin(a)
		var c := anchor + spoke * f * 1.44
		_bar(idx, c, anchor + (side * cos(b) + up * sin(b)) * f * 1.44, 0.029, ink)
		idx += 1
		_bar(idx, c, anchor + spoke * f * 1.98, 0.018, ELEMENTS[j] if phase == 5 else bright)
		idx += 1
		for k in 12:
			var u := TAU * k / 12.0
			var v := TAU * (k + 1) / 12.0
			_bar(idx, c + (side * cos(u) + up * sin(u)) * 0.24, c + (side * cos(v) + up * sin(v)) * 0.24, 0.042, ELEMENTS[j] if phase == 5 else bright)
			idx += 1
	# Rotating floor rune circle beneath Patchouli.
	var floor_pos := Vector3(origin.x, center.y + 0.06, origin.z)
	for j in 24:
		var a := TAU * j / 24.0 + time * 0.45
		var b := a + TAU / 24.0
		var rr := 2.4 + 0.25 * sin(time * 2.2)
		_bar(idx, floor_pos + Vector3(cos(a), 0, sin(a)) * rr, floor_pos + Vector3(cos(b), 0, sin(b)) * rr, 0.032, ink.lerp(bright, 0.35 + 0.2 * sin(time * 2.5 + a)))
		idx += 1
	array.visible_instance_count = idx

func special(key: String) -> bool:
	if not live: return false
	if key == "heal":
		if combat.hp >= combat.MAX_HP or not combat.spend_skill_power("heal"): return false
		combat.hp += 1
		return true
	if prep > 0.0: return false
	if key == "book":
		if not inventory.study.pay(combat): return false
		folio.start(inventory.study.selected, previous, origin, true)
		return true
	if skill_cd > 0.0 or (key != "potion" and not inventory.is_skill_equipped(key)): return false
	if not key in ["spark","laser","wind","ice","moon","rainbow","potion"]: return false
	if key in ["wind","ice","moon","rainbow"] and inventory.get(key + "_unlocked") != true: return false
	if key == "potion":
		var found := false
		for id in range(30,26,-1):
			if inventory.take_one(id):
				found = true
				break
		if not found: return false
	elif not combat.spend_skill_power(key):
		return false
	skill = key
	repeats = {"spark":12, "laser":8, "wind":2, "ice":5, "moon":5, "rainbow":12, "potion":1}[key]
	skill_cd = {"spark":4.0, "laser":7.0, "wind":4.0, "ice":3.5, "moon":3.8, "rainbow":4.5, "potion":1.0}[key]
	repeat_cd = 0.0
	return true

func _player_aim(core: Vector3, lead: float) -> Vector3:
	if is_instance_valid(aim_camera) and not combat.auto_lock:
		var center_px := aim_camera.get_viewport().get_visible_rect().size * .5
		return core.direction_to(aim_camera.project_position(center_px,20.))
	return core.direction_to(origin+(origin-old_origin)*lead)

func _release(core: Vector3) -> void:
	var aim := _player_aim(core,12.)
	var side := aim.cross(Vector3.UP).normalized()
	var up := side.cross(aim)
	var staff := core + side * 0.19 + Vector3.UP * 0.25
	match skill:
		"spark":
			# Preserve exact 5×3 = 15 dmg/burst while rendering brighter prismatic star beams.
			for k in 5:
				var col: Color = ELEMENTS[k].lerp(Color.WHITE, 0.25)
				stars.launch(staff + side * (k-2)*0.19 + up * (absf(k-2) * 0.06), aim * 48., col, 0.68, 0.28, k % 2 == 0, 0, 0, 3)
		"rainbow","moon","ice":
			var total := 9 if skill == "rainbow" else 5
			for k in total:
				var ink: Color = Pool.Shapes.COLORS[(k + repeats) % 7] if skill=="rainbow" else (Color("#8ef5ff") if skill=="ice" else Color("#dfd0ff"))
				var offset := (float(k) - (total-1)*0.5) * 0.115
				stars.launch(staff + up * sin(repeats * 0.9 + k * 0.6) * 0.08, (aim + side * offset) * 35.0, ink, 0.89, 0.17, k%2==0, 0.0, 0.0, 4)
		"laser":
			stars.launch(staff, aim * 51., Color("#fff288"), 0.72, 0.30, true, 0, 0, 10)
		"potion":
			stars.launch(staff, aim * 34., Color("#ff8eff"), 0.92, 0.38, true, 0, 0, 65)
		"wind":
			stars.launch(staff, aim * 42., Color("#8effc4"), 0.80, 0.39, true, 0, 0, 27)
	repeats -= 1

func _hit(a: Vector3, b: Vector3, r: float, value: int) -> bool:
	if health <= 0 or prep > 0.0: return false
	if Pool._near_sq(a - old_origin, b - origin) > (0.64+r)*(0.64+r): return false
	health = maxi(health - value, 0)
	combat.add_power(0.10 * mini(value, 7))
	return true

## Result values are emitted once per frame, not by an object per bullet.
func advance(dt: float, core: Vector3) -> String:
	if not live: return ""
	damaged = false
	skill_cd = maxf(0.0, skill_cd - dt)
	invincible = maxf(0.0, invincible - dt)
	cast_flash = maxf(0.0, cast_flash - dt)
	graze_glow = maxf(0.0, graze_glow - dt)
	time += dt
	old_origin = origin
	origin = center + Vector3(sin(time*0.61) * 2.4, 1.77 + sin(time*1.74) * 0.33, cos(time*0.49)*1.18 - 2.18)
	_seals(core)
	if prep > 0.0:
		prep = maxf(0.0, prep - dt)
		previous = core
		return ""
	wait -= dt
	if wait <= 0.0:
		_volley(core)
		wait += INTERVALS[phase] * (1.0 - (tier-1)*0.125)
	fire_cd = maxf(0., fire_cd - dt)
	if (firing or fire_once or combat.auto_fire) and fire_cd <= 0.0:
		fire_once = false
		fire_cd = 1.0 / 7.5
		var aim := _player_aim(core,11.)
		var side := aim.cross(Vector3.UP).normalized()
		var spread := 2 if combat.basic_shot_count() == 5 else 1
		var focus_w: float = combat.focus_weight if combat.get("focus_weight") != null else 0.0
		var spread_step := lerpf(0.055, 0.022, focus_w)
		for k in range(-spread, spread + 1):
			stars.launch(core + Vector3.UP*0.25, (aim + side * spread_step * k) * 36., Color("#ffec87"), 0.81, 0.14, true,0,0,4)
	if repeats > 0:
		repeat_cd -= dt
		if repeat_cd <= 0.0:
			_release(core)
			repeat_cd += 0.076
	stars.advance(dt, Vector3.ZERO, Vector3.ZERO, _hit)
	folio.advance(dt, _hit)
	if health <= 0:
		previous = core
		if phase == 5:
			end()
			return "win"
		change(phase+1)
		return "phase"
	enemy.advance(dt, previous, core)
	previous = core
	if enemy.hit and invincible <= 0.0:
		enemy.cancel(core, 4.5)
		invincible = 1.7
		if combat.get("wild") != null and combat.wild.buffs.absorb():
			return "shield"
		combat.hp = maxi(0, combat.hp - 1)
		damaged = true
		if combat.hp == 0:
			combat.add_power(-50.0)
			end()
			return "lost"
		return "hit"
	if enemy.grazes > 0 and invincible <= 0.0:
		combat.add_power(combat.graze_gain() * enemy.grazes)
		graze_glow = 0.21
		return "graze"
	return ""
