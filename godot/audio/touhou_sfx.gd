extends Node
## Unified Touhou Project-style audio engine (pooled one-shots, sustained spell loops, ambient).
## All 36 OGG streams can be replaced in-place via tools/import_higgsfield_audio.py.

const STREAMS := {
	"shoot": preload("res://audio/sfx/shoot.ogg"),
	"hit": preload("res://audio/sfx/hit.ogg"),
	"hit_low": preload("res://audio/sfx/hit_low.ogg"),
	"graze": preload("res://audio/sfx/graze.ogg"),
	"pickup": preload("res://audio/sfx/pickup.ogg"),
	"pichuun": preload("res://audio/sfx/pichuun.ogg"),
	"spell_declare": preload("res://audio/sfx/spell_declare.ogg"),
	"charge": preload("res://audio/sfx/charge.ogg"),
	"spark": preload("res://audio/sfx/spark.ogg"),
	"laser": preload("res://audio/sfx/laser.ogg"),
	"laser_stop": preload("res://audio/sfx/laser_stop.ogg"),
	"danmaku": preload("res://audio/sfx/danmaku.ogg"),
	"ice": preload("res://audio/sfx/ice.ogg"),
	"shatter": preload("res://audio/sfx/shatter.ogg"),
	"moon": preload("res://audio/sfx/moon.ogg"),
	"wind": preload("res://audio/sfx/wind.ogg"),
	"rainbow": preload("res://audio/sfx/rainbow.ogg"),
	"book": preload("res://audio/sfx/book.ogg"),
	"book_cycle": preload("res://audio/sfx/book_cycle.ogg"),
	"potion": preload("res://audio/sfx/potion.ogg"),
	"heal": preload("res://audio/sfx/heal.ogg"),
	"break": preload("res://audio/sfx/break.ogg"),
	"retreat": preload("res://audio/sfx/retreat.ogg"),
	"defeat": preload("res://audio/sfx/defeat.ogg"),
	"shrine_activate": preload("res://audio/sfx/shrine_activate.ogg"),
	"shrine_warp": preload("res://audio/sfx/shrine_warp.ogg"),
	"bell": preload("res://audio/sfx/bell.ogg"),
	"coin": preload("res://audio/sfx/coin.ogg"),
	"shutter": preload("res://audio/sfx/shutter.ogg"),
	"water": preload("res://audio/sfx/water.ogg"),
	"broom_mount": preload("res://audio/sfx/broom_mount.ogg"),
	"ui_ok": preload("res://audio/sfx/ui_ok.ogg"),
	"ui_select": preload("res://audio/sfx/ui_select.ogg"),
	"ui_cancel": preload("res://audio/sfx/ui_cancel.ogg"),
	"broom_wind": preload("res://audio/sfx/broom_wind.ogg"),
	"underwater": preload("res://audio/sfx/underwater.ogg"),
}

const LOOP_IDS := ["laser", "broom_wind", "underwater"]
const SUSTAINED_IDS := ["charge", "spark", "laser"]

## Linear gains balanced so rapid shots never drown BGM, pichuun, or spell declarations.
const GAINS := {
	"shoot": 0.24,
	"hit": 0.34,
	"hit_low": 0.42,
	"graze": 0.44,
	"pickup": 0.44,
	"pichuun": 0.78,
	"spell_declare": 0.72,
	"charge": 0.60,
	"spark": 0.76,
	"laser": 0.40,
	"laser_stop": 0.42,
	"danmaku": 0.28,
	"ice": 0.50,
	"shatter": 0.46,
	"moon": 0.54,
	"wind": 0.58,
	"rainbow": 0.60,
	"book": 0.54,
	"book_cycle": 0.42,
	"potion": 0.56,
	"heal": 0.64,
	"break": 0.74,
	"retreat": 0.52,
	"defeat": 0.80,
	"shrine_activate": 0.66,
	"shrine_warp": 0.60,
	"bell": 0.66,
	"coin": 0.52,
	"shutter": 0.58,
	"water": 0.52,
	"broom_mount": 0.52,
	"ui_ok": 0.44,
	"ui_select": 0.34,
	"ui_cancel": 0.42,
	"broom_wind": 0.26,
	"underwater": 0.30,
}

