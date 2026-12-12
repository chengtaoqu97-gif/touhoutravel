extends SceneTree
## Regression for partial draw lists, off-camera sweeps, freeze and phase clear.
const Field = preload("res://scripts/boss/ice_field.gd")

class Encounter extends Node:
	var active := true
	var hits := 0
	var grazes := 0
	func strike() -> void:
		hits += 1
	func graze() -> void:
		grazes += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var boss := Encounter.new()
	var camera := Camera3D.new()
	var field := Field.new()
	root.add_child(boss)
	var view := SubViewport.new()
	view.size = Vector2i(960, 540)
	root.add_child(view)
	view.add_child(camera)
	view.add_child(field)
	camera.current = true
	var player := Vector3(0,5,0)
	camera.position = player
	field.rng.seed = 312
	var depth := [5., 120., -120., -5.]
	for i in 1024:
		field.emit(player + Vector3.FORWARD * float(depth[i % 4]), Vector3.RIGHT, 12., Field.Kind.ORB)
	field.freeze_orbs()
	field.step_enemy(.016, player, player, boss)
	assert(field.enemy.count == 1024)
	assert(field.enemy.mesh.visible_instance_count == 256)
	assert(field.distant.visible_instance_count == 256)
	camera.rotation.y = PI
	field.step_enemy(.016, player, player, boss)
	assert(field.enemy.mesh.visible_instance_count == 256)
	assert(field.distant.visible_instance_count == 256)
	field.thaw_orbs()
	field.step_enemy(.016, player, player, boss)
	assert(field.enemy.velocities[100].length() > 0.)
	field.clear_enemy()
	assert(field.enemy.mesh.visible_instance_count == 0 and field.distant.visible_instance_count == 0)
	# Crossing 60 m in one update must still hit, even behind the camera.
	for i in 64:
		field.emit(player + Vector3(40 + i,0,-36), Vector3.FORWARD, 8., Field.Kind.BLUE)
	field.emit(player + Vector3(0,0,-30), Vector3.RIGHT, 8., Field.Kind.RED)
	field.emit(player + Vector3(1.4,0,-30), Vector3.RIGHT, 8., Field.Kind.BLUE)
	field.step_enemy(.016, player, player + Vector3.FORWARD * 60., boss)
	assert(boss.hits == 1 and boss.grazes == 1)
	field.step_enemy(.016, player + Vector3.FORWARD * 60., player, boss)
	assert(boss.hits == 1 and boss.grazes == 1)
	assert(field.enemy.count == 65)
	print("PASS dense barrage: near/far, turn, freeze, clear, swept hit and single graze")
	quit()
