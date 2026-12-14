extends RefCounted
## Sparse metre cells outlive streamed meshes. Only the current 256 m window
## is uploaded. R = heat, G = charcoal, B = bare earth, A = impact envelope.
const Day = preload("res://scripts/env/day_cycle.gd")
const Geography = preload("res://scripts/env/landscape.gd")
const SIZE := 256
const BURN := 10.0
const IGNITE := 5.0
const FX_SHADER := preload("res://shaders/meadow_fx.gdshader")
class Cell:
	var heat := 0.0
	var fire := 0.0
	var spread := false
	var bare := false
	var scar := 0.0
	var pulse := 0.0
	var position := Vector3.ZERO

var geo: Geography
var cells: Dictionary[Vector2i,Cell] = {}
var heating: Dictionary[Vector2i,bool] = {}
var corner := Vector2i(999999,999999)
var field := Image.create(SIZE,SIZE,false,Image.FORMAT_RGBA8)
var texture := ImageTexture.create_from_image(field)
var batch: MultiMesh
var fx := ShaderMaterial.new()
var cursor := 0
var dirty := false
var refresh := 0.0
var dormant := false
var sleeping := 0.0
var next_change := 0.0
var last_hit := Vector3.ZERO

func bind(parent: Node3D, map: Geography, grass: ShaderMaterial, ground: ShaderMaterial, lite: bool) -> void:
	geo = map
	for mat: ShaderMaterial in [grass,ground]:
		mat.set_shader_parameter("meadow_state",texture)
	batch = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	var card := QuadMesh.new()
	fx.shader = FX_SHADER
	card.material = fx
	batch.mesh = card
	batch.instance_count = 96 if lite else 220
	batch.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.name = "ForestEmbers"
	node.multimesh = batch
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	dirty = true

func on_meadow(p: Vector2) -> bool:
	return geo.forest_weight(p)>=.12 and geo.road_clearance(p)>=4.35 and geo.height(p)>.16

func _cell(key: Vector2i) -> Cell:
	if cells.has(key): return cells[key]
	var p := Vector2(key)+Vector2.ONE*.5
	if not on_meadow(p): return null
	var c := Cell.new()
	c.position = geo.point(p)
	cells[key] = c
	return c

func stop_laser() -> void:
	for k: Vector2i in heating:
		if cells.has(k): cells[k].heat = 0.
	heating.clear()
	dirty = true

func _wake() -> void:
	if sleeping>0.:
		for c: Cell in cells.values(): c.scar=maxf(0.,c.scar-sleeping)
		sleeping=0.
	dormant=false

func beam(a: Vector3, b: Vector3, spark: bool, dt: float) -> void:
	_wake()
	var examined := {}
	var touched: Dictionary[Vector2i,bool] = {}
	var radius := 2.20 if spark else .98
	var r := ceili(radius)
	var length := a.distance_to(b)
	var count := maxi(1,ceili(length/.85))
	var prev := Vector2i(99999,99999)
	for i in range(count,-1,-1):
		var q := a.lerp(b,float(i)/count)
		var p := Vector2(q.x,q.z)
		if geo.forest_weight(p)<.1 or absf(q.y-geo.height(p))>radius+1.: continue
		var center := Vector2i(p.floor())
		if center==prev: continue
		prev = center
		for y in range(-r,r+1):
			for x in range(-r,r+1):
				var key := center+Vector2i(x,y)
				if examined.has(key): continue
				examined[key]=true
				var sample := geo.point(Vector2(key)+Vector2.ONE*.5)+Vector3.UP*.22
				if sample.distance_squared_to(Geometry3D.get_closest_point_to_segment(sample,a,b))>radius*radius: continue
				var c := _cell(key)
				if c==null: continue
				touched[key] = true
				if spark:
					if not c.bare: c.pulse = 1.
					c.bare = true
					c.heat = 0.
					c.fire = 0.
					c.scar = Day.SECONDS
				elif not c.bare and c.scar<=0.:
					c.heat += dt
					if c.heat >= IGNITE-.000002:
						c.fire = BURN
						c.spread = true
	if not spark:
		for k: Vector2i in heating:
			if not touched.has(k) and cells.has(k): cells[k].heat = 0.
		heating = touched
	dirty = true

