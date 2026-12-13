extends Node3D

const MeshUpload = preload("res://scripts/mobile/mesh_upload.gd")
## A floating practice kedama. Its origin is also the projectile hit-sphere centre.
const FUR := preload("res://shaders/combat/kedama.gdshader")
const GAUGE := preload("res://shaders/combat/kedama_health.gdshader")
const RESPAWN_SECONDS := 12.0
const SHOW_RANGE_SQUARED := 190.0 * 190.0
const POPUP_TIME := .54
static var shared_fur: ArrayMesh
static var shared_gauge: QuadMesh

var max_hp := 100
var hp := 100
var respawn_left := 0.0

var _anchor := Vector3.ZERO
var _variation := 0
var _age := 0.0
var _hit_age := 10.0
var _rebirth := 1.0
var _after_hit := 1.0
var _facing := 0.0
var _body: MeshInstance3D
var _bar: MeshInstance3D
var _fur_material: ShaderMaterial
var _bar_material: ShaderMaterial
var _numbers: Array[Label3D] = []
var _number_ages := PackedFloat32Array([1., 1., 1.])
var _next_number := 0

func _ready() -> void:
	_build_visuals()

func setup(anchor: Vector3, variation: int) -> void:
	_anchor = anchor
	_variation = variation
	_age = fposmod(variation * 1.73, 7.49)
	hp = max_hp
	respawn_left = 0.0
	_hit_age = 10.0
	_rebirth = 1.0
	_after_hit = 1.0
	_build_visuals()
	var coats: Array[Color] = [Color("#ffedcf"), Color("#f2e8d7"), Color("#f5e5c7"), Color("#e9edf0")]
	var ends: Array[Color] = [Color("#caad7e"), Color("#b9a699"), Color("#c8a196"), Color("#99aeb8")]
	var id := posmod(variation, coats.size())
	_fur_material.set_shader_parameter("coat", coats[id])
	_fur_material.set_shader_parameter("tips", ends[id])
	for slot in _numbers.size():
		_number_ages[slot] = POPUP_TIME
		_numbers[slot].visible = false
	_update_position()
	_bar_material.set_shader_parameter("hp_fraction", 1.0)
	_bar_material.set_shader_parameter("after_hit", 1.0)
	_fur_material.set_shader_parameter("hit_flash", 0.0)
	_body.visible = true
	_bar.visible = true

func active() -> bool:
	return hp > 0

func hit(amount: int) -> bool:
	if not active() or amount <= 0:
		return false
	var remaining := maxi(hp - amount, 0)
	_show_damage(hp - remaining)
	hp = remaining
	_hit_age = 0.0
	_bar_material.set_shader_parameter("hp_fraction", float(hp) / max_hp)
	_fur_material.set_shader_parameter("hit_flash", 1.0)
	if hp == 0:
		respawn_left = RESPAWN_SECONDS
		_bar.visible = false
		return true
	return false

func advance(dt: float) -> void:
	_age += dt
	_hit_age += dt
	if respawn_left > 0.0:
		respawn_left = maxf(0.0, respawn_left-dt)
		if respawn_left < .00001:
			respawn_left = 0.0
			hp = max_hp
			_after_hit = 1.0
			_rebirth = 0.0
			_bar_material.set_shader_parameter("hp_fraction", 1.0)
			_bar_material.set_shader_parameter("after_hit", 1.0)
	else:
		_rebirth = minf(1., _rebirth + dt / .52)
	_update_position()
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var within_range := not camera or camera.global_position.distance_squared_to(_anchor) <= SHOW_RANGE_SQUARED
	visible = within_range and (active() or _hit_age < POPUP_TIME)
	for slot in _numbers.size():
		_number_ages[slot] += dt
	if not visible:
		return
	if camera:
		var dir := camera.global_position - global_position
		if dir.x*dir.x+dir.z*dir.z > .001:
			_facing = atan2(dir.x, dir.z)
	_body.visible = active() or _hit_age < .19
	var flash := 1.-smoothstep(.022, .15, _hit_age)
	var spring := sin(_hit_age*41.)*exp(-_hit_age*15.)
	var size := smoothstep(0.,1.,_rebirth) if active() else 1.-smoothstep(.042,.19,_hit_age)
	var puff := 1.0+.018*sin(3.15*_age)
	_body.scale = Vector3(puff+.20*spring, 1.0/puff-.18*spring, puff+.12*spring)*maxf(.0001,size)
	_body.rotation = Vector3(.04*sin(_age*1.61), _facing+.07*sin(_age*1.27), .033*sin(_age*2.16)+.12*spring)
	_fur_material.set_shader_parameter("hit_flash", flash)
	var blink := absf(fposmod(_age,4.65)-2.6)
	_fur_material.set_shader_parameter("eyes_open", smoothstep(.008,.084,blink))
	_bar.visible = active() and _rebirth > .45
	var ratio := float(hp)/max_hp
	if _after_hit > ratio and _hit_age > .22:
		_after_hit = move_toward(_after_hit, ratio, dt * 1.35)
		_bar_material.set_shader_parameter("after_hit", _after_hit)
	for slot in _numbers.size():
		var number := _numbers[slot]
		var t := _number_ages[slot] / POPUP_TIME
		number.visible = t < 1.0
		if number.visible:
			var sideways := float(slot-1)*.18
			number.position = Vector3(cos(_facing)*sideways, .83+.48*t, -sin(_facing)*sideways)
			number.modulate.a = 1.-smoothstep(.48,1.,t)
			number.outline_modulate.a = number.modulate.a

