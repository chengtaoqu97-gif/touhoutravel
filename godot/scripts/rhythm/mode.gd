extends Node
## Owns a guided flight and the audio transport from song select through results.
signal closed

const Chart = preload("res://scripts/rhythm/chart.gd")
const Duel = preload("res://scripts/rhythm/duel.gd")
const Stage = preload("res://scripts/rhythm/stage.gd")
const Hud = preload("res://scripts/rhythm/hud.gd")
const RECORDS := "user://kagura.cfg"
const NO_POINTER := -2
const MOUSE := -1

var stage := Stage.new()
var hud := Hud.new()
var music := AudioStreamPlayer.new()
var voice := AudioStreamPlayer.new()
var scores := ConfigFile.new()
var variation_rng := RandomNumberGenerator.new()
var intro_time := 0.
var latency := 0.
var finger := NO_POINTER
var goal := Vector2.ZERO
var last_drag := Vector2.ZERO
var back_quits := false

func _ready() -> void:
	back_quits = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(stage)
	add_child(layer)
	hud.camera = stage.camera
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.resized.connect(_resize)
	_resize()
	add_child(music)
	# Web samples may be scheduled on an independent clock. Request streaming
	# so that position, pause and the last audio buffer use the same timeline.
	music.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	music.finished.connect(_finished)
	music.volume_db = -80. if hud.muted else -5.
	add_child(voice)
	voice.stream = _bell()
	voice.volume_db = -80. if hud.muted else -12.
	variation_rng.randomize()
	scores.load(RECORDS)
	_best()
	stage.show_frame(0.,hud.track,null)

func _exit_tree() -> void:
	get_tree().quit_on_go_back = back_quits

func _resize() -> void:
	if not hud.size.x or not hud.size.y: return
	hud.layout()
	stage.resize(hud.size,minf(hud.size.x/960.,hud.size.y/540.))

func _bell() -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.mix_rate = 22050
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	var data := PackedByteArray()
	data.resize(12000)
	for i in 6000:
		var t := float(i)/wave.mix_rate
		var phase := TAU*880.*t
		var v := sin(phase)+.28*sin(phase*2.08)+.15*sin(phase*3.48)
		data.encode_s16(i*2,roundi(v*14000.*minf(t*800.,1.)*exp(-21.*t)))
	wave.data = data
	return wave

func _chime(pitch: float) -> void:
	voice.pitch_scale = pitch
	voice.play()

func _key() -> String:
	return "flight.%d.%d"%[hud.track,hud.level]

func _best() -> void:
	hud.best = scores.get_value("best",_key(),0)

func _play(from := 0.) -> void:
	# Leave the loop flag of the shared exploration & boss music untouched.
	music.stop()
	var source: AudioStreamOggVorbis = Chart.SONGS[hud.track].stream
	var one_shot := source.duplicate() as AudioStreamOggVorbis
	one_shot.loop = false
	music.stream = one_shot
	music.stream_paused = false
	music.play(from)

func _page(value: Hud.Page) -> void:
	hud.page = value
	hud.zones.clear()
	hud.hover = Vector2(-1,-1)
	hud.queue_redraw()
	finger = NO_POINTER

func _start() -> void:
	hud.preview = false
	stage.begin(hud.track)
	hud.duel = Duel.new(Chart.new(hud.track,hud.level,hud.variation),stage.route)
	stage.show_frame(0.,hud.track,hud.duel)
	latency = AudioServer.get_output_latency()
	_page(Hud.Page.PLAY)
	_play()
	_chime(.75)

func _result() -> void:
	music.stop()
	_page(Hud.Page.RESULT)
	if hud.duel.cleared():
		_chime(1.5)
		if hud.variation == 0 and hud.duel.score > hud.best:
			hud.best = hud.duel.score
			scores.set_value("best",_key(),hud.best)
			scores.save(RECORDS)
	else:
		_chime(.38)

func _finished() -> void:
	hud.preview = false
	if hud.page == Hud.Page.PLAY:
		hud.duel.advance(hud.duel.chart.end,hud.duel.player)
		_result()

func pause() -> void:
	if hud.page == Hud.Page.PLAY:
		music.stream_paused = true
		voice.stop()
		_page(Hud.Page.PAUSE)
	elif hud.preview:
		music.stop()
		hud.preview = false

func _notification(what: int) -> void:
	if not is_node_ready(): return
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()

func back() -> void:
	match hud.page:
		Hud.Page.PLAY: pause()
		Hud.Page.PAUSE: action("resume")
		Hud.Page.RESULT: action("select")
		_: action("close")

