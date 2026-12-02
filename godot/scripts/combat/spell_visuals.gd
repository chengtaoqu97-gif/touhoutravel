extends Node3D
## Geometry faces local -Z. The face of the green jewel is the actual firing point.
const LACQUER := preload("res://shaders/combat/spell_lacquer.gdshader")
const COLUMN := preload("res://shaders/combat/spell_column.gdshader")
const SEAL := preload("res://shaders/combat/spell_seal.gdshader")
const APERTURE := preload("res://shaders/combat/spell_aperture.gdshader")
const MOTES := preload("res://shaders/combat/spell_motes.gdshader")
const RIPPLES := preload("res://shaders/combat/spell_ripples.gdshader")
const ANDROID_COLUMN := preload("res://shaders/combat/spell_column_android.gdshader")
const OCTANT := TAU / 8.0

var _device := MeshInstance3D.new()
var _direction := Node3D.new()
var _column := Node3D.new()
var _android_column: MeshInstance3D
var _seal := MeshInstance3D.new()
var _aperture := MeshInstance3D.new()
var _dust: MultiMeshInstance3D
var _waves: MultiMeshInstance3D
var _light: OmniLight3D
var _enamel := ShaderMaterial.new()
var _core := ShaderMaterial.new()
var _sheath := ShaderMaterial.new()
var _inscription := ShaderMaterial.new()
var _halo := ShaderMaterial.new()
var _sparks := ShaderMaterial.new()
var _crests := ShaderMaterial.new()
var _android_beam := ShaderMaterial.new()
var _clock := 0.0
var _direction_hint := Vector3.FORWARD
var _android_profile := OS.has_feature("android") or "--native-ui" in OS.get_cmdline_user_args()

func _ready() -> void:
	visible = false
	_enamel.shader = LACQUER
	_device.mesh = _make_hakkero()
	_device.material_override = _enamel
	_device.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_device)
	add_child(_direction)
	_direction.add_child(_column)
	var tube := _make_tube(24,36)
	for material: ShaderMaterial in [_core, _sheath]:
		material.shader = COLUMN
		material.set_shader_parameter("shell", 1.0 if material == _sheath else 0.0)
		var layer := MeshInstance3D.new()
		layer.mesh = tube
		layer.material_override = material
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_column.add_child(layer)
	# The shader expands the unit tube from its nozzle. Override its bounds per cast.
	if _android_profile:
		_android_column = MeshInstance3D.new()
		_setup_effect(_android_column, _android_beam, ANDROID_COLUMN)
		_android_column.mesh = _make_tube(16,16)
		_android_column.hide()
		_direction.add_child(_android_column)
	_setup_effect(_seal, _inscription, SEAL)
	var quad := QuadMesh.new()
	quad.size = Vector2(2,2)
	_seal.mesh = quad
	_direction.add_child(_seal)
	_setup_effect(_aperture, _halo, APERTURE)
	_aperture.mesh = quad
	_aperture.custom_aabb = AABB(Vector3.ONE * -1.2,Vector3.ONE * 2.4)
	_direction.add_child(_aperture)
	if not _android_profile:
		_dust = MultiMeshInstance3D.new()
		_setup_effect(_dust, _sparks, MOTES)
		_dust.multimesh = _instances(_octahedron(), 32)
		_dust.custom_aabb = AABB(Vector3(-2.4,-2.4,-2.0),Vector3(4.8,4.8,2.3))
		_direction.add_child(_dust)
		_waves = MultiMeshInstance3D.new()
		_setup_effect(_waves, _crests, RIPPLES)
		_waves.multimesh = _instances(_crest_mesh(),7)
		_waves.custom_aabb = AABB(Vector3(-3.5,-3.5,-42.0),Vector3(7.0,7.0,42.3))
		_direction.add_child(_waves)
		_light = OmniLight3D.new()
		_light.light_color = Color("#ffe5bc")
		_light.omni_range = 10.5
		_light.omni_attenuation = 1.55
		_light.shadow_enabled = false
		_light.visible = false
		add_child(_light)

func _setup_effect(instance: GeometryInstance3D, material: ShaderMaterial, shader: Shader) -> void:
	material.shader = shader
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func get_muzzle() -> Vector3:
	return global_position

