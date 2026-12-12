extends RefCounted
## Pure simulation. The renderer reads this state, never decides a hit.
const Chart = preload("res://scripts/rhythm/chart.gd")
const HIT := .265
const GRAZE := .59
const PIERCING := 4.0
const MAX_HP := [7, 5, 4, 3]
const TARGET := [.50, .64, .72, .8]

var chart: Chart
var beat := 0.
var player := Vector2(0, -2.35)
var next_wave := 0
var next_note := 0
var hp: int
var barrier: float
var maximum: float
var score := 0
var combo := 0
var best_combo := 0
var grazes := 0
var perfect := 0
var good := 0
var missed := 0
var early := 0
var charge := 0.
var damage_at := -10.
var cast_at := -10.
var strike_at := -10.
var feedback_at := -10.
var feedback := ""
var last_tap := -10.

func _init(score_chart: Chart) -> void:
	chart = score_chart
	hp = MAX_HP[chart.level]
	maximum = ceilf(chart.notes.size() * TARGET[chart.level])
	barrier = maximum

func finished() -> bool:
	return hp <= 0 or beat >= chart.end

func cleared() -> bool:
	return hp > 0 and beat >= chart.end and barrier <= 0.

func accuracy() -> float:
	return 100. * (perfect + .7 * good) / maxi(1, next_note + early)

func _judge(label: String) -> void:
	feedback_at = beat
	feedback = label

func _drop() -> void:
	combo = 0
	missed += 1
	next_note += 1
	_judge("MISS")

func _cross(point: Vector2, at: float) -> void:
	if at - damage_at < 2.5 or at - cast_at <= PIERCING: return
	var wave := chart.waves[next_wave]
	var near := 0
	for p in wave.points:
		var d := point.distance_squared_to(p)
		if d < HIT * HIT:
			damage_at = at
			hp -= 1
			combo = 0
			return
		if d < GRAZE * GRAZE: near += 1
	grazes += near
	score += near * 60
	charge = minf(100., charge + 2. * near)

func advance(now: float, goal: Vector2, focus := false) -> void:
	if finished() or now <= beat: return
	now = minf(now, chart.end)
	var speed := Chart.SPEED * (.43 if focus else 1.)
	var destination := goal.clamp(-Chart.AREA, Chart.AREA)
	# All shots in a wave pass through z=0 on the same beat. Interpolate
	# movement to that exact instant, including when a frame skips many waves.
	while next_wave < chart.waves.size() and chart.waves[next_wave].beat <= now:
		var at := chart.waves[next_wave].beat
		var point := player.move_toward(destination, speed * (at - beat) * chart.period)
		_cross(point, at)
		next_wave += 1
		if hp <= 0:
			now = at
			break
	player = player.move_toward(destination, speed * (now - beat) * chart.period)
	beat = now
	while next_note < chart.notes.size() and (beat - chart.notes[next_note]) * chart.period > Chart.GOOD[chart.level]:
		_drop()

func tap() -> bool:
	if finished() or next_note >= chart.notes.size() or (beat - last_tap) * chart.period < .085:
		return false
	last_tap = beat
	var error := absf(beat - chart.notes[next_note]) * chart.period
	if error > Chart.GOOD[chart.level]:
		if beat >= Chart.INTRO - 1:
			# Stray inputs cost shield progress. Mashing between cues cannot
			# substitute for following the rhythm, even at low difficulty.
			_judge("EARLY")
			early += 1
			barrier = minf(maximum, barrier + 1.)
			combo = 0
			charge = maxf(0., charge - 4.)
		return false
	next_note += 1
	combo += 1
	best_combo = maxi(best_combo, combo)
	strike_at = beat
	var exact: bool = error <= Chart.PERFECT[chart.level]
	perfect += int(exact)
	good += int(not exact)
	_judge("PERFECT" if exact else "GOOD")
	score += (1000 if exact else 600) + 10 * mini(combo, 50)
	charge = minf(100., charge + (8. if exact else 5.))
	barrier = maxf(0., barrier - (1. if exact else .7))
	return true

func cast() -> bool:
	if finished() or charge < 100. or beat - cast_at <= PIERCING: return false
	charge = 0.
	cast_at = beat
	barrier = maxf(0., barrier - 3.)
	score += 1500
	return true
