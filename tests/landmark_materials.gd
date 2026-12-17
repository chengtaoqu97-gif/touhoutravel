extends SceneTree
## Godot 4.6.3: --headless --path godot --script ../tests/landmark_materials.gd
const Places := preload("res://scripts/env/landscape.gd")
const House := preload("res://scripts/env/scarlet_exterior.gd")
const Lighting := preload("res://scripts/env/day_lighting.gd")
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	print("PASS " if ok else "FAIL ",title)
	failed += int(not ok)

func run() -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	var light := Lighting.new()
	root.add_child(light)
	light.portable = true
	for tier in 3:
		light.set_perf_tier(tier)
		for point: Vector2 in [Places.SHRINE,Places.Scarlet.ORIGIN]:
			camera.position=Vector3(point.x,123.,point.y+22.)
			light.advance(143.,-1,.2,0.,3.)
			check(is_equal_approx(light.sun.shadow_normal_bias,1.15) and is_equal_approx(light.moon.shadow_bias,.087),
				"masonry self-shadow bias at %s, tier %d" % [point,tier])
		camera.position=Vector3(Places.SHRINE.x,121.,Places.SHRINE.y+97.)
		light.advance(143.,-1,.2,0.,3.)
		check(light.sun.shadow_normal_bias>.38 and light.sun.shadow_normal_bias<1.15,
			"bias interpolates on the approach, tier %d"%tier)
		camera.position=Vector3(Places.FOREST.x,80.,Places.FOREST.y)
		light.advance(143.,-1,.2,0.,3.)
		check(is_equal_approx(light.sun.shadow_normal_bias,.38) and is_equal_approx(light.moon.shadow_bias,.024),
			"original open-country bias restored, tier %d"%tier)
	var house := House.new()
	root.add_child(house)
	var origin := Places.Scarlet.ORIGIN
	check(house.place(Vector3(origin.x,0.,origin.y),camera),"original court and facade loaded")
	var coats := {}
	for branch: Node3D in [house.near_view,house.near_grounds]:
		for node: MeshInstance3D in branch.find_children("*","MeshInstance3D",true,false):
			for i in node.mesh.get_surface_count():
				var mat := node.get_surface_override_material(i) as ShaderMaterial
				if mat and mat.shader==House.SURFACE:
					coats[mat.get_shader_parameter("finish")]=mat
	check(coats.size()==9,"all 9 facade and court finishes bind to existing surfaces")
	check(coats.has(6) and coats.has(0) and coats[6].get_shader_parameter("pigment")==coats[0].get_shader_parameter("pigment"),
		"gate and facade share one original brick atlas")
	check(house.find_children("*","Light3D",true,false).is_empty(),"no extra local light pass")
	house.queue_free()
	light.queue_free()
	camera.queue_free()
	await process_frame
	quit(failed)