func update_visuals(muzzle_frame: Transform3D, end: Vector3, mode: String, elapsed: float,
		visibility_weight: float, pulse: float, delta: float) -> void:
	_clock = fmod(_clock + delta, 600.0)
	visible = visibility_weight > 0.002 or mode != "idle"
	if not visible:
		return
	global_transform = muzzle_frame.orthonormalized()
	var aim := to_local(end)
	var distance := aim.length()
	if distance > 0.001:
		_direction_hint = aim / distance
	var up := Vector3.RIGHT if absf(_direction_hint.y) > 0.996 else Vector3.UP
	_direction.basis = Basis.looking_at(_direction_hint,up)
	var charged := mode == "charge"
	var spark := mode == "spark"
	var laser := mode == "laser"
	var energy := 0.0
	if spark:
		energy = smoothstep(0.0,0.066,elapsed) * (1.0-smoothstep(3.06,3.2,elapsed))
	elif laser:
		energy = smoothstep(0.0,0.065,elapsed) * (1.0-smoothstep(4.92,5.0,elapsed))
	var buildup := smoothstep(0.0,0.8,elapsed) if charged else 0.0
	var flash := maxf(pulse, maxf(buildup,energy))
	_enamel.set_shader_parameter("presence",clampf(visibility_weight,0.0,1.0))
	_enamel.set_shader_parameter("flash",flash)
	# Jiggle about the forward axis and compress the rear housing. Both pivots are
	# at the jewel so recoil cannot detach the projectile from its muzzle.
	_device.rotation.z = pulse*(0.048*sin(_clock*67.0))
	_device.scale.z = 1.0 + 0.15*pulse
	_column.visible = (laser or (spark and not _android_profile)) and distance > 0.015
	if _column.visible:
		var width := 1.94 if spark else 0.16
		var bounds := AABB(Vector3(-width*1.1,-width*1.1,-distance-0.01),
			Vector3(width*2.2,width*2.2,distance+0.03))
		for child in _column.get_children():
			(child as MeshInstance3D).custom_aabb = bounds
		for material: ShaderMaterial in [_core, _sheath]:
			material.set_shader_parameter("reach",distance)
			material.set_shader_parameter("radius",width)
			material.set_shader_parameter("spell",1.0 if spark else 0.0)
			material.set_shader_parameter("clock_time",_clock)
			material.set_shader_parameter("energy",energy)
	if _android_profile:
		_android_column.visible = spark and energy > 0.001 and distance > 0.015
		if _android_column.visible:
			_android_column.custom_aabb = AABB(Vector3(-2.1,-2.1,-distance),Vector3(4.2,4.2,distance+0.03))
			_android_beam.set_shader_parameter("beam_length",distance)
			_android_beam.set_shader_parameter("clock_time",elapsed)
			_android_beam.set_shader_parameter("energy",energy)
	else:
		_waves.visible = spark and energy > 0.001
		if _waves.visible:
			_crests.set_shader_parameter("clock_time",elapsed)
			_crests.set_shader_parameter("reach",distance)
			_crests.set_shader_parameter("energy",energy)
		_dust.visible = charged
		if charged:
			_sparks.set_shader_parameter("clock_time",elapsed)
			_sparks.set_shader_parameter("energy",0.3+0.7*buildup)
		_light.visible = spark and energy > 0.001
		if _light.visible:
			_light.position = _direction_hint * minf(distance,5.8)
			_light.light_energy = energy*(3.4+0.33*sin(elapsed*17.0))
	_seal.visible = charged or (spark and elapsed < 0.38)
	if _seal.visible:
		var diameter_scale := lerpf(0.07,0.84,smoothstep(0.0,0.48,elapsed)) if charged else 0.84 + elapsed*0.65
		_seal.scale = Vector3.ONE * diameter_scale
		_seal.position.z = -0.075-0.20*diameter_scale
		_inscription.set_shader_parameter("clock_time",_clock)
		_inscription.set_shader_parameter("energy",1.0 if charged else 1.0-smoothstep(0.0,0.38,elapsed))
	_aperture.visible = flash > 0.008
	if _aperture.visible:
		_halo.set_shader_parameter("clock_time",_clock)
		_halo.set_shader_parameter("energy",flash)
		_halo.set_shader_parameter("radius",(0.25+0.63*float(spark)+0.42*buildup)*(1.0+0.04*sin(_clock*20.0)))

func _instances(mesh: Mesh, count: int) -> MultiMesh:
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.use_custom_data = true
	group.mesh = mesh
	group.instance_count = count
	for i in count:
		group.set_instance_transform(i,Transform3D.IDENTITY)
		group.set_instance_custom_data(i,Color(float(i)/7.0 if count == 7 else fposmod(i*0.618034,1.0),
			fposmod(i*0.754877,1.0),fposmod(i*0.56984,1.0),fposmod(i*0.438447,1.0)))
	return group

func _point(radius: float, angle: float, depth: float) -> Vector3:
	return Vector3(cos(angle)*radius,sin(angle)*radius,depth)

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	var normal := (c-a).cross(b-a).normalized()
	for point in [a,b,c]:
		st.set_color(tint)
		st.set_normal(normal)
		st.add_vertex(point)

func _band(st: SurfaceTool, r0: float, z0: float, r1: float, z1: float, color: Color) -> void:
	for j in 8:
		var a := (j+0.5)*OCTANT
		var b := a+OCTANT
		var left := _point(r0,a,z0)
		var right := _point(r0,b,z0)
		var lower := _point(r1,a,z1)
		var upper := _point(r1,b,z1)
		_tri(st,left,right,upper,color)
		_tri(st,left,upper,lower,color)

