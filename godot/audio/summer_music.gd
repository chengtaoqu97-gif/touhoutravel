extends AudioStreamPlayer
## Shares one music voice across exploration, interiors, and boss encounters.

const LOOP: AudioStreamOggVorbis = preload("res://audio/summer_wind_letters.ogg")
const CIRNO: AudioStreamOggVorbis = preload("res://audio/cirno_battle.ogg")
const RUMIA: AudioStreamOggVorbis = preload("res://audio/rumia_battle.ogg")
const MEILING: AudioStreamOggVorbis = preload("res://audio/meiling_battle.ogg")
const AYA: AudioStreamOggVorbis = preload("res://audio/aya_battle.ogg")
const SCARLET: AudioStreamOggVorbis = preload("res://audio/scarlet_mansion.ogg")
const FADE_IN_SECONDS := 0.42
const FADE_OUT_SECONDS := 0.28

var _enabled := false
var _level := 0.40
var _fade: Tween


func _ready() -> void:
	name = "SummerMusic"
	stream = LOOP
	volume_linear = 0.0
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	if is_instance_valid(_fade):
		_fade.kill()
	stop()


func select_battle(encounter: String) -> void:
	var next := LOOP
	match encounter:
		"cirno": next = CIRNO
		"rumia": next = RUMIA
		"meiling": next = MEILING
		"aya": next = AYA
		"scarlet": next = SCARLET
	if stream == next:
		return
	if is_instance_valid(_fade):
		_fade.kill()
	stream = next
	volume_linear = 0.0
	if _enabled:
		play()
		_transition(_level, .18)


func set_enabled(enabled: bool) -> void:
	if _enabled == enabled:
		return
	_enabled = enabled
	if enabled:
		if not playing:
			play()
		stream_paused = false
	_transition(_level if enabled else 0.0, FADE_IN_SECONDS if enabled else FADE_OUT_SECONDS)
	if not enabled:
		_fade.tween_callback(_finish_fade_out)


func set_level(gain: float) -> void:
	_level = clampf(gain, 0.0, 1.0)
	if _enabled:
		_transition(_level, FADE_IN_SECONDS)


func _transition(target: float, duration: float) -> void:
	if is_instance_valid(_fade):
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "volume_linear", target, duration)


func _finish_fade_out() -> void:
	if not _enabled:
		stream_paused = true
