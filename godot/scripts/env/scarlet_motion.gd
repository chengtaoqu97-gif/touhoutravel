extends Node3D
## Author-space details. Architectural and courtyard nodes inherit their local scale.
const DayCycle = preload("res://scripts/env/day_cycle.gd")
const FOUNTAIN_FLOW := preload("res://shaders/scarlet_fountain_flow.gdshader")
const FOUNTAIN_RIPPLES := preload("res://shaders/scarlet_fountain_ripples.gdshader")
const AXIS := 32.6
# Midnight, sunrise, high sun and sunset follow the in-game sky cycle.
const HOURS := [Vector2(-45.,0.),Vector2(60.,6.),Vector2(206.,12.),
	Vector2(403.,18.),Vector2(555.,24.),Vector2(660.,30.)]

var clock_hours: Array[Node3D] = []
var clock_minutes: Array[Node3D] = []
var fountain: Node3D
var _clock_root: Node3D
var _court_root: Node3D
var _last_time := -1.

func setup(mansion_factor: Vector3 = Vector3.ONE, grounds_factor: Vector3 = Vector3.ONE) -> void:
	if is_instance_valid(fountain):
		return
	_clock_root = Node3D.new()
	_clock_root.name = "ClockTowerMotion"
	_clock_root.scale = mansion_factor
	add_child(_clock_root)
	_court_root = Node3D.new()
	_court_root.name = "CourtyardWaterMotion"
	_court_root.scale = grounds_factor
	add_child(_court_root)
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = Color("#302738")
	enamel.roughness = .64
	enamel.cull_mode = BaseMaterial3D.CULL_DISABLED
	var hour := _hand_mesh(1.48,.136,enamel)
	var minute := _hand_mesh(2.18,.102,enamel)
	_clock_pair(4.55,0.,hour,minute,"GardenClock")
	_clock_pair(-5.19,PI,hour,minute,"RearClock")
	_build_fountain()
	set_world_time(DayCycle.INITIAL_TIME)

static func time_on_dial(world_seconds: float) -> float:
	var t := fposmod(world_seconds,DayCycle.SECONDS)
	for i in HOURS.size()-1:
		var a: Vector2 = HOURS[i]
		var b: Vector2 = HOURS[i+1]
		if t <= b.x:
			return fposmod(lerpf(a.y,b.y,(t-a.x)/(b.x-a.x)),24.)
	return 0.

func set_world_time(world_seconds: float) -> void:
	if clock_hours.is_empty() or absf(_last_time-world_seconds)<.045:
		return
	_last_time = world_seconds
	var hour := time_on_dial(world_seconds)
	for pivot in clock_hours:
		pivot.rotation.z = -hour*TAU/12.
	for pivot in clock_minutes:
		pivot.rotation.z = -fposmod(hour,1.)*TAU

func set_near_detail(enabled: bool) -> void:
	if is_instance_valid(fountain):
		fountain.visible = enabled

func _clock_pair(z: float, yaw: float, hour: Mesh, minute: Mesh, label: String) -> void:
	var frame := Node3D.new()
	frame.name = label
	frame.position = Vector3(0.,28.92,z)
	frame.rotation.y = yaw
	_clock_root.add_child(frame)
	var a := _instance(frame,hour,"HourHand")
	a.position.z = .136
	var b := _instance(frame,minute,"MinuteHand")
	b.position.z = .185
	clock_hours.append(a)
	clock_minutes.append(b)

func _hand_mesh(length: float,width: float,paint: Material) -> Mesh:
	var p := PackedVector2Array([
		Vector2(-width*.52,-.46),Vector2(width*.52,-.46),
		Vector2(width*.58,length-.43),Vector2(width,length-.37),
		Vector2(0.,length),Vector2(-width,length-.37),Vector2(-width*.58,length-.43),
	])
	var flat := SurfaceTool.new()
	flat.begin(Mesh.PRIMITIVE_TRIANGLES)
	flat.set_material(paint)
	for index in Geometry2D.triangulate_polygon(p):
		flat.set_normal(Vector3.BACK)
		flat.add_vertex(Vector3(p[index].x,p[index].y,0.))
	return flat.commit()

func _build_fountain() -> void:
	fountain = Node3D.new()
	fountain.name = "FlowingFountain"
	fountain.position.z = AXIS
	_court_root.add_child(fountain)
	var mat := ShaderMaterial.new()
	mat.shader = FOUNTAIN_FLOW
	var mesher := SurfaceTool.new()
	mesher.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesher.set_material(mat)
	for i in 8:
		_arc(mesher,float(i)*TAU/8.,false,i)
	for i in 6:
		_arc(mesher,(float(i)+.46)*TAU/6.,true,i)
	_instance(fountain,mesher.commit(),"JetsAndBowlOverflow")
	var ripples := ShaderMaterial.new()
	ripples.shader = FOUNTAIN_RIPPLES
	for i in 2:
		var plane := PlaneMesh.new()
		var radius := 3.485 if i==0 else 1.058
		plane.size = Vector2.ONE * (radius*2.)
		plane.material = ripples
		var patch := _instance(fountain,plane,"BasinRipples" if i==0 else "BowlRipples")
		patch.position.y = .507 if i==0 else 1.723

func _arc(mesh: SurfaceTool,a: float,overflow: bool,index: int) -> void:
	var radial := Vector3(cos(a),0.,sin(a))
	var across := Vector3(-sin(a),0.,cos(a))
	for i in 14:
		var t0 := float(i)/14.
		var t1 := float(i+1)/14.
		for k in 5:
			var b0 := float(k)/5.*TAU
			var b1 := float(k+1)/5.*TAU
			_jet_vertex(mesh,radial,across,b0,t0,overflow,index)
			_jet_vertex(mesh,radial,across,b1,t0,overflow,index)
			_jet_vertex(mesh,radial,across,b1,t1,overflow,index)
			_jet_vertex(mesh,radial,across,b0,t0,overflow,index)
			_jet_vertex(mesh,radial,across,b1,t1,overflow,index)
			_jet_vertex(mesh,radial,across,b0,t1,overflow,index)

func _jet_vertex(mesh: SurfaceTool, radial: Vector3, across: Vector3, angle: float,
		t: float, overflow: bool, index: int) -> void:
	var r := .09+.93*t
	var y := 2.31+1.83*t-2.42*t*t
	var slope := 1.83-4.84*t
	var dr := .93
	var width := lerpf(.032,.025,t)
	if overflow:
		r = 1.16+.58*t
		y = 1.735+.135*t-1.374*t*t
		slope = .135-2.748*t
		dr = .58
		width = lerpf(.024,.035,t)
	var axis := (Vector3.UP*dr-radial*slope).normalized()
	var normal := across*cos(angle)+axis*sin(angle)
	mesh.set_uv(Vector2(float(index)*.173,t))
	mesh.set_normal(normal)
	mesh.add_vertex(radial*r+Vector3.UP*y+normal*width)

func _instance(root: Node3D,mesh: Mesh,label: String) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.name = label
	item.mesh = mesh
	# Default player pass only: clock and fountain do not add reflection/shadow passes.
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(item)
	return item
