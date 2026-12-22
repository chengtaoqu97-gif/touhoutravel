extends SceneTree
## Godot 4.6.3 --headless --path godot --script ../tests/v38_touhou_audio.gd

const TouhouSfx = preload("res://audio/touhou_sfx.gd")
const SummerMusic = preload("res://audio/summer_music.gd")

var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failed += 1

func run() -> void:
	# 1. All 36 SFX load as valid OGG with exact loop flags and non-zero length
	check(TouhouSfx.STREAMS.size() == 36, "TouhouSfx preloads all 36 SFX streams")
	var bad_sfx := 0
	for id: String in TouhouSfx.STREAMS:
		var stream: AudioStream = TouhouSfx.STREAMS[id]
		var want_loop: bool = id in TouhouSfx.LOOP_IDS
		var ok: bool = (stream is AudioStreamOggVorbis) and stream.get_length() > 0.04 and bool((stream as AudioStreamOggVorbis).loop) == want_loop
		if not ok:
			bad_sfx += 1
			print("  BAD SFX %s: type=%s len=%.3f loop=%s (want %s)" % [id, str(stream.get_class() if stream else "null"), stream.get_length() if stream else -1.0, str(stream.loop if stream else false), str(want_loop)])
	check(bad_sfx == 0, "All 36 SFX OGG streams valid with exact loop flags")

	# 2. All 7 BGM tracks load with loop=true and exact rhythm lengths
	var bgm_specs := {
		"res://audio/summer_wind_letters.ogg": 61.277,
		"res://audio/cirno_battle.ogg": 26.667,
		"res://audio/rumia_battle.ogg": 30.476,
		"res://audio/meiling_battle.ogg": 27.042,
		"res://audio/aya_battle.ogg": 24.615,
		"res://audio/scarlet_mansion.ogg": 33.103,
		"res://audio/patchouli_battle.ogg": 27.826,
	}
	for path: String in bgm_specs:
		var s: AudioStream = load(path)
		var exp_len: float = bgm_specs[path]
		check(s is AudioStreamOggVorbis and s.loop and absf(s.get_length() - exp_len) < 0.05,
			"%s loop=true len=%.3fs (exp %.3fs)" % [path.get_file(), s.get_length() if s else -1.0, exp_len])

	# 3. TouhouSfx pooling, rate-limit, sustained loops, ambient, mute, teardown
	var sfx := TouhouSfx.new()
	root.add_child(sfx)
	await process_frame
	check(sfx.play("shoot"), "shoot plays on first tap")
	check(not sfx.play("shoot"), "shoot rate-limited within 55ms")
	check(sfx.play("spell_declare"), "spell_declare plays immediately")
	check(sfx.play("pichuun"), "pichuun plays immediately")
	check(sfx.play("charge") and sfx.active_sustained() == "charge", "charge starts sustained voice")
	check(sfx.play("spark") and sfx.active_sustained() == "spark", "spark replaces charge")
	check(sfx.play("laser") and sfx.active_sustained() == "laser", "laser replaces spark")
	check(sfx.play("stop") and sfx.active_sustained().is_empty(), "stop clears sustained voice")
	sfx.set_ambient(0.75, false)
	sfx.set_ambient(0.2, true)
	sfx.set_enabled(false)
	check(not sfx.play("hit"), "muted TouhouSfx rejects playback")
	sfx.set_enabled(true)
	sfx.stop_all()
	sfx.queue_free()

	# 4. SummerMusic switching across all 6 shared tracks
	var music := SummerMusic.new()
	root.add_child(music)
	await process_frame
	for key in ["cirno", "rumia", "meiling", "aya", "scarlet", ""]:
		music.select_battle(key)
		var want: AudioStream = SummerMusic.LOOP
		match key:
			"cirno": want = SummerMusic.CIRNO
			"rumia": want = SummerMusic.RUMIA
			"meiling": want = SummerMusic.MEILING
			"aya": want = SummerMusic.AYA
			"scarlet": want = SummerMusic.SCARLET
		check(music.stream == want, "SummerMusic switches to '%s'" % (key if not key.is_empty() else "loop"))
	music.stop()
	music.queue_free()

	# 5. World integration check (raw source checks apply in editor/repo runs; exported PCKs compile .gd -> .gdc)
	var world_src := FileAccess.get_file_as_string("res://scripts/world.gd")
	var patch_src := FileAccess.get_file_as_string("res://scripts/patchouli/encounter.gd")
	if not world_src.is_empty():
		check(world_src.contains("add_child(sfx)") and world_src.contains("node==sfx"), "world.gd attaches sfx and exempts from indoor sleep")
		check(world_src.contains('combat._sound("shrine_warp")'), "world.gd uses shrine_warp SFX on teleport")
	else:
		check(ResourceLoader.exists("res://scripts/world.gd"), "world.gd exists in exported PCK")
	if not patch_src.is_empty():
		check(patch_src.contains("patchouli_battle.ogg") and patch_src.contains("book_cycle"), "patchouli/encounter.gd integrates dedicated BGM & book_cycle")
	else:
		check(ResourceLoader.exists("res://scripts/patchouli/encounter.gd"), "patchouli/encounter.gd exists in exported PCK")

	await process_frame
	# Allow the audio thread to drain its last mix buffers before teardown.
	await create_timer(.75).timeout
	print("V38 TOUHOU AUDIO ERRORS=%d" % failed)
	quit(failed)
