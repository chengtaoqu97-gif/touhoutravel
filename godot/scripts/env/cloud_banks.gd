extends Node3D

const SKY := preload("res://shaders/cloud_banks.gdshader")
var rng := RandomNumberGenerator.new()
var cover := 0.0
var last_time := 0.0
var drift := Vector2.ZERO
var batches: Array[MultiMesh] = []
var capacity := 0
var span := 0.0
var material := ShaderMaterial.new()
var density := 0.0
var _detail_factor := 1.0
var _last_published := -1.0

func setup(lite: bool, far_clip: float, clock: float) -> void:
	rng.randomize()
	last_time = clock
	span = minf(far_clip * .94, 3400.0 if lite else 5700.0)
	capacity = 14 if lite else 30
	material.shader = SKY
	material.set_shader_parameter("reach", span)
	for kind in 4:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_custom_data = true
		batch.mesh = _bank(kind, lite)
		batch.instance_count = capacity
		batch.custom_aabb = AABB(Vector3(-18000,-500,-16000),Vector3(36000,4200,32000))
		for i in capacity:
			var size := rng.randf_range(.038,.093) * span
			var origin := Vector3(rng.randf_range(-span,span), minf(790.0+kind*154.,span*(.30+kind*.065)),rng.randf_range(-span,span))
			var axes := Basis(Vector3.UP,rng.randf_range(-.65,.65)).scaled(Vector3.ONE*size)
			batch.set_instance_transform(i,Transform3D(axes,origin))
			batch.set_instance_custom_data(i,Color(rng.randf(),float(i)/capacity,0,1))
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		batches.append(batch)
	roll(rng.randf())
	density = cover
	advance(clock,0.0)

func roll(value: float) -> void:
	cover = 0.0 if value < .12 else value

func set_perf_tier(tier: int) -> void:
	_detail_factor = [1.0, .78, .54][clampi(tier,0,2)]
	# Leave the underlying density intact so daily weather is unaffected.
	_update_visible()

func advance(clock: float, dt: float) -> void:
	if clock < last_time: roll(rng.randf())
	last_time = clock
	drift += Vector2(1.48,.43)*dt
	material.set_shader_parameter("drift",drift)
	density = move_toward(density,cover,dt*.065)
	material.set_shader_parameter("coverage",density)
	if absf(density-_last_published)>.008:
		_last_published = density
		RenderingServer.global_shader_parameter_set("genso_cloud_cover",density)
	_update_visible()

func _update_visible() -> void:
	var count := ceili(density*capacity*_detail_factor)
	for batch in batches:
		if batch.visible_instance_count != count: batch.visible_instance_count = count

func _bank(kind: int, lite: bool) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sphere := SphereMesh.new()
	sphere.radial_segments = 9 if lite else 14
	sphere.rings = 5 if lite else 8
	var data := sphere.get_mesh_arrays()
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	# A low wide base and overlapping lobes share a continuous, flattened underside.
	for k in (6 if lite else 10):
		var a := k*2.39996
		var lobe := Vector3(cos(a)*rng.randf_range(.69,1.25),rng.randf_range(.01,.14),sin(a)*.54)
		var radii := Vector3(.78,rng.randf_range(.22,.54),.56)
		if k == 0:
			lobe = Vector3.ZERO
			radii = Vector3(1.55,.35,.78)
		elif k == 1:
			lobe = Vector3(.22,0,-.04)
			radii = Vector3(.87,.87,.72)
		for ix in ids:
			var n := (vertices[ix]*Vector3(2,1,2)).normalized()
			var pos := lobe+n*radii
			var billow := sin(pos.x*8.3+pos.z*.57)*sin(pos.z*4.7+pos.y*4.1)
			pos += n*(.043*billow)
			pos.y = maxf(-.135+.04*billow,pos.y)
			pos *= Vector3(1.+.19*kind,1.-.19*kind,1.)
			surface.set_normal((n*.64+pos*Vector3(.15,.6,.29)).normalized())
			surface.add_vertex(pos)
	surface.index()
	return surface.commit()
