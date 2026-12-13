extends RefCounted
## Simulate in map coordinates. Rendering samples the same trajectories.
const Chart = preload("res://scripts/rhythm/chart.gd")
const Route = preload("res://scripts/rhythm/route.gd")
const HIT := .265
const GRAZE := .59
const PIERCING := 4.0
const MAX_HP := [7, 5, 4, 3]
const TARGET := [.50, .64, .72, .8]

class Flight:
	var wave: Chart.Wave
	var encounter: Transform3D
	var origin: Vector3
	var seen := PackedByteArray()

	# The outer tips of each flower arrive before its core. This final
	# straight segment is shared by the swept collision test and rendering.
	func crossing(index: int, t: float) -> Vector3:
		var point := wave.points[index]
		return encounter * Vector3(point.x, point.y, (t-wave.beat)*10. + point.length()*.22)

	func projectile(index: int, t: float, flight: float) -> Vector3:
		var left := wave.beat-t
		if left <= .5: return crossing(index,t)
		var u := clampf((flight-left)/(flight-.5),0.,1.)
		var p := wave.points[index].rotated(wave.spin*(1.-u)) * (1.+.5*sin(PI*u))
		var target := encounter * Vector3(p.x,p.y,-5.+p.length()*.22)
		return origin.lerp(target,u) + Vector3.UP*6.*sin(PI*u)

var chart: Chart
var beat := 0.
var player := Vector2(0, -2.35)
var route: Route
var take_right := false
var rings := 0
var ring_at := -10.
var next_wave := 0
var flights: Array[Flight] = []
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

func _init(score_chart: Chart, path: Route) -> void:
	route = path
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

func position_at(t: float, offset: Vector2) -> Vector3:
	return route.seat(t,offset,take_right)

func opening(t: float) -> Vector2:
	var gap := chart.gap(t)
	var frame := route.frame(t,take_right)
	var target := route.formation(t,take_right)*Vector3(gap.x,gap.y,0.)
	var local := frame.inverse()*target
	return Vector2(local.x,local.y)

func _launch(now: float) -> void:
	var flight: float = Chart.FLIGHT[chart.level]
	while flights.size() < chart.waves.size():
		var index := flights.size()
		var wave := chart.waves[index]
		if wave.beat-flight > now: break
		var f := Flight.new()
		f.wave = wave
		f.encounter = route.formation(wave.beat,take_right)
		f.seen.resize(wave.points.size())
		var side := 1. if (index%2==0) == take_right else -1.
		f.origin = route.source(wave.beat,take_right,side)
		if wave.pattern >= 3 or index%3 == 0:
			f.origin = route.keeper(wave.beat-flight,take_right)
		flights.append(f)

func _cross(f: Flight, a: float, b: float, start: Vector3, finish: Vector3) -> void:
	var wave := f.wave
	if b-damage_at < 2.5 or b-cast_at <= PIERCING or wave.beat <= cast_at+PIERCING: return
	for j in wave.points.size():
		if f.seen[j]==2: continue
		var from := f.crossing(j,a)-start
		var move := f.crossing(j,b)-finish-from
		var u := clampf(-from.dot(move)/maxf(.000001,move.length_squared()),0.,1.)
		var distance := (from+u*move).length_squared()
		if distance < HIT*HIT and lerpf(a,b,u)-damage_at >= 2.5:
			damage_at = lerpf(a,b,u)
			f.seen[j] = 2
			hp -= 1
			combo = 0
			return
		if u<1. and distance < GRAZE*GRAZE and not f.seen[j]:
			f.seen[j] = 1
			grazes += 1
			score += 60
			charge = minf(100.,charge+2.)

func _gate() -> void:
	if beat == Route.SPLIT:
		take_right = player.x >= 0.
	if beat < Chart.INTRO or beat >= chart.end or beat == 8.: return
	var target := opening(beat)
	if beat == Route.SPLIT: target = Vector2(3. if take_right else -3.,0.)
	if player.distance_to(target) <= Route.RADIUS:
		rings += 1
		ring_at = beat
		charge = minf(100.,charge+5.)
		score += 250

func advance(now: float, goal: Vector2, focus := false) -> void:
	if finished() or now <= beat: return
	now = minf(now, chart.end)
	var speed := Chart.SPEED * (.43 if focus else 1.)
	var destination := goal.clamp(-Chart.AREA, Chart.AREA)
	# Split at route samples (including every gate) even when the audio
	# clock skips a frame. Sweep the relative 3D motion of both objects.
	while beat < now and hp > 0:
		var tick := minf(now,(floorf(beat*Route.SAMPLES)+1.)/Route.SAMPLES)
		var next := player.move_toward(destination, speed*(tick-beat)*chart.period)
		var start := position_at(beat,player)
		var finish := position_at(tick,next)
		_launch(beat)
		while next_wave < flights.size() and chart.waves[next_wave].beat+.5 < beat:
			next_wave += 1
		for i in range(next_wave,flights.size()):
			var wave := chart.waves[i]
			if wave.beat-.5 > tick: break
			if wave.beat+.5 >= beat: _cross(flights[i],beat,tick,start,finish)
		beat = tick
		player = next
		if fmod(beat,4.)==0.: _gate()
	_launch(beat)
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
	var low := route.low_pass(position_at(beat,player))
	if low: score += 100
	charge = minf(100., charge + (8. if exact else 5.) + (3. if low else 0.))
	barrier = maxf(0., barrier - (1. if exact else .7))
	return true

func cast() -> bool:
	if finished() or charge < 100. or beat - cast_at <= PIERCING: return false
	charge = 0.
	cast_at = beat
	barrier = maxf(0., barrier - 3.)
	score += 1500
	return true