func _sync() -> void:
	var d := hud.duel
	var axis := Vector2(
		int(Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D)) - int(Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A)),
		int(Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)) - int(Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S)))
	var destination := d.player + axis.normalized()*20. if finger==NO_POINTER else goal
	# Advance both for frame rendering and immediately before judging an input.
	# Duel.advance rejects backwards mixer jitter and handles skipped waves.
	var seconds := music.get_playback_position() + AudioServer.get_time_since_last_mix() - latency
	var before := d.hp
	var previous := floori(d.beat)
	d.advance(seconds / d.chart.period, destination, Input.is_key_pressed(KEY_SHIFT))
	if d.finished(): _result()
	elif d.hp < before: _chime(.45)
	elif d.beat < Chart.INTRO and floori(d.beat) > previous: _chime(1.)
	elif previous < d.chart.end - Chart.FINALE - 4. and d.beat >= d.chart.end - Chart.FINALE - 4.:
		_chime([.82,.64,1.42][d.chart.track])

func _process(delta: float) -> void:
	if hud.page == Hud.Page.PLAY: _sync()
	if hud.page == Hud.Page.SELECT:
		intro_time = fmod(intro_time+delta*1.35, 1000.)
		if hud.preview and music.get_playback_position() >= 14.:
			hud.preview = false
			music.stop()
	if hud.page == Hud.Page.SELECT or hud.page == Hud.Page.PLAY:
		stage.show_frame(hud.duel.beat if hud.duel else intro_time, hud.track, hud.duel)
		hud.queue_redraw()

func action(id: String) -> void:
	match id:
		"close":
			music.stop()
			voice.stop()
			set_process(false)
			set_process_input(false)
			closed.emit()
		"select":
			music.stop()
			stage.end_flight()
			hud.duel = null
			_page(Hud.Page.SELECT)
		"start": _start()
		"reroll": hud.variation = variation_rng.randi_range(1,9999) if not hud.variation else 0
		"pause": pause()
		"resume":
			_page(Hud.Page.PLAY)
			music.stream_paused = false
		"tap", "cast":
			if hud.page != Hud.Page.PLAY: return
			_sync()
			if id == "tap" and hud.duel.tap():
				_chime(1.25 if hud.duel.feedback=="PERFECT" else 1.)
			elif id == "cast" and hud.duel.cast():
				_chime(.61)
		_:
			if id.begins_with("song"):
				var index := int(id.right(1))
				var stop := hud.preview and hud.track==index
				hud.track = index
				hud.preview = not stop and not hud.muted
				if hud.preview: _play(6.)
				else: music.stop()
			elif id.begins_with("level"):
				hud.level = int(id.right(1))
			_best()

func _press(keycode: Key) -> void:
	if keycode == KEY_ESCAPE:
		back()
		return
	match hud.page:
		Hud.Page.SELECT:
			match keycode:
				KEY_UP: action("song%d"%posmod(hud.track-1,Chart.SONGS.size()))
				KEY_DOWN: action("song%d"%posmod(hud.track+1,Chart.SONGS.size()))
				KEY_LEFT: action("level%d"%posmod(hud.level-1,4))
				KEY_RIGHT: action("level%d"%posmod(hud.level+1,4))
				KEY_ENTER, KEY_KP_ENTER: action("start")
		Hud.Page.PLAY:
			if keycode in [KEY_Z,KEY_SPACE]: action("tap")
			if keycode == KEY_X: action("cast")
		Hud.Page.PAUSE:
			if keycode == KEY_ENTER: action("resume")
		Hud.Page.RESULT:
			if keycode == KEY_ENTER: action("start")

func _point(id: int, pos: Vector2, down: bool) -> void:
	if not down:
		if id == finger: finger = NO_POINTER
		return
	var hit := hud.action_at(pos)
	if hit != "":
		action(hit)
	elif hud.page == Hud.Page.PLAY and finger == NO_POINTER:
		finger = id
		last_drag = hud.logical(pos)
		goal = hud.duel.player

func _drag(id: int, pos: Vector2) -> void:
	hud.hover = hud.logical(pos)
	if id == finger:
		goal += (hud.hover-last_drag)*Vector2(.031,-.031)
		goal = goal.clamp(-Chart.AREA, Chart.AREA)
		last_drag = hud.hover
	hud.queue_redraw()

func _input(e: InputEvent) -> void:
	if e.device == InputEvent.DEVICE_ID_EMULATION: return
	if e is InputEventKey and e.pressed and not e.echo:
		_press(e.keycode)
	elif e is InputEventScreenTouch:
		_point(e.index, e.position, e.pressed and not e.canceled)
	elif e is InputEventScreenDrag:
		_drag(e.index,e.position)
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT: _point(MOUSE,e.position,e.pressed)
	elif e is InputEventMouseMotion:
		_drag(MOUSE,e.position)
	get_viewport().set_input_as_handled()
