extends RefCounted
## Times are in quarter notes. The audio files each contain one complete loop.
const SONGS := [
	{"name":"夏风来信", "bpm":94, "beats":96, "spell":"铃符「八方清响」",
		"stream":preload("res://audio/summer_wind_letters.ogg"), "tint":Color("ffb977")},
	{"name":"宵暗回旋", "bpm":126, "beats":64, "spell":"镜符「双月回天」",
		"stream":preload("res://audio/rumia_battle.ogg"), "tint":Color("df98ff")},
	{"name":"冰湖追逐", "bpm":144, "beats":64, "spell":"结界「六花封阵」",
		"stream":preload("res://audio/cirno_battle.ogg"), "tint":Color("79dcff")},
]
const LEVELS := ["Easy", "Normal", "Hard", "Lunatic"]
const GOOD := [.18, .145, .102, .092]
const PERFECT := [.09, .07, .055, .043]
const FLIGHT := [4., 3.5, 3., 2.5]
const GAP := [1.85, 1.48, 1.2, .98]
const AREA := Vector2(7.5, 4.)
const INTRO := 4
const FINALE := 16
const SPEED := 10.5

# Lead entrances in bake_music.py, MELODY. Preserve the flute's rubato.
const LETTERS := [
	[.45,1.,2.25], [.25,1.57,2.65], [.18,1.5,2.], [.1,1.12,3.03],
	[.15,1.,2.18], [.15,2.05,3.08], [.17,1.15,2.77], [.18,1.16,3.24],
	[.25,1.81,2.48], [.08,1.59,2.47], [.25,1.8,2.78], [.12,2.75],
	[.18,1.35,2.74], [.08,2.15], [.18,1.,2.04], [.08,2.02,3.14],
	[.15,1.04,2.11], [.18,1.58,3.18], [.08,1.22,2.9], [.12,1.38,2.76],
	[.1,1.32,2.94], [.15,1.07,2.2], [.21,1.47,2.62], [.13,1.86,2.9]
]

class Wave:
	var beat: float
	var spin: float
	var pattern: int
	var points := PackedVector2Array()

var song: Dictionary
var track: int
var level: int
var seed_id: int
var period: float
var end: float
var notes := PackedFloat64Array()
var waves: Array[Wave] = []
var anchors := PackedVector2Array()

func _init(index: int, difficulty: int, variation := 0) -> void:
	track = index
	song = SONGS[index]
	level = difficulty
	seed_id = variation
	period = 60.0 / song.bpm
	end = song.beats
	# Local RNG. A retry never advances the exploration world's random stream.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3719 + 103 * index + 7 * difficulty + 65537 * variation
	var phase := rng.randf_range(0., TAU)
	for bar in range(int(end / 4) + 1):
		# Smooth, bounded path through EVERY wave. At 144 BPM the fastest
		# horizontal reversal still leaves enough time to follow at full speed.
		anchors.append(Vector2(3.9 * sin(phase), 2.25 * sin(phase * 1.7)))
		phase += rng.randf_range(.8, 1.5)
	for bar in range(1, int(end / 4)):
		_score_bar(bar)
		# Leave a musical phrase open for the fork. Both branches
		# remain reachable without dropping the player's combo.
		if bar in [2,3]: continue
		var spell := bar * 4 >= end - FINALE
		var shape := (index + floori(bar * .25)) % 3
		if spell: shape = 3 + track
		var turn := rng.randf_range(-.24, .24) + bar * .48
		var spin := rng.randf_range(.55, 1.1) * (1 if bar % 2 == 0 else -1)
		var count: int = [2, 4, 4, 6][level]
		if spell and level >= 2: count += 2
		for i in count:
			var beat := bar * 4. + (floorf(i * 8. / count) * .5)
			var wave := Wave.new()
			wave.beat = beat
			wave.spin = spin * (1.7 if spell else 1.)
			wave.pattern = shape
			_fill(wave, turn + spin * i * .26, gap(beat))
			waves.append(wave)

func _score_bar(bar: int) -> void:
	var times := [0., 2.]
	if level >= 1:
		if track == 0:
			times = LETTERS[bar].duplicate()
			# Add piano notes between widely spaced lead attacks.
			for extra in [.54, 1.34, 2.13, 3.43]:
				if level == 1 or (level == 2 and extra < 3.): continue
				var clear := true
				for note: float in times:
					if absf(note - extra) < .42: clear = false
				if clear: times.append(extra)
			times.sort()
		else:
			times = [0., 1., 2., 3.]
			if level >= 2:
				# Dark offbeats vs the ice track's repeating fast runs.
				times = [0., 1., 1.5, 2., 3., 3.5] if track == 1 else [0., .5, 1., 2., 2.5, 3.]
			if level == 3 and (bar % 2 == 0 or bar >= 12):
				times = [0., .5, 1., 1.5, 2., 2.5, 3., 3.5]
	for t: float in times:
		notes.append(bar * 4. + t)

func gap(beat: float) -> Vector2:
	var bar := clampi(floori(beat * .25), 0, anchors.size() - 2)
	return anchors[bar].lerp(anchors[bar + 1], smoothstep(0., 4., beat - 4. * bar))

func _put(wave: Wave, p: Vector2, opening: Vector2) -> void:
	if absf(p.x) > AREA.x + .26 or absf(p.y) > AREA.y + .26: return
	if p.distance_squared_to(opening) >= GAP[level] * GAP[level]:
		wave.points.append(p)

func _fill(wave: Wave, angle: float, opening: Vector2) -> void:
	var arms: int = [5, 2, 6, 8, 2, 6][wave.pattern]
	var steps := 5 + level * 2
	# Petals, paired spirals and ice spokes. In the last four bars these
	# resolve into a bell wheel, twin orbiting mirrors or a six-point seal.
	if arms == 2: steps *= 3
	for arm in arms:
		var base := angle + TAU * arm / arms
		for j in steps:
			var u := float(j + 1) / steps
			var a := base
			match wave.pattern:
				0: a += .52 * sin(PI * u) * (-1 if arm % 2 else 1)
				1: a += 4.6 * u
				2: a += .19 * sin(3. * PI * u)
				3: a += .16 * sin(5. * PI * u)
				4: a += TAU * u
				5: a += .34 * absf(2. * u - 1.)
			var p := Vector2.from_angle(a) * u * Vector2(8.5, 4.85)
			if wave.pattern == 4:
				p = Vector2.from_angle(base) * 2.9 + Vector2.from_angle(a) * Vector2(4., 3.65)
			_put(wave, p, opening)
	# A rotating ring of seals sweeps the perimeter. The offset travels with
	# the music, so neither the centre nor a corner is a permanent shelter.
	var rim := 16 + 6 * level
	for j in rim:
		var d := Vector2.from_angle(angle + TAU * j / rim)
		var r := .5 - .5 * cos(wave.beat * PI * .5)
		var p := d / maxf(absf(d.x), absf(d.y)) * AREA * (.025 + .975 * r)
		if r > .1 or j == 0: _put(wave, p, opening)
