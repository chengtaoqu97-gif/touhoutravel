extends SceneTree

const Music = preload("res://audio/summer_music.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var music := Music.new()
	root.add_child(music)
	assert(music.stream is AudioStreamOggVorbis)
	assert(music.stream.loop)
	assert(absf(music.stream.get_length() - 61.277) < .05)
	assert(not music.playing and music.volume_linear < 0.001)
	music.set_enabled(true)
	await create_timer(.50).timeout
	assert(music.playing and not music.stream_paused and absf(music.volume_linear - .40) < .01)
	music.set_level(.24)
	await create_timer(.47).timeout
	assert(absf(music.volume_linear - .24) < .01)
	music.set_enabled(false)
	await create_timer(.37).timeout
	assert(music.stream_paused and music.volume_linear < .001)
	music.set_enabled(true)
	await create_timer(.48).timeout
	assert(music.playing and not music.stream_paused and absf(music.volume_linear - .24) < .01)
	music.queue_free()
	await create_timer(.18).timeout
	print("PASS loop import, fade-in, volume, fade-out/pause, and resume")
	quit()
