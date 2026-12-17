extends SceneTree
## Native scene integration check; run with a fresh XDG_DATA_HOME, no --native-ui.
## Uses the real mansion flow and original meshes. GLES image checks are separate.
const World := preload("res://world.tscn")
const FloorShader := preload("res://scripts/interior/stone_and_velvet.gdshader")
const WoodShader := preload("res://scripts/interior/carved_wood.gdshader")
const BookShader := preload("res://scripts/interior/reading_room.gdshader")
var failures := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, note: String) -> void:
	checks += 1
	if not value:
		push_error(note)
		failures += 1

func check_room(visit: Node, index: int) -> void:
	var arch: Node = visit.room_root.get_node("Architecture" if index == 0 else "Kit")
	check(arch._id == index,"correct room field")
	var floor_mat: ShaderMaterial = null
	var wood := false
	var glaze := false
	for piece in arch.find_children("*","MeshInstance3D",true,false):
		for slot in piece.mesh.get_surface_count():
			var mat: Material = piece.get_active_material(slot)
			if mat is ShaderMaterial and mat.shader == FloorShader and mat.get_shader_parameter("role") == 3:
				floor_mat = mat
			if mat is ShaderMaterial and mat.shader == WoodShader: wood = true
			if mat is ShaderMaterial and mat.shader == preload("res://scripts/interior/opal_and_lancets.gdshader"): glaze = true
	check(wood,"wood shader installed")
	check(glaze,"opal shader installed")
	check(floor_mat != null,"carpet shader installed")
	if not floor_mat: return
	check(floor_mat.get_shader_parameter("field") != null,"light map")
	check(floor_mat.get_shader_parameter("pigment") != null,"loom plan")
	check(floor_mat.get_shader_parameter("quarry") != null,"material strata")
	visit.set_clock(180.)
	await process_frame
	await process_frame
	check(floor_mat.get_shader_parameter("daylight") > .99,"daylight")
	var foot: Vector3 = floor_mat.get_shader_parameter("step_at")
	check(foot.distance_to(visit.walker.global_position)<.15,"capsule contact in player space")
	visit.set_clock(517.)
	await process_frame
	await process_frame
	check(floor_mat.get_shader_parameter("daylight") < .01,"night and day use shared clock")
	if index == 1:
		var stack: MultiMesh = visit.room_root.get_node("StacksBatch").multimesh
		check(stack.instance_count==210,"all 210 original stack transforms")
		check(stack.mesh.surface_get_material(1).shader==BookShader,"far collections")
		var close: MultiMesh = visit.room_root._book_batches[0].multimesh
		check(close.mesh.surface_get_material(0).shader==BookShader,"physical bindings")
	if index == 2:
		var table: MultiMesh = visit.room_root.get_node("PlaceSettingBatch").multimesh
		check(table.instance_count==72,"banquet seating")
		check(table.mesh.surface_get_material(0).shader==WoodShader,"banquet finishing")
		check(visit.room_root.get_node("Portrait").get_child_count()>0,"original portrait retained")
		check(visit.room_root.get_node("Clock").get_child_count()==2,"original moving hands")

func _run() -> void:
	var world := World.instantiate()
	world.audio_enabled = false
	root.add_child(world)
	world.set_process(false)
	world.pack.mark_quest_flag("meiling_defeated")
	world.pack.mark_quest_flag("patchouli_comic")
	world._enter_mansion()
	var room: Node = world.mansion_visit
	var villa: Node = room.villa
	await check_room(room,0)
	for room_id in ["library","feast","library"]:
		check(room.enter_annex(room_id),"enter "+room_id)
		check(not villa.is_inside_tree(),"foyer not processing in "+room_id)
		await check_room(room,1 if room_id=="library" else 2)
		room.leave_annex()
		await process_frame
		check(villa==room.room_root and villa.is_inside_tree(),"reused live foyer")
	await check_room(room,0)
	world._leave_mansion(false)
	await process_frame
	check(world.mansion_visit == null,"outdoor scene restored")
	world.queue_free()
	await process_frame
	print("Scarlet finishes: %d/%d" % [checks-failures,checks])
	quit(1 if failures else 0)