func _update_position() -> void:
	var point := _anchor + Vector3(0., .106*sin(_age*1.88)+.025*sin(_age*3.23), 0.)
	if is_inside_tree():
		global_position = point
	else:
		position = point

func _show_damage(amount: int) -> void:
	var slot := _next_number
	_next_number = (_next_number+1) % _numbers.size()
	_number_ages[slot] = 0.0
	var number := _numbers[slot]
	number.text = str(amount)
	number.visible = true
	number.modulate.a = 1.0
	number.outline_modulate.a = 1.0

func _build_visuals() -> void:
	if _body:
		return
	if not shared_fur:
		shared_fur = _make_fur()
		shared_gauge = QuadMesh.new()
		shared_gauge.size = Vector2(.91,.072)
	_body = MeshInstance3D.new()
	_body.mesh = shared_fur
	_fur_material = ShaderMaterial.new()
	_fur_material.shader = FUR
	_body.material_override = _fur_material
	add_child(_body)
	_bar = MeshInstance3D.new()
	_bar.mesh = shared_gauge
	_bar_material = ShaderMaterial.new()
	_bar_material.shader = GAUGE
	_bar.material_override = _bar_material
	_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar.position.y = .74
	add_child(_bar)
	for i in 3:
		var number := Label3D.new()
		number.font_size = 36
		number.pixel_size = .0065
		number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		number.outline_size = 7
		number.modulate = Color("#ffe9a4")
		number.outline_modulate = Color("#483143")
		number.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		number.visible = false
		add_child(number)
		_numbers.append(number)

static func _make_fur() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 16
	var segments := 32
	for ring in rings+1:
		var theta := PI*ring/rings
		for segment in segments+1:
			var phi := TAU*segment/segments
			var n := Vector3(sin(theta)*cos(phi), cos(theta), sin(theta)*sin(phi))
			var scallop := sin(9.*phi+2.8*n.y)*sin(theta)*sin(theta)
			var size := 1. + .025*scallop
			var ruff := smoothstep(.37,.87,-n.y)
			var fleck := ruff*(.50+.26*sin(phi*11. + n.y*8.))+.13*(1.-n.y)
			surface.set_color(Color(.72+.18*n.y+.08*scallop,clampf(fleck,0.,1.),1.,1.))
			surface.set_normal((n+Vector3.UP*.09).normalized())
			surface.add_vertex(n*Vector3(.51,.454,.458)*size)
	for ring in rings:
		for segment in segments:
			var a := ring*(segments+1)+segment
			var b := a + segments + 1
			if ring > 0:
				surface.add_index(a)
				surface.add_index(b)
				surface.add_index(a+1)
			if ring < rings-1:
				surface.add_index(a+1)
				surface.add_index(b)
				surface.add_index(b+1)
	# Small swept locks grow out of the silhouette, with shorter locks on the face.
	var base := (rings+1)*(segments+1)
	for tuft in 21:
		var band := 0 if tuft < 12 else 1
		var azimuth := TAU*(float(tuft)/12. if band==0 else float(tuft-12)/9.+.09)
		var height := -.22+.10*sin(azimuth*3.) if band==0 else .42+.14*sin(azimuth*2.)
		var outward := Vector3(cos(azimuth),height,sin(azimuth)).normalized()
		if outward.z > .64:
			continue
		var side := Vector3(-sin(azimuth),0.,cos(azimuth))
		var tangent := outward.cross(side).normalized()
		var root := outward*Vector3(.46,.412,.417)
		var in_front := smoothstep(.25,.95,outward.z)
		var lift := -.077 if band==0 else .092
		var reach := (.095+.022*sin(tuft*17.1))*(1.-.55*in_front)
		var sweep := outward * reach + Vector3.UP*lift + side*(.095+.029*cos(tuft*3.))
		base = _add_lock(surface, base, root, side, tangent, sweep, .108 if band==0 else .121)
	# A little asymmetric cowlick gives a readable outline even at a distance.
	base = _add_lock(surface,base,Vector3(-.12,.39,.035),Vector3.RIGHT,Vector3.FORWARD,Vector3(.115,.216,-.033),.12)
	_add_lock(surface,base,Vector3(.024,.41,.10),Vector3.RIGHT,Vector3.FORWARD,Vector3(.13,.142,.041),.093)
	return MeshUpload.commit(surface)

static func _add_lock(surface: SurfaceTool, base: int, root: Vector3, across: Vector3, up: Vector3, sweep: Vector3, width: float) -> int:
	const SIDES := 7
	for ring in 3:
		var t := float(ring)*.5
		var r := width*(1.-t*.97)
		var middle := root + sweep*t + Vector3.UP*(.024*sin(PI*t))
		for j in SIDES:
			var angle := TAU*j/SIDES
			var normal := (cos(angle)*across+sin(angle)*up).normalized()
			surface.set_color(Color(.82+.15*t, .23+.51*t, 0., 1.))
			surface.set_normal((root.normalized()*.70+normal*.28+sweep.normalized()*.16).normalized())
			surface.add_vertex(middle+across*(cos(angle)*r)+up*(sin(angle)*r*.76))
	var reversed := across.cross(up).dot(sweep) < 0.
	for ring in 2:
		for j in SIDES:
			var a := base+ring*SIDES+j
			var b := base+ring*SIDES+(j+1)%SIDES
			var corners := PackedInt32Array([a,a+SIDES,b,b,a+SIDES,b+SIDES])
			if reversed:
				corners.reverse()
			for index in corners:
				surface.add_index(index)
	return base+SIDES*3
