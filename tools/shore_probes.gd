extends SceneTree
## Offline only. Run via tools/bake_light.py with an isolated user directory.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var dst := OS.get_environment("LAKE_PROBES")
	if dst.is_empty() or not "--native-ui" in OS.get_cmdline_user_args():
		quit(2)
		return
	preload("res://scripts/mobile/prologue_manga.gd").mark_seen()
	var w: Node = load("res://world.tscn").instantiate()
	w.audio_enabled = false
	root.add_child(w)
	await w.android_ready
	w.set_process(false)
	var file := FileAccess.open(dst, FileAccess.WRITE)
	# Use the actual compact-profile trees and the shared regional lattice.
	for key: String in w.nature._placements:
		if not key.begins_with("tree_"): continue
		for t: Transform3D in w.nature._placements[key]:
			if absf(t.origin.x)<1024. and t.origin.z<1024. and t.origin.z>=-2048.:
				record(file, t.origin, t.basis.y.length())
	var grove: Node = w.regional
	var start := Vector2i(((Vector2(-1024,-2048)-grove.WORLD_MIN)/grove.CLOSE_STEP).floor())
	for z in range(start.y,start.y+247):
		for x in range(start.x,start.x+165):
			var tree = grove._tree(x,z,false)
			if tree != null and tree.origin.y<52.:
				record(file, tree.origin, tree.scale3.y)
	file.close()
	w.queue_free()
	await process_frame
	await process_frame
	await process_frame
	quit()

func record(file: FileAccess, base: Vector3, size: float) -> void:
	file.store_line("%.3f %.3f %.3f %.3f" % [base.x,base.y,base.z,size])
