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
	enemy.init_pool(1152)
	add_child(stars)
	stars.init_pool(192)
	add_child(folio)
	# Brass filament rings, petals and boundary all share one mesh/material.
	array.transform_format = MultiMesh.TRANSFORM_3D
	array.use_colors = true
	var bar := BoxMesh.new()
	bar.size = Vector3.ONE
	array.mesh = bar
	array.instance_count = 360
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
	cast_flash = 0.32
	match phase:
		0: # Fire: alternating fans shingle around a straight aimed core.
			for layer in 3:
				var width := roundi(7 * amp)
				for j in range(-width, width + 1):
					var a := 0.16 * j / amp + (layer - 1) * 0.08 + sin(n * 1.7) * 0.13
					_fire(origin, aim.rotated(Vector3.UP, a) + up * (layer - 1) * 0.105,
						7.0 + layer * 0.65, color.lerp(Color("#ffd654"), float(layer) * 0.42), 0.15, layer == 1)
			_fire(origin, aim, 10.8, Color("#ff935a"), 0.27)
		1: # Water: concentric tilted droplets with alternating gravitational fall.
			for shell in 2:
				var size := roundi(23.0 * amp)
				for j in size:
					var a := j * TAU / size + n * 0.27
					var spoke := side * cos(a) + up * sin(a)
					var tilt := 0.19 + 0.12 * shell + 0.07 * sin(4.0 * a + time)
					_fire(origin + spoke * 0.18, aim + spoke * tilt + up * 0.12,
						6.9 + 1.4 * shell, color.lerp(Color("#bceaff"), float(shell) * 0.57), 0.145, false, 0.0, 1.52)
			if n % 2 == 0: _fire(origin, aim, 9.2, Color("#4985ff"), 0.24)
		2: # Wood: two interlocking leafy helices plus a breath between triads.
			for hand: float in [-1.0,1.0]:
				for j in roundi(19.0 * amp):
					var a := hand * (n * 0.34 + j * 0.29 / amp)
					var spoke := side * cos(a) + up * sin(a)
					var b := 0.10 + 0.022 * j / amp
					_fire(origin + spoke * 0.52, aim + spoke * b, 6.1 + j * 0.13 / amp, color.lerp(Color("#dbff7a"), absf(sin(a))), 0.17, true, hand * 0.14)
			if n % 3 != 2:
				for j in range(-2,3): _fire(origin, aim + side * j * 0.13, 10.0, color, 0.13)
		3: # Moon: two high crescents, offset by a gap that sweeps sideways.
			for hand: float in [-1.0,1.0]:
				var source := origin + side * hand * 2.2 + up * 0.65
				var width := roundi(13 * amp)
				for j in range(-width,width + 1):
					var a := j * 0.125 / amp
					var p := source + (side * hand * cos(a) + up * sin(a)) * 1.23
					var goal := target + side * (a * 2.76 + hand * 0.54) + up * sin(a * 3 + n) * 0.32
					_fire(p, p.direction_to(goal), 6.65 + absf(a) + fposmod(0.37 * n, 1.0), color.lerp(Color("#fff1cf"), absf(a) / 2.0), 0.15, j % 2 == 0)
		4: # Sun: rotating radial spokes at waist height and an elevated corona.
			var arms := roundi(22 * amp)
			for j in arms:
				var a := TAU * j / arms + 0.23 * n
				var axis := Vector3(sin(a), 0.0, cos(a))
				for k in 3:
					_fire(origin, axis - Vector3.UP * (0.11 + 0.056 * k), 6.2 + k * 1.27,
						color.lerp(Color("#ff5b30"), k * 0.34), 0.17, k == 1, 0.08 * cos(float(n)))
			for j in range(-2,3): _fire(origin, aim + side * j * 0.18, 9.4, Color("#fff2bb"), 0.15)
		5: # Philosopher's Stone: pentagonal orrery. Two elements aim at a
			# snapshot, three fan outward; the next pulse rotates the safe lanes.
			for k in 5:
				var a := TAU * k / 5 + time * 0.56
				var spoke := side * cos(a) + up * sin(a)
				var p := origin + spoke * 1.55
				var width := roundi(4 * amp)
				for j in range(-width,width + 1):
					var u := float(j) / width
					var direction := p.direction_to(target) if (k + n) % 5 < 2 else aim + spoke * 0.27
					_fire(p, direction + side * u * 0.56 + up * sin(u * PI + a) * 0.095, 7.4 + 0.44 * k,
						ELEMENTS[k], 0.14 if j != 0 else 0.23, j % 3 == 0, 0.075 * sin(a))
	n += 1

