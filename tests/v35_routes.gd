extends SceneTree

const Catalog = preload("res://scripts/wild/regional_catalog.gd")
const Inventory = preload("res://scripts/player/flight_inventory.gd")
const Hud = preload("res://scripts/mobile/android_hud.gd")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		printerr("FAIL ", label)

func run() -> void:
	var w = load("res://world.tscn").instantiate()
	w.audio_enabled = false
	root.add_child(w)
	if w._native_ui:
		await w.android_ready
	w.set_process(false)
	var wild = w.combat.wild
	var meta: Array = w.shrines.metadata_list()
	var old := {"forest": true, "lake": true, "shrine": true, "scarlet_gate": true, "mountain": true}
	w.pack.restore({"activated_circles": old, "last_circle": "scarlet_gate"})
	var before: Vector3 = w.pilot.position
	w._teleport_to_circle("mountain_pass")
	check(w.pilot.position == before and w.pack.last_circle == "scarlet_gate", "locked teleport")
	var counts := {}
	var ids := {}
	var sites := {}
	for c in meta:
		var id := str(c.id)
		var pos: Vector3 = w.shrines.get_circle(id).pos
		check(not ids.has(id), "duplicate " + id)
		ids[id] = true
		counts[c.region] = counts.get(c.region, 0) + 1
		check(w.shrines.is_activated(id) == old.has(id), "old save " + id)
		if not old.has(id):
			var area := id.get_slice("_", 0)
			check(wild.region_at(Vector2(pos.x, pos.z)) == area, "habitat " + id)
			sites[area] = pos
			check(pos.y > .5 and not w._solid_scenery(pos), "clear " + id)
			for chest in w.chests.entries:
				check(chest.pos.distance_to(pos) >= 32, "chest " + id)
			w.shrines.begin_activation(id)
			w.shrines.step(2.1, pos)
		w._teleport_to_circle(id)
		check(w.pack.last_circle == id and w.shrines.near_activated(w.pilot.position), "arrive " + id)
		check(wild.in_safe_zone(w.pilot.position), "safe " + id)
		if not old.has(id):
			check(not w._solid_scenery(w.pilot.position + Vector3.UP * .15), "landing " + id)
			check(absf(w.pilot.position.y - pos.y) < 3.0, "height " + id)
		var target: Vector3 = w.shrines.respawn_position().pos
		check(target.distance_to(pos) < 3.0, "respawn " + id)
	check(ids.size() == 23 and counts.size() == Catalog.AREAS.size(), "circle count")
	for area in counts:
		check(counts[area] == (3 if area == "河谷原野" else 4), "group " + area)
	print("Routes ", counts)
	var hud = w.api if w._native_ui else Hud.new()
	if not w._native_ui:
		hud.world = w
		root.add_child(hud)
	hud.save_data = w.pack.snapshot()
	hud.save_data.circles = w.shrines.metadata_list()
	hud._show_circle("mountain_peak")
	var rows := []
	for row in hud.bag_rows.get_children():
		if row is VBoxContainer and row.get_child_count() in [3, 4]:
			rows.append(row)
	check(rows.size() == Catalog.AREAS.size(), "native groups")
	if rows.size() == Catalog.AREAS.size():
		check(rows[4].visible and not rows[0].visible, "native default area")
		hud.bag_rows.get_child(rows[0].get_index() - 1).pressed.emit()
		check(rows[0].visible, "open forest")
		rows[0].get_child(1).pressed.emit()
		check(w.pack.last_circle == "forest_west", "native destination binding")
	wild._rng.seed = 350
	for area in Catalog.AREAS:
		var origin: Vector3 = sites[area] + Vector3.UP * 3
		# Also check that natural spawn guards admit a real site near each route.
		wild.reset()
		var nearby := origin + Vector3.RIGHT * 45
		nearby.y = w._camera_floor(nearby) + 2.0
		for tick in 12:
			wild._spawn_tick(1.6, nearby)
		check(wild.region_count(area) > 0, "natural spawn " + area)
		wild.reset()
		var seen := {}
		var common := false
		for i in 100:
			var choice: int = wild._choose(["woods"], 1, area)
			if choice < Catalog.FIRST: common = true
			else:
				check(Catalog.area_of(choice) == area, "spawn table " + area)
				seen[choice] = true
		check(seen.size() == 4 and common, "common + four " + area)
		for species in seen:
			wild.reset()
			var other: String = "lake" if area != "lake" else "forest"
			check(wild.spawn_group(species, origin, other).is_empty(), "reject wrong region")
			check(wild.spawn_group(species, sites[other], area).is_empty(), "reject wrong location")
			var g: Dictionary = wild.spawn_group(species, origin, area)
			check(not g.is_empty(), "spawn " + str(species))
			if g.is_empty(): continue
			var foe = g.members[0]
			var mesh = wild._bodies[species].mm.mesh
			check(mesh.get_surface_count() == 1 and mesh.surface_get_array_len(0) < 1500, "low poly")
			check(wild.target_name(foe) == Catalog.NAMES[species - Catalog.FIRST], "lock name")
			foe.engaged = true
			for tick in 160:
				foe.advance(.04, origin + Vector3.BACK * 12, wild.field, false)
				check(wild.region_at(Vector2(foe.position.x, foe.position.z)) == area, "wander " + area)
			wild._render()
			check(wild._bodies[species].count == 1 and wild.field.enemy.count > 0, "render + fire")
			check(wild.damage(foe, 999) and wild.loot.count >= 3, "defeat + drop")
		print(area, " 4 local species + common")
	var restored := Inventory.new()
	restored.restore(w.pack.snapshot())
	check(restored.activated_circles.size() == 23 and restored.last_circle == "forest_west", "round trip")
	for key in Catalog.KEYS:
		check(restored.wild[key] >= 1, "tally " + key)
	wild.reset()
	if not w._native_ui: hud.queue_free()
	w.queue_free()
	await process_frame
	print("TOTAL_ERRORS=", errors)
	quit(1 if errors else 0)
