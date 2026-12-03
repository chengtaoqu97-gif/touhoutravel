extends MeshInstance3D
const SEGMENTS := 96
const HEIGHT := 250.
const CENTER := Vector2(-45,-410)
var radii := PackedFloat32Array()
var frost := ShaderMaterial.new()
var level := 0.

func setup(geo: RefCounted) -> void:
	if mesh:return
	frost.shader = preload("res://boss/frost.gdshader")
	material_override = frost
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SEGMENTS:
		var axis := Vector2.from_angle(TAU*i/SEGMENTS)
		var r := 2300.
		while r > 120.:
			var p := CENTER+axis*r
			var in_lake := minf((p/Vector2(738,860)).length(),((p-Vector2(-135,-1180))/Vector2(585,735)).length())<=1.
			if in_lake and geo.atlas_height(p) <= .08: break
			r -= 12.
		radii.append(r+26.)
	for i in SEGMENTS:
		for j in 10:
			for corner: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
				var col := i+corner.x
				var v := (j+corner.y)/10.
				var xz := CENTER+Vector2.from_angle(TAU*col/SEGMENTS)*radii[col%SEGMENTS]*cos(v*PI*.5)
				surface.set_uv(Vector2(float(col)/SEGMENTS,v))
				surface.add_vertex(Vector3(xz.x,HEIGHT*sin(v*PI*.5)-2.,xz.y))
	mesh = surface.commit()
	hide()

func advance(dt: float, sealed: bool) -> void:
	level = move_toward(level,1. if sealed else 0.,dt*(1.7 if sealed else .85))
	visible = level>.001
	if visible:
		frost.set_shader_parameter("openness",level)
		frost.set_shader_parameter("breaking",0. if sealed else 1.-level)

func confine(pos: Vector3, dt: float) -> Vector3:
	var rel := Vector2(pos.x,pos.z)-CENTER
	var a := fposmod(rel.angle()/TAU,1.)*SEGMENTS
	var radius := lerpf(radii[floori(a)%SEGMENTS],radii[(floori(a)+1)%SEGMENTS],fposmod(a,1.))
	var n := Vector2(rel.length()/radius,maxf(0.,pos.y+2.)/HEIGHT)
	var length := n.length()
	if length<=.992:return pos
	var corrected := minf(1.,lerpf(length,.992,1.-exp(-dt*7.)))/length
	var safe := CENTER+rel*corrected
	return Vector3(safe.x,(pos.y+2.)*corrected-2. if pos.y>0 else pos.y,safe.y)
