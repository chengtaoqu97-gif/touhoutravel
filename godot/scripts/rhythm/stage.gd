extends Node3D
## The existing world camera drives terrain streaming, water and forest LOD.
## All projectiles, portals and the keeper are placed in that same world.
const Paper = preload("res://scripts/rhythm/paper.gd")
const Duel = preload("res://scripts/rhythm/duel.gd")
const Chart = preload("res://scripts/rhythm/chart.gd")
const Route = preload("res://scripts/rhythm/route.gd")
const CAPACITY := 1280
const PINK := Color("ff416b")
const CYAN := Color("49dfff")
const GOLD := Color("ffbd34")
var world: Node3D
var camera: Camera3D
var route: Route
var return_pilot: Callable
var return_camera: Transform3D
var previous_fov: float
var previous_near: float
var previous_mask: int
var previous_beat := 0.
var ring := ShaderMaterial.new()
var keeper: MeshInstance3D
var arms: Array[Node3D] = []
var halo: MeshInstance3D
var batch := MultiMesh.new()
var count := 0

func _mesh(parent: Node3D, shape: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func _plane(size: float, material: ShaderMaterial) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = material
	return _mesh(self, quad)

func _ready() -> void:
	camera = world.cam
	return_camera = camera.transform
	previous_fov = camera.fov
	previous_near = camera.near
	previous_mask = camera.cull_mask
	camera.near = .12
	camera.set_cull_mask_value(4,true)
	ring.shader = preload("res://scripts/rhythm/halo.gdshader")
	halo = _plane(6.7, ring)
	keeper = _mesh(self, Paper.new().maiden())
	for side: int in [-1, 1]:
		var arm := _mesh(keeper, Paper.new().sleeve(side))
		arm.position = Vector3(.20 * side,.17,0.)
		arms.append(arm)
	var node := MultiMeshInstance3D.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/rhythm/seal.gdshader")
	var sheet := QuadMesh.new()
	sheet.material = mat
	batch.mesh = sheet
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.instance_count = CAPACITY
	batch.visible_instance_count = 0
	node.multimesh = batch
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func resize(pixels: Vector2, factor: float) -> void:
	camera.fov = rad_to_deg(2. * atan(pixels.y / (960. * factor)))

func begin(track: int) -> void:
	end_flight()
	if route == null or route.track != track: route = Route.new(world.geo,track)
	return_pilot = world.pilot.begin_guided_flight()
	previous_beat = 0.

func end_flight() -> void:
	if not return_pilot.is_valid(): return
	return_pilot.call()
	return_pilot = Callable()
	world._clear_flight_effects()

func restore() -> void:
	end_flight()
	camera.transform = return_camera
	camera.fov = previous_fov
	camera.near = previous_near
	camera.cull_mask = previous_mask
	world._lighting(1.)
	hide()

func _follow(d: Duel) -> void:
	var pose := route.frame(d.beat,d.take_right)
	var dt := (d.beat-previous_beat)*d.chart.period
	previous_beat = d.beat
	var home := d.position_at(d.beat,d.player)
	world.pilot.guide(home-Vector3.UP*.48,-pose.basis.z,dt)
	# Tilt the chase camera down to show the ground. Follow a fraction of
	# steering, leaving room to see incoming patterns on both sides.
	camera.transform = pose * Transform3D(Basis(Vector3.RIGHT,-.21),
		Vector3(d.player.x*.30,3.55+d.player.y*.30,12.))
	if dt > 0.: world._flight_effects(dt,true)

func _spark(p: Vector3, size: float, ink: Color, shape: int, a: float, strength: float) -> void:
	if count >= CAPACITY: return
	var axes := camera.basis * Basis(Vector3.BACK,a).scaled(Vector3.ONE*size)
	batch.set_instance_transform(count, Transform3D(axes, p))
	batch.set_instance_custom_data(count, Color(ink.r, ink.g, ink.b, shape))
	batch.set_instance_color(count, Color(1.,1.,1.,strength))
	count += 1

func show_frame(t: float, track: int, duel: Duel) -> void:
	var tint: Color = Chart.SONGS[track].tint
	var menu := duel == null
	var spell := 0. if menu else smoothstep(duel.chart.end-20.,duel.chart.end-16.,t)
	var pulse := pow(1. - fmod(t, 1.), 3.)
	if menu:
		if route == null or route.track != track: route = Route.new(world.geo,track)
		var view := route.frame([89.,56.,21.][track],false)
		camera.transform = view * Transform3D(Basis(Vector3.RIGHT,-.29),Vector3(10,9,25))
		keeper.position = camera.transform * Vector3(-11.9,.45+.32*sin(t*1.57),-24.)
	else:
		_follow(duel)
		keeper.position = route.keeper(t,duel.take_right)
	# Use the sandbox evening, moonlight and dawn without advancing its clock.
	var time_of_day: float = [412.,492.,12.][track]
	world._lighting(1.,time_of_day+spell*12.)
	ring.set_shader_parameter("time", t)
	ring.set_shader_parameter("power", pulse + spell)
	ring.set_shader_parameter("tint", tint)
	ring.set_shader_parameter("petals", [8.,4.,6.][track])
	count = 0
	keeper.basis = camera.basis * Basis(Vector3.UP,.18*sin(.51*t))
	keeper.scale = Vector3.ONE * (4.35 if menu else 2.85)
	arms[0].rotation.z = -.3 + .24 * cos(t*1.57) - spell*.7
	arms[1].rotation.z = .26 + .22 * sin(t*1.57) + spell*.55 + pulse*.18
	halo.position = keeper.position - camera.basis.z*4.
	halo.basis = camera.basis
	halo.scale = keeper.scale * (1. + .04 * pulse + .35 * spell)
	if menu or spell > 0.:
		for i in 16:
			var a := i*TAU/16. + t*.27
			var rad := (2.43 + .19 * sin(4.*a)) * keeper.scale.x
			var offset := Vector3(cos(a)*rad, sin(a)*rad, -2.)
			_spark(keeper.position+camera.basis*offset, keeper.scale.x*.48, GOLD if i%2 else PINK, 2, a, 1. if menu else spell)
	if not menu:
		_volley(duel)
		_gates(duel)
		_counter(duel)
	# Large camera jumps (preview, restart, stalled frame) can leave the
	# automatic MultiMesh bounds a frame behind the visible projectiles.
	batch.custom_aabb = AABB(camera.position-Vector3.ONE*180.,Vector3.ONE*360.)
	batch.visible_instance_count = count

func _gates(d: Duel) -> void:
	var at := (floorf(d.beat/4.)+1.)*4.
	if at == 8. or at >= d.chart.end: return
	var pose := route.frame(at,d.take_right)
	var fork := at == Route.SPLIT
	var color := CYAN
	for side in ([-1,1] if fork else [0]):
		var gap := Vector2(side*3.,0.) if fork else d.opening(at)
		if fork: color = GOLD if side>0 else CYAN
		for j in 36:
			var a := TAU*j/36. + d.beat*.4
			var point := gap+Vector2.from_angle(a)*Route.RADIUS
			_spark(pose*Vector3(point.x,point.y,0.),.65 if j%3 else .95,color,3,a,.95)

func _volley(duel: Duel) -> void:
	var flight: float = Chart.FLIGHT[duel.chart.level]
	for i in range(duel.next_wave,duel.flights.size()):
		var f := duel.flights[i]
		var wave := f.wave
		var left := wave.beat - duel.beat
		if wave.beat <= duel.cast_at + Duel.PIERCING: continue
		var u := 1. - left / flight
		var alpha := (.45+.55*u)*smoothstep(-.46,-.08,left)
		var main: Color = [GOLD, Color("c070ff"), CYAN, PINK, Color("9380ff"), CYAN][wave.pattern]
		for j in wave.points.size():
			var p := f.projectile(j,duel.beat,flight)
			var kind := (wave.pattern + j % 2) % 3
			var color := main if j % 3 else (GOLD if wave.pattern==3 else PINK)
			_spark(p,lerpf(1.65,.88,u),color,kind,wave.points[j].angle()+u*wave.spin,alpha)

func _counter(d: Duel) -> void:
	var age := d.beat - d.cast_at
	var hit := d.beat - d.strike_at
	var home := d.position_at(d.beat,d.player)
	var axes := route.frame(d.beat,d.take_right).basis
	if d.beat-d.ring_at < .6:
		for i in 24:
			var a := TAU*i/24.+d.beat
			var p := Vector3(cos(a),sin(a),0.)*(1.6+6.*(d.beat-d.ring_at))
			_spark(home+axes*p,.66,GOLD,3,a,1.-(d.beat-d.ring_at)/.6)
	if hit < .68:
		for j in 3:
			var u := minf(1., hit * 2.)
			var p := home.lerp(keeper.position, u)
			p += axes.x*(j-1)*3.*sin(PI*u)
			_spark(p, .96+1.93*u, CYAN if j==1 else GOLD, 3, u*PI, 1.-smoothstep(.48,.68,hit))
		if hit > .41:
			for i in 18:
				var a := i*TAU/18. + hit
				var offset := Vector3(cos(a),sin(a),0.)*(hit-.41)*21.
				_spark(keeper.position+axes*(offset+Vector3.BACK*2.),.84,GOLD,3,a,1.-smoothstep(.44,.68,hit))
	if age <= Duel.PIERCING:
		for i in 112:
			var f := fmod(float(i%28)/28. + age*.56,1.)
			var a := floorf(i/28.)*PI*.5 + 6.*f + age
			var p := home.lerp(keeper.position,f)
			var r := .45 + 3.4*sin(f*PI)
			p += axes*Vector3(cos(a)*r, sin(a)*r, 0.)
			_spark(p, 1.3, GOLD if i%2 else CYAN, 3, a, .94)
		for j in 48:
			var ray := Vector2.from_angle(j*TAU/48. + age)
			var q := home + axes*Vector3(ray.x,ray.y,0.) * (age*8.)
			_spark(q, .9, GOLD, 1, ray.angle()+PI*.5, maxf(0.,1.-age*.64))
