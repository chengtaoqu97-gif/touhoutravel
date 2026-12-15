extends SceneTree
## godot --headless --path godot --script ../tests/scarlet_motion.gd
const Motion = preload("res://scripts/env/scarlet_motion.gd")
const Site = preload("res://scripts/env/scarlet_site.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func expect(condition: bool, label: String) -> void:
	checks += 1
	if not condition: failures += 1
	print("PASS " if condition else "FAIL ",label)

func run() -> void:
	var motion := Motion.new()
	root.add_child(motion)
	motion.setup(Site.MANSION_SCALE,Site.GROUNDS_SCALE)
	expect(motion.clock_hours.size()==2 and motion.clock_minutes.size()==2,"two faces, independent hour and minute hands")
	var a := motion.clock_hours[0]
	var b := motion.clock_minutes[0]
	var rest := a.global_position
	expect(is_equal_approx(rest.y,28.92*Site.MANSION_SCALE.y),"clock hands follow scaled tower")
	expect(is_equal_approx(motion.clock_hours[1].global_position.z,(-5.19-.136)*Site.MANSION_SCALE.z),"back clock faces out behind the tower")
	motion.set_world_time(151.)
	var first_hour := a.rotation.z
	var first_minute := b.rotation.z
	motion.set_world_time(155.)
	expect(a.rotation.z<first_hour and b.rotation.z<first_minute,"advancing game time moves both hands clockwise")
	expect(is_equal_approx(a.rotation.z,motion.clock_hours[1].rotation.z) and is_equal_approx(b.rotation.z,motion.clock_minutes[1].rotation.z),"two faces show the same time")
	expect(a.global_position.is_equal_approx(rest),"rotating hands stay anchored")
	expect(Motion.time_on_dial(60.)==6. and Motion.time_on_dial(206.)==12. and Motion.time_on_dial(403.)==18.,"dial aligned to dawn, solar noon and dusk")
	expect(absf(Motion.time_on_dial(599.99)-Motion.time_on_dial(.01))<.01,"world-day wrap keeps clock hands continuous")
	motion.set_world_time(555.)
	expect(is_zero_approx(sin(a.rotation.z)) and is_zero_approx(sin(b.rotation.z)),"midnight at twelve")
	expect(motion.fountain.get_child_count()==3,"single jet batch plus two water surfaces")
	var arcs := motion.fountain.get_node("JetsAndBowlOverflow") as MeshInstance3D
	expect(arcs.mesh.get_faces().size()==14*14*5*6,"eight rising jets, six overflow arcs, low geometry budget")
	expect(arcs.get_aabb().size.y>2. and arcs.get_aabb().size.x>3.,"jets connect the nozzle, upper bowl and main basin")
	expect(is_equal_approx(motion.fountain.global_position.z,32.6*Site.GROUNDS_SCALE.z),"water follows the scaled fountain")
	motion.set_near_detail(false)
	expect(not motion.fountain.is_visible_in_tree() and a.is_visible_in_tree(),"far tier hides fountain passes but keeps clock alive")
	motion.set_near_detail(true)
	expect(motion.fountain.is_visible_in_tree(),"near tier restores water")
	print("scarlet motion: %d checks, %d failed" % [checks,failures])
	quit(failures)
