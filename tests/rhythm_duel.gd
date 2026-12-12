extends SceneTree
## No clocks or rendering needed. Fail with a nonzero exit even in release.
const Chart = preload("res://scripts/rhythm/chart.gd")
const Duel = preload("res://scripts/rhythm/duel.gd")
const Stage = preload("res://scripts/rhythm/stage.gd")
var failures := 0
var peak := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL ",label)
		failures += 1

func _initialize() -> void:
	for track in Chart.SONGS.size():
		var last_count := 0
		for level in Chart.LEVELS.size():
			var base := Chart.new(track,level)
			var again := Chart.new(track,level)
			check(base.notes.size()>last_count,"more notes at higher difficulty")
			last_count = base.notes.size()
			check(absf(base.song.stream.get_length()-base.end*base.period)<.002,"audio length")
			check(base.notes[0]>=Chart.INTRO and base.notes[-1]<base.end,"count-in & tail")
			check(base.waves[-1].pattern==3+track,"song-specific final spell")
			for i in range(1,base.notes.size()):
				check((base.notes[i]-base.notes[i-1])*base.period > 2.*Chart.GOOD[level],"unambiguous note windows")
			for i in base.waves.size():
				check(base.waves[i].points==again.waves[i].points,"identical retry")
			for seed_id in [0,1,5843,9999]:
				var c := Chart.new(track,level,seed_id)
				check(c.notes==base.notes,"only choreography varies")
				if seed_id: check(c.anchors!=base.anchors,"reroll")
				_play(c)
	_tests()
	print("Rhythm: 48 runs, peak enemy shots ",peak,", failures ",failures)
	quit(1 if failures else 0)

func _play(c: Chart) -> void:
	var d := Duel.new(c)
	var idle := Duel.new(c)
	for i in c.waves.size():
		var n := 0
		for j in range(i,c.waves.size()):
			if c.waves[j].beat - c.waves[i].beat > Chart.FLIGHT[c.level]: break
			n += c.waves[j].points.size()
		peak = maxi(peak,n)
		check(n+66+16+9+21+160 <= Stage.CAPACITY,"no missing collision geometry")
	# Follow the visible guide at 30 FPS, without using invulnerability.
	for frame in range(1,ceili(30*c.end*c.period)+2):
		var beat := frame/(30.*c.period)
		d.advance(beat,c.gap(beat))
		idle.advance(beat,Vector2.ZERO)
		if d.next_note<c.notes.size() and beat>=c.notes[d.next_note]: d.tap()
	check(d.cleared() and d.hp==Duel.MAX_HP[c.level],"reachable opening")
	check(d.perfect==c.notes.size() and d.missed==0,"full combo")
	check(idle.hp<1 and not idle.cleared(),"stationary centre is unsafe")

func _tests() -> void:
	var c := Chart.new(2,1)
	var d := Duel.new(c)
	d.advance(3.,Vector2.ZERO)
	check(not d.tap() and d.next_note==0,"early tap")
	d.advance(4.,c.gap(4.))
	check(d.tap() and d.perfect==1 and not d.tap(),"one input per note")
	d.advance(5.1 + .05/c.period,c.gap(5.))
	check(d.tap() and d.good==1,"good")
	var old_barrier := d.barrier
	d.advance(5.58,c.gap(5.58))
	check(not d.tap() and d.early>0 and d.barrier>old_barrier,"no score from mashing")
	d.advance(7.5,c.gap(7.5))
	check(d.missed==2 and d.combo==0,"late notes break combo")
	d.advance(6.,Vector2.ZERO)
	check(d.beat==7.5,"ignore backward jitter")
	for wave in c.waves: wave.points = PackedVector2Array([Vector2.ZERO])
	d = Duel.new(c)
	d.advance(4.5,Vector2(0,.45))
	check(d.grazes==1 and d.hp==5,"graze once at crossing")
	d.advance(4.9,d.player)
	check(d.grazes==1 and not d.cast(),"no double count or free spell")
	d.advance(11.,Vector2.ZERO)
	check(d.hp==2,"skipped waves and damage immunity")
	d.charge = 100.
	check(d.cast() and not d.cast(),"spell consumes charge once")
	d.advance(15.,Vector2.ZERO)
	check(d.hp==2,"four protected beats")
	d.advance(21.,Vector2.ZERO)
	check(d.hp==0 and not d.cleared(),"failure on depletion")
	d = Duel.new(c)
	d.advance(64.,Vector2(5.,-2.))
	check(d.hp==5 and not d.cleared() and d.missed==c.notes.size(),"survival alone cannot clear")