func _bar(i: int, a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var v := b - a
	var q := Basis(Quaternion(Vector3.RIGHT, v.normalized()))
	array.set_instance_transform(i, Transform3D(q.scaled_local(Vector3(v.length(), width, width)), a.lerp(b, 0.5)))
	array.set_instance_color(i, color)

func _seals(player: Vector3) -> void:
	var ink: Color = INKS[phase]
	var bright := ink.lerp(Color.WHITE, 0.60)
	var forward := origin.direction_to(player)
	var side := forward.cross(Vector3.UP).normalized()
	if side.is_zero_approx(): side = Vector3.RIGHT
	var up := side.cross(forward)
	var anchor := origin - forward * 0.72
	var f := 1.0 + cast_flash * 0.9
	var idx := 0
	for j in 72:
		var a := TAU * j / 72.0
		var b := a + TAU / 72.0
		var outer := center + Vector3.UP * 0.049
		_bar(idx, outer + Vector3(cos(a),0,sin(a))*FIELD_RADIUS, outer + Vector3(cos(b),0,sin(b))*FIELD_RADIUS, 0.05, ink)
		idx += 1
		var d := side * cos(a) + up * sin(a)
		var e := side * cos(b) + up * sin(b)
		for k in 2:
			var r := f * (1.40 + k * 0.16)
			_bar(idx, anchor + d * r, anchor + e * r, 0.015 + k * 0.007, ink if k == 0 else bright)
			idx += 1
		if j % 2 == 0:
			_bar(idx, anchor + d * f * 1.59, anchor + d * f * (1.83 if j % 6 == 0 else 1.69), 0.035, bright)
			idx += 1
	for j in 5:
		var a := TAU * j / 5.0 + time * 0.56
		var b := a + 2.0 * TAU / 5.0
		var c := anchor + (side * cos(a) + up * sin(a)) * f * 1.4
		_bar(idx, c, anchor + (side * cos(b) + up * sin(b)) * f * 1.4, 0.026, ink)
		idx += 1
		for k in 12:
			var u := TAU*k/12.0
			var v := TAU*(k+1)/12.0
			_bar(idx, c + (side*cos(u)+up*sin(u)) * 0.22, c + (side*cos(v)+up*sin(v)) * 0.22, 0.038, ELEMENTS[j] if phase==5 else bright)
			idx += 1
	array.visible_instance_count = idx

func special(key: String) -> bool:
	if not live: return false
	if key == "heal":
		if combat.power < 50.0 or combat.hp >= 3: return false
		combat.add_power(-50.0)
		combat.hp += 1
		return true
	if prep > 0.0: return false
	if key == "book":
		if not inventory.study.pay(combat): return false
		folio.start(inventory.study.selected, previous, origin, true)
		return true
	if skill_cd > 0.0 or not inventory.is_skill_equipped(key): return false
	if not key in ["spark","laser","wind","ice","moon","rainbow","potion"]: return false
	if key in ["wind","ice","moon","rainbow"] and inventory.get(key + "_unlocked") != true: return false
	if key == "spark":
		if combat.power < 100: return false
		combat.add_power(-100)
	elif key == "potion":
		var found := false
		for id in range(30,26,-1):
			if inventory.take_one(id):
				found = true
				break
		if not found: return false
	elif combat.has_method("spend_skill_power") and not combat.spend_skill_power(key):
		return false
	skill = key
	repeats = {"spark":12, "laser":8, "wind":2, "ice":5, "moon":5, "rainbow":12, "potion":1}[key]
	skill_cd = {"spark":4.0, "laser":7.0, "wind":4.0, "ice":3.5, "moon":3.8, "rainbow":4.5, "potion":1.0}[key]
	repeat_cd = 0.0
	return true

func _release(core: Vector3) -> void:
	var aim := (origin + (origin-old_origin) * 12.0 - core).normalized()
	var side := aim.cross(Vector3.UP).normalized()
	var staff := core + side * 0.19 + Vector3.UP * 0.25
	match skill:
		"spark":
			for k in 5:
				stars.launch(staff + side * (k-2)*0.17, aim * 46., ELEMENTS[k], 0.65, 0.24, false,0,0,3)
		"rainbow","moon","ice":
			var total := 9 if skill == "rainbow" else 5
			for k in total:
				var ink: Color = Pool.Shapes.COLORS[(k + repeats) % 7] if skill=="rainbow" else (INKS[1] if skill=="ice" else INKS[3])
				stars.launch(staff, (aim + side * (float(k) - (total-1)*0.5) * 0.115) * 34.0, ink, 0.87, 0.14, k%2==0, 0.0,0.0,4)
		"laser": stars.launch(staff, aim * 49., INKS[4], 0.7, 0.24, false,0,0,10)
		"potion": stars.launch(staff, aim * 33., INKS[5], 0.9, 0.32, true,0,0,65)
		"wind": stars.launch(staff, aim * 41., INKS[2], 0.78, 0.34, true,0,0,27)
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
		var aim := (origin + (origin-old_origin) * 11.0 - core).normalized()
		var side := aim.cross(Vector3.UP).normalized()
		var spread := 1 if combat.power >= 100 else 0
		if combat.has_method("basic_shot_count"): spread = 2 if combat.basic_shot_count() >= 5 else 1
		for k in range(-spread, spread + 1):
			stars.launch(core + Vector3.UP*0.25, (aim + side * 0.055*k) * 36., Color("#ffec87"), 0.81, 0.14, true,0,0,4)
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
