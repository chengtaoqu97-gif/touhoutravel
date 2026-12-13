extends Node3D
## Perspective arena. One camera layer, one instanced draw for shots & sparks.
const Paper = preload("res://scripts/rhythm/paper.gd")
const Duel = preload("res://scripts/rhythm/duel.gd")
const Chart = preload("res://scripts/rhythm/chart.gd")
const MASK := 1 << 18
const CAPACITY := 1024
const PINK := Color("ff416b")
const CYAN := Color("49dfff")
const GOLD := Color("ffbd34")
var camera := Camera3D.new()
var sky := ShaderMaterial.new()
var ring := ShaderMaterial.new()
var keeper: MeshInstance3D
var arms: Array[Node3D] = []
var hero: MeshInstance3D
var halo: MeshInstance3D
var batch := MultiMesh.new()
var count := 0

func _mesh(parent: Node3D, shape: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.layers = MASK
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func _plane(size: float, material: ShaderMaterial) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = material
	return _mesh(self, quad)

func _ready() -> void:
	camera.position.z = 12.
	camera.far = 150.
	camera.cull_mask = MASK
	camera.environment = Environment.new()
	add_child(camera)
	camera.make_current()
	sky.shader = preload("res://scripts/rhythm/twilight.gdshader")
	_plane(700., sky).position.z = -95.
	_mesh(self, Paper.new().gates())
	ring.shader = preload("res://scripts/rhythm/halo.gdshader")
	halo = _plane(6.7, ring)
	keeper = _mesh(self, Paper.new().maiden())
	for side: int in [-1, 1]:
		var arm := _mesh(keeper, Paper.new().sleeve(side))
		arm.position = Vector3(.20 * side,.17,0.)
		arms.append(arm)
	hero = _mesh(self, Paper.new().swallow())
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
	node.layers = MASK
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func resize(pixels: Vector2, factor: float) -> void:
	camera.fov = rad_to_deg(2. * atan(pixels.y / (960. * factor)))
	sky.set_shader_parameter("extent", pixels / (540. * factor))

func _spark(p: Vector3, size: float, ink: Color, shape: int, a: float, strength: float) -> void:
	if count >= CAPACITY: return
	var axes := Basis(Vector3.BACK, a).scaled(Vector3.ONE * size)
	batch.set_instance_transform(count, Transform3D(axes, p))
	batch.set_instance_custom_data(count, Color(ink.r, ink.g, ink.b, shape))
	batch.set_instance_color(count, Color(1.,1.,1.,strength))
	count += 1

func show_frame(t: float, track: int, duel: Duel) -> void:
	var tint: Color = Chart.SONGS[track].tint
	var menu := duel == null
	var spell := 0. if menu else smoothstep(duel.chart.end-20.,duel.chart.end-16.,t)
	var pulse := pow(1. - fmod(t, 1.), 3.)
	sky.set_shader_parameter("time", t)
	sky.set_shader_parameter("tint", tint)
	sky.set_shader_parameter("crescendo", spell)
	ring.set_shader_parameter("time", t)
	ring.set_shader_parameter("power", pulse + spell)
	ring.set_shader_parameter("tint", tint)
	ring.set_shader_parameter("petals", [8.,4.,6.][track])
	count = 0
	keeper.position = Vector3(-11.9,.45,-12.) if menu else Vector3(3.2*sin(t*.31),6.6,-18)
	keeper.position.y += .32 * sin(t*1.57)
	keeper.scale = Vector3.ONE * (4.35 if menu else 2.26)
	keeper.rotation.y = .18 * sin(.51*t)
	arms[0].rotation.z = -.3 + .24 * cos(t*1.57) - spell*.7
	arms[1].rotation.z = .26 + .22 * sin(t*1.57) + spell*.55 + pulse*.18
	halo.position = keeper.position + Vector3.FORWARD * 4.
	if menu: halo.position.x -= 2.
	halo.scale = keeper.scale * (1. + .04 * pulse + .35 * spell)
	hero.visible = not menu
	for i in 66:
		var x := fposmod(i*43.13 + t*.45, 54.) - 27.
		var y := fposmod(i*14.77 - .32*t, 29.) - 14.5
		_spark(Vector3(x, y, -9.-(i%8)), .24, tint, 3, 1.1*i+t*.5, .61)
	if menu or spell > 0.:
		for i in 16:
			var a := i*TAU/16. + t*.27
			var rad := (2.43 + .19 * sin(4.*a)) * keeper.scale.x
			var offset := Vector3(cos(a)*rad, sin(a)*rad, -2.)
			_spark(keeper.position+offset, keeper.scale.x*.48, GOLD if i%2 else PINK, 2, a, 1. if menu else spell)
	if not menu:
		_volley(duel)
		_counter(duel)
	batch.visible_instance_count = count

func _volley(duel: Duel) -> void:
	var flight: float = Chart.FLIGHT[duel.chart.level]
	for i in range(duel.next_wave, duel.chart.waves.size()):
		var wave := duel.chart.waves[i]
		var left := wave.beat - duel.beat
		if left > flight: break
		if wave.beat <= duel.cast_at + Duel.PIERCING: continue
		var u := 1. - left / flight
		var hand := Vector2(3.2*sin((wave.beat-flight)*.31), 6.6)
		var rot := Transform2D(wave.spin * (1.-u), Vector2.ZERO)
		var center := hand * (1. - smoothstep(0., .86, u))
		var z := -18. * (1. - u)
		var spread := smoothstep(-.06,.64,u) * (1.+.38*sin(PI*u))
		var size := lerpf(.89,.82,u)
		var alpha := smoothstep(.08,.38,u) * lerpf(.23,1.,u)
		var main: Color = [GOLD, Color("c070ff"), CYAN, PINK, Color("9380ff"), CYAN][wave.pattern]
		for j in wave.points.size():
			var point := wave.points[j]
			var xy := center + (rot * point) * spread
			xy.x += signf(point.x) * (1.-smoothstep(.06,.68,u)) * 3.25
			var kind := (wave.pattern + j % 2) % 3
			var color := main if j % 3 else (GOLD if wave.pattern==3 else PINK)
			_spark(Vector3(xy.x,xy.y,z), size, color, kind, point.angle()+u*wave.spin, alpha)

func _counter(d: Duel) -> void:
	var age := d.beat - d.cast_at
	var hit := d.beat - d.strike_at
	var dash := sin(PI * clampf(age / Duel.PIERCING,0.,1.))
	var home := Vector3(d.player.x,d.player.y,0.)
	hero.position = home.lerp(keeper.position, dash*.40)
	hero.rotation.z = .08*sin(d.beat*2.)
	hero.visible = d.beat - d.damage_at > 2.5 or fmod(d.beat, .26) < .16
	# Keep a trail at the player's actual plane while the star flies ahead.
	for i in 9:
		var theta := TAU*i/9. + d.beat
		var point := home + Vector3(.66*cos(theta), .45*sin(theta), .2)
		_spark(point, .16, CYAN, 3, theta, .68)
	if hit < .68:
		for j in 3:
			var u := minf(1., hit * 2.)
			var p := home.lerp(keeper.position, u)
			p.x += (j-1)*3.*sin(PI*u)
			_spark(p, .96+1.93*u, CYAN if j==1 else GOLD, 3, u*PI, 1.-smoothstep(.48,.68,hit))
		if hit > .41:
			for i in 18:
				var a := i*TAU/18. + hit
				var offset := Vector3(cos(a),sin(a),0.)*(hit-.41)*21.
				_spark(keeper.position+offset+Vector3.BACK*2.,.84,GOLD,3,a,1.-smoothstep(.44,.68,hit))
	if age <= Duel.PIERCING:
		for i in 112:
			var f := fmod(float(i%28)/28. + age*.56,1.)
			var a := floorf(i/28.)*PI*.5 + 6.*f + age
			var p := hero.position.lerp(keeper.position,f)
			var r := .45 + 3.4*sin(f*PI)
			p += Vector3(cos(a)*r, sin(a)*r, 0.)
			_spark(p, 1.3, GOLD if i%2 else CYAN, 3, a, .94)
		for j in 48:
			var ray := Vector2.from_angle(j*TAU/48. + age)
			var q := home + Vector3(ray.x,ray.y,0.) * (age*8.)
			_spark(q, .9, GOLD, 1, ray.angle()+PI*.5, maxf(0.,1.-age*.64))
