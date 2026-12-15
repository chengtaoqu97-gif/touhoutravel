extends SceneTree
## Godot 4.6.3 headless: verify actual nonplanar geometry and draw/instance budget.
const Enemy = preload("res://scripts/boss/meiling_barrage.gd")
const Skill = preload("res://scripts/combat/rainbow_rush.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)

func check_mesh(mesh: Mesh, limit: int, label: String) -> void:
	var face := mesh.get_faces()
	var bounds := mesh.get_aabb()
	expect(face.size()>=36 and face.size()/3<=limit,"%s: bounded triangle budget (%d)" % [label,face.size()/3])
	expect(bounds.size.x>.12 and bounds.size.y>.12 and bounds.size.z>.12,
		"%s: three-dimensional mesh bounds" % label)
	var distinct := {}
	for p: Vector3 in face: distinct[p.snappedf(.001)]=true
	expect(distinct.size()>=12,"%s: independent volume vertices" % label)

func run() -> void:
	var enemy := Enemy.new()
	root.add_child(enemy)
	enemy.prepare(Vector3.ZERO,enemy,false,3)
	for i in 6: enemy.fire(Vector3(i,1.,0.),Vector3(1.,.2,-2.),i,i,4.)
	enemy.draw_shots()
	expect(enemy.shots.use_colors and enemy.shots.use_custom_data,"enemy shots retain instance palette and kind")
	expect(enemy.shots.visible_instance_count==6 and enemy.shots.instance_count==512,"all forms share one bounded enemy MultiMesh")
	check_mesh(enemy.shots.mesh,160,"enemy qi")
	var skill := Skill.new()
	root.add_child(skill)
	expect(skill.batch.use_colors and skill.batch.use_custom_data and skill.batch.instance_count==126,
		"player's two bodies and tails share a 126-slot MultiMesh")
	check_mesh(skill.batch.mesh,192,"player qi")
	print("volumetric bullet mesh: %d checks, %d failed" % [checks,failures])
	quit(failures)