func _hardware_ink(st: SurfaceTool, position: Vector3, tangent: Vector3, outward: Vector3,
		half_length: float, half_width: float, tint: Color) -> void:
	var x := tangent*half_length
	var y := outward*half_width
	_tri(st,position-x-y,position+x-y,position+x+y,tint)
	_tri(st,position-x-y,position+x+y,position-x+y,tint)

func _make_hakkero() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Eight inward steps form continuous metal, wood, engraving and jewel faces.
	var silver := Color(0.38,0.42,0.45,0.04)
	var graphite := Color(0.13,0.16,0.18,0.02)
	var bronze := Color(0.62,0.34,0.14,0.15)
	var gold := Color(0.97,0.68,0.24,0.39)
	var wood := Color(0.28,0.16,0.11,0.04)
	var engraving := Color(0.075,0.087,0.095,0.02)
	_band(st,0.001,0.087,0.078,0.087,wood)
	# The palm-side bronze medallion reads in first person as the furnace extends.
	_band(st,0.027,0.0875,0.031,0.088,bronze)
	_band(st,0.052,0.0875,0.054,0.088,bronze)
	for sector in 8:
		var angle := sector*OCTANT
		var axis := Vector3(cos(angle),sin(angle),0)
		var tangent := Vector3(-axis.y,axis.x,0)
		for line in 3:
			var mark := axis*(0.037+line*0.004)+Vector3.BACK*0.0884
			if (sector >> line) & 1:
				_hardware_ink(st,mark-tangent*.0045,tangent,axis,.0027,.0009,gold)
				_hardware_ink(st,mark+tangent*.0045,tangent,axis,.0027,.0009,gold)
			else:
				_hardware_ink(st,mark,tangent,axis,.0072,.0009,gold)
	_band(st,0.078,0.087,0.088,0.079,silver)
	_band(st,0.088,0.079,0.088,0.068,graphite)
	_band(st,0.088,0.068,0.085,0.064,bronze)
	_band(st,0.085,0.064,0.085,0.028,wood)
	_band(st,0.085,0.028,0.091,0.025,silver)
	_band(st,0.091,0.025,0.091,0.015,graphite)
	_band(st,0.091,0.015,0.084,0.010,silver)
	_band(st,0.084,0.010,0.079,0.010,bronze)
	_band(st,0.079,0.010,0.0765,0.010,gold)
	_band(st,0.0765,0.010,0.035,0.010,engraving)
	_band(st,0.035,0.010,0.031,0.006,gold)
	_band(st,0.031,0.006,0.025,0.007,graphite)
	_band(st,0.025,0.007,0.0215,0.003,Color(0.12,0.57,0.43,0.75))
	for j in 8:
		var a := (j+0.5)*OCTANT
		var facet := Color(0.25+0.02*(j%3),0.82+0.06*(j%2),0.54,0.95)
		_tri(st,_point(0.0215,a,0.003),_point(0.0215,a+OCTANT,0.003),Vector3.ZERO,facet)
	for sector in 8:
		var angle := sector*OCTANT
		var out := Vector3(cos(angle),sin(angle),0.0)
		var tangent := Vector3(-out.y,out.x,0.0)
		for bar in 3:
			var pos := out*(0.044+bar*0.0072)+Vector3.BACK*0.00935
			var tint := gold if bar != 0 else bronze.lightened(0.12)
			if (sector >> bar) & 1:
				_hardware_ink(st,pos-tangent*0.007,tangent,out,0.0043,0.0015,tint)
				_hardware_ink(st,pos+tangent*0.007,tangent,out,0.0043,0.0015,tint)
			else:
				_hardware_ink(st,pos,tangent,out,0.0115,0.0015,tint)
	st.index()
	return st.commit()

func _make_tube(sides: int, spans: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in spans+1:
		for i in sides+1:
			var az := TAU*i/sides
			var outward := Vector3(cos(az),sin(az),0.0)
			st.set_normal(outward)
			st.set_uv(Vector2(float(i)/sides,float(z)/spans))
			st.add_vertex(outward + Vector3.FORWARD * float(z)/spans)
	for z in spans:
		for i in sides:
			var a := z*(sides+1)+i
			var b := a+sides+1
			for index in [a,a+1,b,b,a+1,b+1]:
				st.add_index(index)
	return st.commit()

func _octahedron() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var a := _point(0.72,i*PI/2.0,0.0)
		var b := _point(0.72,(i+1)*PI/2.0,0.0)
		_tri(st,a,b,Vector3.FORWARD*1.7,Color.WHITE)
		_tri(st,b,a,Vector3.BACK*1.7,Color.WHITE)
	return st.commit()

func _crest_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 48:
		var a := TAU*i/48
		var b := TAU*(i+1)/48
		var near := _point(1.0,a,-0.062)
		var far := _point(1.0,b,-0.062)
		_tri(st,near,far,_point(0.979,b,0.065),Color.WHITE)
		_tri(st,near,_point(0.979,b,0.065),_point(0.979,a,0.065),Color.WHITE)
		_tri(st,near,_point(1.017,b,0.013),far,Color.WHITE)
	return st.commit()
