extends SceneTree
## Godot 4.6.3 --headless --path godot --script ../tests/rainbow_rush.gd
const World := preload("res://world.tscn")
const Inventory := preload("res://scripts/player/flight_inventory.gd")
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failed += 1

func check_mesh(mesh: ArrayMesh, faces: int) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var marks: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var normals: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var star_min := 1.0
	var front := false
	var back := false
	var centered_tail := false
	var edges := {}
	for i in range(0, vertices.size(), 3):
		var p := vertices[i]
		if marks[i].y > 0.5:
			centered_tail = centered_tail or (absf(p.x) > .1 and p.z > .2 and p.z < .8)
			continue
		star_min = minf(star_min, marks[i].x)
		front = front or p.z < -.5
		back = back or p.z > .5
		var normal := Vector3.octahedron_decode(normals[i])
		for j in 3:
			var a := vertices[i+j].snapped(Vector3.ONE * .0001)
			var b := vertices[i+(j+1)%3].snapped(Vector3.ONE * .0001)
			var key := [a,b] if a < b else [b,a]
			edges[key] = int(edges.get(key, 0)) + 1
		if normal.dot(vertices[i]+vertices[i+1]+vertices[i+2]) <= 0.0:
			check(false, "star face normal points inward")
	check(mesh.get_surface_count() == 1 and faces == 90 and vertices.size() == faces * 3, "single surface geometry capped at 90 triangles")
	check(front and back and star_min < .5 and edges.values().all(func(v):return v == 2), "watertight rounded body and notched volumetric star morph")
	check(centered_tail, "three-dimensional tapers around the flight axis")

func run() -> void:
	var w := World.instantiate()
	w.audio_enabled = false
	root.add_child(w)
	w.set_process(false)
	var c: Node = w.combat
	var r: Node = c.rainbow
	var b: Node = w.meiling_story.fight
	var n := InputEventKey.new()
	n.keycode = KEY_N
	n.pressed = true
	w._input(n)
	check(not r.casting and r.cooldown == 0.0, "key cannot bypass reward")
	w.pack.unlock_rainbow()
	w.pack.set_skill_equipped("rainbow", false)
	w._command(["combat", "rainbow"])
	check(not r.casting and not w.pack.unlock_rainbow(), "touch requires equipment, no duplicate unlock")
	var copy := Inventory.new()
	copy.restore(JSON.parse_string(JSON.stringify(w.pack.snapshot())))
	check(copy.rainbow_unlocked and not copy.is_skill_equipped("rainbow"), "saved manual unequip")
	copy.restore({"wind_unlocked":true, "equipped_skills":{"ice":false}})
	check(not copy.rainbow_unlocked and copy.wind_unlocked and not copy.is_skill_equipped("ice"), "legacy slot unchanged")

	w.pack.set_skill_equipped("rainbow", true)
	c.auto_fire = false
	c.hp = 2
	c.power = 10.0
	var door: Vector3 = w.scarlet.global_position + Vector3(0, 1.5, 80)
	var wall := door + Vector3.RIGHT * 8.0
	check(not c.terrain.solid_hit(wall, wall + Vector3.FORWARD * 8.0, true).is_empty(), "narrow iron fence blocks a high-speed ray")
	check(c.terrain.solid_hit(door, door + Vector3.FORWARD * 8.0, true).is_empty(), "gate walkway is open")
	var court: Vector3 = w.meiling_story.arena_center
	w.pilot.set_mounted(true)
	w.pilot.snap(court + Vector3(0, 10, 12), court + Vector3(0, 10, -8))
	w._update_pilot_camera()
	b.begin()
	b.actor.global_position = court + Vector3(0, 10, -8)
	check(not c.ice_targets().has(b.actor), "no target during phase entry")
	b.prep = 0.0
	c._update_lock_target()
	check(c.locked_target == b.actor and c.locked_name == "红美铃" and c.target_point(b.actor) == b.core(), "lock onto torso")
	var center: Vector3 = b.core()
	check(c.trace_shot(center - Vector3.RIGHT, center + Vector3.RIGHT).get("boss", false), "ordinary shot at torso")
	check(not c.trace_shot(center - Vector3.RIGHT - Vector3.UP, center + Vector3.RIGHT - Vector3.UP).get("boss", false), "empty space at feet is safe")
	var before: int = b.hp
	c._apply_aoe_damage(center, 0.38, 15)
	check(before - b.hp == 15, "potion centre matches target lock")
	c._clear_bullets_in_radius(center, 11.0)
	check(b.field.pending_cancel == 11.0, "potion cancellation reaches guard field")
	c.command("laser")
	c.advance(0.03)
	check(before - b.hp == 18, "existing laser hits the same target")
	c.cancel()
	c.power = 0.0
	before = b.hp
	w._input(n)
	check(not r.casting and r.cooldown == 0., "N cannot cast for zero P")
	c.power = 10.
	w._input(n)
	check(r.casting and r.cooldown == 4.5 and c.power == 0.0 and c.hp == 2 and c.spark_cd == 0.0, "N spends exactly 10 P without healing")
	check(r.batch.instance_count == 126 and r.batch.use_colors and r.batch.use_custom_data, "one 126-slot coloured batch")
	check_mesh(r.batch.mesh, r.TRIS_PER_SHOT)
	for i in 27:
		c.prepare_pose()
		c.advance(1.0 / 30.0)
	check(not r.casting and r.count > 0 and r._wave == 14, "14 salvos in 0.9 seconds with live trails")
	w._command(["combat", "rainbow"])
	check(not r.casting and is_equal_approx(r.cooldown, 3.6), "touch cannot reset keyboard cooldown")
	for i in 39: c.advance(1.0 / 30.0)
	check(r.count == 0 and r.batch.visible_instance_count == 0, "all slots returned")
	check(before - b.hp == 84, "swept volleys hit torso once per salvo")
	c.power = c.MAX_POWER
	w._command(["combat", "spark"])
	check(c.mode == "charge" and c.power == 100.0 and r.cooldown > 0.0, "Master Spark spends 100 P despite Rainbow cooldown")
	c.cancel()
	r.advance(2.3)
	w._command(["combat", "rainbow"])
	check(r.casting and c.power == 90.0, "touch casts at 4.5 seconds despite Spark cooldown")
	c.cancel()
	check(r.count == 0 and not r.casting and r.cooldown > 0.0, "cancel stops emission without free recast")
	b._end()
	c._update_lock_target()
	check(c.current_boss() == c.encounter and not c.ice_targets().has(b.actor), "encounter reset makes guard untargetable")
	w.queue_free()
	for frame in 5: await process_frame
	quit(failed)