## Minimum interval (ms) between triggers of the same event to avoid harsh comb-filtering.
const GAPS_MS := {
	"shoot": 55,
	"hit": 65,
	"hit_low": 65,
	"graze": 60,
	"pickup": 42,
	"danmaku": 95,
	"water": 180,
	"shatter": 75,
	"retreat": 110,
	"pichuun": 220,
	"spell_declare": 180,
	"break": 160,
	"defeat": 300,
	"ui_ok": 40,
	"ui_select": 30,
	"ui_cancel": 40,
}

## Priority prevents high-frequency shots from stealing voices needed for iconic cues.
const PRIORITY := {
	"shoot": 1,
	"danmaku": 1,
	"hit": 2,
	"hit_low": 3,
	"graze": 3,
	"pickup": 3,
	"shatter": 3,
	"water": 3,
	"ui_select": 2,
	"ui_ok": 3,
	"ui_cancel": 3,
	"retreat": 4,
	"ice": 4,
	"moon": 4,
	"wind": 4,
	"book": 4,
	"book_cycle": 3,
	"potion": 4,
	"broom_mount": 4,
	"bell": 4,
	"coin": 4,
	"shutter": 5,
	"shrine_activate": 5,
	"shrine_warp": 5,
	"heal": 5,
	"rainbow": 5,
	"break": 6,
	"spell_declare": 6,
	"pichuun": 7,
	"defeat": 7,
}

const PITCH_JITTER := {
	"shoot": 0.04,
	"hit": 0.045,
	"hit_low": 0.035,
	"graze": 0.055,
	"pickup": 0.035,
	"danmaku": 0.05,
	"shatter": 0.06,
	"water": 0.05,
	"retreat": 0.04,
}

const POOL_SIZE := 16

var _enabled := true
var _master := 1.0
var _voices: Array[AudioStreamPlayer] = []
var _voice_prio: PackedInt32Array = PackedInt32Array()
var _voice_time: PackedInt64Array = PackedInt64Array()
var _last_played: Dictionary = {}
var _sustained: Dictionary = {}
var _sustained_tweens: Dictionary = {}
var _active_sustained := ""
var _wind_player: AudioStreamPlayer
var _underwater_player: AudioStreamPlayer
var _wind_target := 0.0
var _underwater_target := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "TouhouSfx"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_voice_prio.resize(POOL_SIZE)
	_voice_time.resize(POOL_SIZE)
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.name = "SfxVoice%d" % i
		add_child(p)
		_voices.append(p)
	for id: String in SUSTAINED_IDS:
		var p := AudioStreamPlayer.new()
		p.name = "SfxHold_%s" % id
		p.stream = STREAMS[id]
		p.volume_linear = 0.0
		add_child(p)
		_sustained[id] = p
	_wind_player = AudioStreamPlayer.new()
	_wind_player.name = "SfxAmb_Wind"
	_wind_player.stream = STREAMS["broom_wind"]
	_wind_player.volume_linear = 0.0
	add_child(_wind_player)
	_underwater_player = AudioStreamPlayer.new()
	_underwater_player.name = "SfxAmb_Underwater"
	_underwater_player.stream = STREAMS["underwater"]
	_underwater_player.volume_linear = 0.0
	add_child(_underwater_player)


func _exit_tree() -> void:
	stop_all()


func is_enabled() -> bool:
	return _enabled


func set_enabled(on: bool) -> void:
	if _enabled == on:
		return
	_enabled = on
	if not on:
		_silence_sustained(0.05)
		_set_amb_volume(_wind_player, 0.0)
		_set_amb_volume(_underwater_player, 0.0)


func set_master(gain: float) -> void:
	_master = clampf(gain, 0.0, 1.5)


func active_sustained() -> String:
	return _active_sustained


func set_ambient(wind_level: float, submerged: bool) -> void:
	_wind_target = clampf(wind_level, 0.0, 1.0)
	_underwater_target = 1.0 if submerged else 0.0
	if not _enabled:
		_set_amb_volume(_wind_player, 0.0)
		_set_amb_volume(_underwater_player, 0.0)
		return
	var w_gain: float = GAINS["broom_wind"] * _wind_target * _master * (0.0 if submerged else 1.0)
	var u_gain: float = GAINS["underwater"] * _underwater_target * _master
	_set_amb_volume(_wind_player, w_gain)
	_set_amb_volume(_underwater_player, u_gain)


