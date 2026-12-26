extends SceneTree
## godot --headless --path godot --script ../tests/light_transport.gd
const Lighting = preload("res://scripts/env/day_lighting.gd")
const Paths = preload("res://sun_paths.png")
const Shore = preload("res://lake_probes.png")
const Trail = preload("res://architecture/scarlet/scarlet_trail_mask.png")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		push_error(why)

func run() -> void:
	var data: Image = Paths.get_image()
	var shore: Image = Shore.get_image()
	var trail: Image = Trail.get_image()
	check(data.get_size()==Vector2i(1024,512) and data.has_mipmaps(), "ridge + trail layout")
	check(shore.get_size()==Vector2i(512,768), "lake world grid")
	var trail_error := 0.
	for y in range(512):
		for x in range(512):
			trail_error=maxf(trail_error,absf(data.get_pixel(x+512,y).a-trail.get_pixel(x,y).r))
	check(trail_error < .001, "all trail mask texels intact")
	var lake := shore.get_pixel(256,512)
	check(lake.r>.20 and lake.b<.065, "open water can skip to shore")
	var canopy := 0
	var inverted := 0
	for y in range(shore.get_height()):
		for x in range(shore.get_width()):
			var c := shore.get_pixel(x,y)
			if c.b > c.g+.03: canopy+=1
			if c.b < c.g: inverted+=1
	check(inverted==0 and canopy>1000,"canopy always above bank")
	var axes := [Vector3.RIGHT,Vector3(1,0,1),Vector3.BACK,Vector3(-1,0,1),Vector3.LEFT,Vector3.FORWARD]
	for i in axes.size():
		var arc := Lighting.key_path(axes[i].normalized(),1.)
		check(absf(arc.x-i)<.0001, "sector "+str(i))
	var eye := Camera3D.new()
	root.add_child(eye)
	eye.current=true
	var light := Lighting.new()
	root.add_child(light)
	light.set_perf_tier(0)
	for t in range(600):
		light.advance(t,-1,0.,.4,18.)
		var axis: Vector3 = light.cycle.lunar if light._moon_is_key else light.cycle.solar
		var p := Lighting.key_path(axis,1.)
		check(p.is_finite() and p.x>=0. and p.x<=6., "finite phase")
		check(not (light.sun.shadow_enabled and light.moon.shadow_enabled),"single caster")
	light.advance(116.,-1,0.,0.,0.)
	eye.look_at(light.cycle.solar*80.)
	check(light._solar_screen().w>.95,"visible sun")
	light.submersion=2.
	check(light._solar_screen().w==0., "no sunlight overlay under water")
	light.submersion=0.
	eye.look_at(-light.cycle.solar*80.)
	check(light._solar_screen().w==0., "no overlay behind camera")
	light.portable=true
	for tier in 3:
		light.set_perf_tier(tier)
		check(not light.frame.visible and not light.atmosphere.glow_enabled,"mobile screen budget")
	light.queue_free()
	eye.queue_free()
	await process_frame
	print("light transport, canopy cells=",canopy," TOTAL_ERRORS=",failures)
	quit(1 if failures else 0)