func gust(a: Vector3,b: Vector3,wide: bool=false) -> void:
	var n := maxi(1,ceili(a.distance_to(b)))
	for i in range(n,-1,-1):
		var q := a.lerp(b,float(i)/n)
		var pos := Vector2(q.x,q.z)
		if geo.forest_weight(pos)<.12 or absf(q.y-geo.height(pos))>1.15: continue
		_wake()
		var key := Vector2i(pos.floor())
		var c := _cell(key)
		if c==null: continue
		c.pulse = 1.0
		last_hit = q
		if wide:
			for side in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				var edge := _cell(key+side)
				if edge: edge.pulse = 1.
		dirty = true

func _emit(p: Vector3,kind: float,strength: float) -> void:
	if cursor>=batch.instance_count: return
	batch.set_instance_transform(cursor,Transform3D(Basis.IDENTITY,p))
	batch.set_instance_custom_data(cursor,Color(kind,strength,fposmod(p.x*.31+p.z*.17,1.),0.))
	cursor += 1

func advance(dt: float, player: Vector3, wind: float) -> void:
	var offset := Vector2i((Vector2(player.x,player.z)/32.).floor())*32-Vector2i(112,112)
	if offset!=corner:
		corner = offset
		RenderingServer.global_shader_parameter_set("meadow_origin",Vector2(corner))
		dirty = true
	var nearby := player+Vector3.UP
	var spread: Array[Vector2i] = []
	var expired: Array[Vector2i] = []
	refresh += dt
	if dormant:
		sleeping += dt
		if not dirty and sleeping<next_change and wind<=.01:
			batch.visible_instance_count = 0
			return
		_wake()
		dt = 0.
	dormant = true
	next_change = Day.SECONDS
	var update := dirty or refresh>=.08
	if cells.is_empty() and not dirty: update=false
	if update:
		field.fill(Color(0,0,0,0))
		refresh = 0.
		dirty = false
	cursor = 0
	for k: Vector2i in cells:
		var c := cells[k]
		if c.fire>0.:
			if c.spread and c.fire-dt<=BURN-2.5:
				c.spread=false
				for side in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
					spread.append(k+side)
			c.fire = maxf(0.,c.fire-dt)
			if c.fire<=0.:
				c.heat = 0.
				c.scar = Day.SECONDS
				dirty = true
		else:
			c.scar = maxf(0.,c.scar-dt)
		c.pulse = maxf(0.,c.pulse-dt*1.8)
		if c.pulse+c.heat+c.fire>0.:
			dormant = false
		elif c.scar>0.:
			var waiting := c.scar-Day.SECONDS*.08
			next_change = minf(next_change,waiting if waiting>.25 else minf(.25,c.scar))
		if c.scar+c.fire+c.heat+c.pulse<=0.:
			expired.append(k)
			continue
		var px := k-corner
		if px.x<0 or px.y<0 or px.x>=SIZE or px.y>=SIZE: continue
		var ash := smoothstep(0.,Day.SECONDS*.08,c.scar)
		if update:
			var heat := smoothstep(0.,.75,c.fire) if c.fire>0. else .46*c.heat/IGNITE
			field.set_pixelv(px,Color(heat,0. if c.bare else ash,ash if c.bare else 0.,c.pulse))
		if nearby.distance_squared_to(c.position)>65.*65.: continue
		if c.fire>0.: _emit(c.position,.0,smoothstep(0.,.75,c.fire))
		elif c.bare and c.pulse>0.: _emit(c.position,.5,c.pulse)
	for k in expired:
		cells.erase(k)
		dirty = true
	for k in spread:
		var neighbour := _cell(k)
		if neighbour and neighbour.scar<=0. and neighbour.fire<=0.:
			dormant = false
			neighbour.fire = BURN
			neighbour.spread = false
			dirty = true
	if wind>.01 and geo.forest_weight(Vector2(player.x,player.z))>.12:
		for i in (12 if batch.instance_count<100 else 25):
			var angle := float(i)*2.39996
			var p := player+Vector3(cos(angle)*6.,1.3+float(i%5)*.64,sin(angle)*6.)
			_emit(p,1.,wind)
	batch.visible_instance_count = cursor
	if update:
		texture.update(field)
		RenderingServer.global_shader_parameter_set("meadow_impact",last_hit)