func _set_amb_volume(player: AudioStreamPlayer, target: float) -> void:
	if not is_instance_valid(player):
		return
	if target > 0.004:
		if not player.playing:
			player.play()
		player.volume_linear = lerpf(player.volume_linear, target, 0.14)
	else:
		player.volume_linear = lerpf(player.volume_linear, 0.0, 0.20)
		if player.playing and player.volume_linear < 0.004:
			player.volume_linear = 0.0
			player.stop()


func play(event: String, gain_scale: float = 1.0) -> bool:
	if not _enabled:
		return false
	if event == "stop":
		var was_laser := _active_sustained == "laser"
		_silence_sustained(0.08)
		if was_laser:
			return _play_oneshot("laser_stop", gain_scale)
		return true
	if event in SUSTAINED_IDS:
		return _start_sustained(event, gain_scale)
	if event == "idle":
		return true
	return _play_oneshot(event, gain_scale)


func _start_sustained(event: String, gain_scale: float) -> bool:
	if _active_sustained == event:
		return true
	_silence_sustained(0.06)
	var player: AudioStreamPlayer = _sustained.get(event)
	if not is_instance_valid(player):
		return false
	_active_sustained = event
	_kill_sustained_tween(event)
	player.pitch_scale = 1.0
	player.volume_linear = 0.0
	player.play()
	var target: float = float(GAINS.get(event, 0.5)) * gain_scale * _master
	if is_inside_tree():
		var tw := create_tween()
		tw.tween_property(player, "volume_linear", target, 0.04)
		_sustained_tweens[event] = tw
	else:
		player.volume_linear = target
	return true


func _silence_sustained(fade_s: float) -> void:
	_active_sustained = ""
	for id: String in _sustained:
		var player: AudioStreamPlayer = _sustained[id]
		if not is_instance_valid(player) or not player.playing:
			continue
		_kill_sustained_tween(id)
		if is_inside_tree() and fade_s > 0.0:
			var tw := create_tween()
			tw.tween_property(player, "volume_linear", 0.0, fade_s)
			tw.tween_callback(player.stop)
			_sustained_tweens[id] = tw
		else:
			player.volume_linear = 0.0
			player.stop()


func _kill_sustained_tween(id: String) -> void:
	var old: Variant = _sustained_tweens.get(id)
	if old is Tween and is_instance_valid(old):
		(old as Tween).kill()
	_sustained_tweens.erase(id)


func _play_oneshot(event: String, gain_scale: float) -> bool:
	if not STREAMS.has(event) or _voices.is_empty():
		return false
	var now := Time.get_ticks_msec()
	var gap := int(GAPS_MS.get(event, 0))
	if gap > 0 and now - int(_last_played.get(event, -10000)) < gap:
		return false
	_last_played[event] = now
	var prio := int(PRIORITY.get(event, 3))
	var chosen := -1
	var worst_prio := 999
	var oldest_time := 9223372036854775807
	for i in _voices.size():
		if not _voices[i].playing:
			chosen = i
			break
		if _voice_prio[i] < worst_prio or (_voice_prio[i] == worst_prio and _voice_time[i] < oldest_time):
			worst_prio = _voice_prio[i]
			oldest_time = _voice_time[i]
			chosen = i
	if chosen < 0:
		return false
	if _voices[chosen].playing and prio < _voice_prio[chosen]:
		return false
	var p := _voices[chosen]
	p.stop()
	p.stream = STREAMS[event]
	p.volume_linear = clampf(float(GAINS.get(event, 0.45)) * gain_scale * _master, 0.0, 1.0)
	var jitter := float(PITCH_JITTER.get(event, 0.0))
	p.pitch_scale = 1.0 + _rng.randf_range(-jitter, jitter) if jitter > 0.0 else 1.0
	p.play()
	_voice_prio[chosen] = prio
	_voice_time[chosen] = now
	return true


func stop_all() -> void:
	for p in _voices:
		if is_instance_valid(p):
			p.stop()
	_active_sustained = ""
	for id: String in _sustained_tweens.keys():
		_kill_sustained_tween(id)
	for id: String in _sustained:
		var p: AudioStreamPlayer = _sustained[id]
		if is_instance_valid(p):
			p.stop()
			p.volume_linear = 0.0
	if is_instance_valid(_wind_player):
		_wind_player.stop()
		_wind_player.volume_linear = 0.0
	if is_instance_valid(_underwater_player):
		_underwater_player.stop()
		_underwater_player.volume_linear = 0.0
