extends Control
## Dawn light, windborne petals and three small groups of mountain swallows.
const SKY := preload("res://shaders/touhou-title-sunrise.gdshader")
var _sky := ShaderMaterial.new()
var _time := 0.
var _span := Vector2.ONE
var _corner := Vector2.ZERO
var air := Control.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var plate := TextureRect.new()
	plate.texture = load("res://ui/dawn.png")
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky.shader = SKY
	plate.material = _sky
	add_child(plate)
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(air)
	air.mouse_filter = Control.MOUSE_FILTER_IGNORE
	air.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	air.draw.connect(_draw_air)
	resized.connect(_sync_viewport)
	_sync_viewport()

func _sync_viewport() -> void:
	var ratio := maxf(size.x,1.)/maxf(size.y,1.) / 2.20
	_span = Vector2(minf(ratio,1.),minf(1./ratio,1.))
	_corner = (Vector2.ONE-_span)*Vector2(.72,.38)
	_sky.set_shader_parameter("span",_span)
	_sky.set_shader_parameter("corner",_corner)
	air.queue_redraw()

func set_reduced_motion(enabled: bool) -> void:
	set_process(not enabled)
	_sky.set_shader_parameter("motion",0. if enabled else 1.)
	air.queue_redraw()

func _process(dt: float) -> void:
	_time += minf(dt,.08)
	air.queue_redraw()

func _draw_air() -> void:
	var t := _time
	var k := size.y / 600.
	for flock in 3:
		var p := fposmod(t*.034+flock*.34+.08,1.)
		var centre := Vector2(.41+.5*p,.27+sin(p*6.28+flock)*.044)
		var opacity := sin(PI*p)*.85
		for j in 5:
			var origin := (centre-_corner)/_span*size
			origin += Vector2(-13*j,(-1 if j%2 else 1)*j*5.+sin(t*1.8+j)*3.)*k
			var flap := 3.*sin(t*5.7-j*.32)+1.3
			var w := k*(.95-.09*j)
			var bird := PackedVector2Array([Vector2(-9,-flap),Vector2(-4,-flap*.9-1.5),Vector2(0,-.7),Vector2(5,-flap-.8),Vector2(10,-flap*.8)])
			air.draw_set_transform(origin, -.13, Vector2.ONE*w)
			air.draw_polyline(bird,Color(.10,.17,.23,opacity),1.45,true)
	air.draw_set_transform(Vector2.ZERO)
	for i in 36:
		var depth := .45+fposmod(i*.618,1.)
		var y := fposmod(i*.367+t*.060*depth,1.12)-.05
		var x := fposmod(.13+i*.75+.22*sin(i*.48)-.36*y+.045*cos(t*1.25*depth+i),1.13)
		var pos := Vector2(x,y)*size
		var alpha := smoothstep(.26,.54,x)*(.5+.5*smoothstep(.48,.8,y))
		if i % 3 == 1:
			air.draw_set_transform(pos,t*depth+i,Vector2(1.,.25+absf(sin(t*2.+i))*.7)*depth*k)
			air.draw_colored_polygon(PackedVector2Array([Vector2(-6,0),Vector2(-2,-2.6),Vector2(4,-2.8),Vector2(3.2,-.7),Vector2(6,-1.),Vector2(3,1.8),Vector2(-1,2.2)]),Color(1.,.74,.78,alpha))
			air.draw_set_transform(Vector2.ZERO)
		else:
			pos.y = size.y*(1.-y*.55)
			alpha *= .56+.44*sin(t*2.2+i)
			air.draw_circle(pos,5.*k*depth,Color(1.,.76,.34,alpha*.16),true,-1.,true)
			air.draw_circle(pos,1.75*k*depth,Color(1.,.93,.64,alpha),true,-1.,true)
