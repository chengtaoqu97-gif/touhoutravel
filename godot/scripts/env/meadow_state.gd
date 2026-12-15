extends RefCounted
## A gust bends grass for half a second. No heat, fire or terrain writes.
const Geography = preload("res://scripts/env/landscape.gd")
const SIZE := 256
const FX_SHADER := preload("res://shaders/meadow_fx.gdshader")
var geo: Geography
var cells: Dictionary[Vector2i, float] = {}
var corner := Vector2i(999999,999999)
var field := Image.create(SIZE,SIZE,false,Image.FORMAT_RGBA8)
var texture := ImageTexture.create_from_image(field)
var batch: MultiMesh
var fx := ShaderMaterial.new()
var cursor := 0
var dirty := false
var refresh := 0.0
var last_hit := Vector3.ZERO

func bind(parent: Node3D, map: Geography, grass: ShaderMaterial, _ground: ShaderMaterial, lite: bool) -> void:
	geo = map
	grass.set_shader_parameter("meadow_state",texture)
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
	node.name = "ForestLeaves"
	node.multimesh = batch
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	dirty = true

func on_meadow(p: Vector2) -> bool:
	return geo.forest_weight(p)>=.12 and geo.road_clearance(p)>=4.35 and geo.height(p)>.16


func gust(a: Vector3,b: Vector3,wide: bool=false) -> void:
	var n := maxi(1,ceili(a.distance_to(b)))
	for i in range(n,-1,-1):
		var q := a.lerp(b,float(i)/n)
		var pos := Vector2(q.x,q.z)
		if not on_meadow(pos) or absf(q.y-geo.height(pos))>1.15: continue
		var key := Vector2i(pos.floor())
		cells[key] = 1.
		last_hit = q
		if wide:
			for side in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
				cells[key+side] = 1.
		dirty = true

func advance(dt: float, player: Vector3, wind: float) -> void:
	if not cells.is_empty() or dirty:
		var offset := Vector2i((Vector2(player.x,player.z)/32.).floor())*32-Vector2i(112,112)
		if offset!=corner:
			corner = offset
			RenderingServer.global_shader_parameter_set("meadow_origin",Vector2(corner))
			dirty = true
		refresh += dt
		for k: Vector2i in cells.keys():
			cells[k] -= dt*1.8
			if cells[k] <= 0.:
				cells.erase(k)
				dirty = true
		if dirty or refresh >= .08:
			field.fill(Color.TRANSPARENT)
			for k: Vector2i in cells:
				var px := k-corner
				if px.x>=0 and px.y>=0 and px.x<SIZE and px.y<SIZE:
					field.set_pixelv(px,Color(0,0,0,cells[k]))
			texture.update(field)
			RenderingServer.global_shader_parameter_set("meadow_impact",last_hit)
			dirty = false
			refresh = 0.
	cursor = 0
	if wind>.01 and geo.forest_weight(Vector2(player.x,player.z))>.12:
		for i in (12 if batch.instance_count<100 else 25):
			var angle := float(i)*2.39996
			var p := player+Vector3(cos(angle)*6.,1.3+float(i%5)*.64,sin(angle)*6.)
			batch.set_instance_transform(cursor,Transform3D(Basis.IDENTITY,p))
			batch.set_instance_custom_data(cursor,Color(1.,wind,fposmod(p.x*.31+p.z*.17,1.),0.))
			cursor += 1
	batch.visible_instance_count = cursor
