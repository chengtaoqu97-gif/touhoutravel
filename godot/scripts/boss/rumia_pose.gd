extends Node3D

const PUBLIC_MODEL := preload("res://boss/rumia/dusk_fairy.glb")
const LOCAL_MODEL := "res://boss/rumia/local/rumia.glb"
const PMX := preload("res://scripts/boss/rumia_pmx.gd")
var figure: Node3D
var blink_index := -1
var focus_index := -1
var voice_index := -1
signal model_changed

var using_pmx := false
@export var character_model: PackedScene
var rig: Skeleton3D
var joints: Dictionary = {}
var local_rest: Array[Quaternion] = []
var world_rest: Array[Quaternion] = []
var face: MeshInstance3D
var smile_index := -1
var smile := 0.
var body := Node3D.new()
var tilt := Vector3.ZERO
var spring := Vector3.ZERO
var drag_pose := Vector3.ZERO
var age := 0.
var cast := 0.
var thrust := 0.
var casting_side := 0.
var talk := 0.
var lakeside := 0.
var focus := 0.

func _ready() -> void:
	add_child(body)
	var saved:=FileAccess.get_file_as_bytes(PMX.CACHE) if FileAccess.file_exists(PMX.CACHE) else PackedByteArray()
	var imported:=PMX.new().build(saved)
	if imported:
		using_pmx=true
		set_figure(imported)
	else:
		var resource := character_model
		if not resource:resource=load(LOCAL_MODEL) as PackedScene if ResourceLoader.exists(LOCAL_MODEL) else PUBLIC_MODEL
		set_figure(resource.instantiate() as Node3D)
	var dust := CPUParticles3D.new()
	dust.amount=11
	dust.lifetime=1.9
	dust.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius=.8
	dust.gravity=Vector3(0,.23,0)
	dust.scale_amount_min=.12
	dust.scale_amount_max=.29
	var quad := QuadMesh.new()
	quad.material=preload("res://boss/rumia/aura.tres")
	dust.mesh=quad
	add_child(dust)

func import_pmx(data: PackedByteArray) -> String:
	var model:=PMX.new().build(data)
	if not model:return "请选择「ゼケさん風ルーミア改_柔軟剤_」原始 PMX 文件。"
	set_figure(model)
	using_pmx=true
	var file:=FileAccess.open(PMX.CACHE+".tmp", FileAccess.WRITE)
	if file:
		file.store_buffer(data)
		file.close()
		if DirAccess.rename_absolute(PMX.CACHE+".tmp",PMX.CACHE)==OK:
			return "已换成你导入的露米娅，下次进入会自动使用。"
	return "本次已换成原模型，未能保存到本机。"

func import_atlas(key: String, bytes: PackedByteArray) -> String:
	if key not in PMX.ATLAS.values() or bytes.size()>8388608 or bytes.size()<32:return "请选择原素材的 PNG 或 JPG 贴图。"
	var img:=Image.new()
	var err:=img.load_png_from_buffer(bytes) if bytes[0]==137 else img.load_jpg_from_buffer(bytes)
	if err!=OK or img.is_empty():return "无法读取贴图，请选择 PNG 或 JPG。"
	if maxi(img.get_width(),img.get_height())>2048:
		var scale:=2048./maxi(img.get_width(),img.get_height())
		img.resize(maxi(1,roundi(img.get_width()*scale)),maxi(1,roundi(img.get_height()*scale)),Image.INTERPOLATE_LANCZOS)
	if img.save_png("user://rumia-"+key+".png")!=OK:return "贴图未保存，请检查可用空间。"
	if using_pmx and face:
		img.generate_mipmaps()
		var tex:=ImageTexture.create_from_image(img)
		for i in face.mesh.get_surface_count():
			var mat:=face.mesh.surface_get_material(i) as StandardMaterial3D
			if mat and mat.resource_name==key:
				mat.albedo_texture=tex
				mat.vertex_color_use_as_albedo=false
				mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				mat.alpha_scissor_threshold=.32
	return "已保存原素材贴图。"

func set_figure(model: Node3D) -> void:
	if figure:
		body.remove_child(figure)
		figure.queue_free()
	face=null
	smile_index=-1
	blink_index=-1
	focus_index=-1
	voice_index=-1
	joints.clear()
	local_rest.clear()
	world_rest.clear()
	figure=model
	body.add_child(figure)
	for part in figure.find_children("*","MeshInstance3D",true,false):
		var candidate:=part as MeshInstance3D
		var index:=candidate.find_blend_shape_by_name("LakeSmile")
		if index>=0:
			face=candidate
			smile_index=index
			blink_index=candidate.find_blend_shape_by_name("Blink")
			focus_index=candidate.find_blend_shape_by_name("Focus")
			voice_index=candidate.find_blend_shape_by_name("Voice")
			break
	figure.position.y = -.82
	rig = figure.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	for i in rig.get_bone_count():
		joints[rig.get_bone_name(i)]=i
		local_rest.append(rig.get_bone_rest(i).basis.get_rotation_quaternion())
		world_rest.append(rig.get_bone_global_rest(i).basis.get_rotation_quaternion())
	model_changed.emit()

func bone(key: String, euler: Vector3) -> void:
	var id := int(joints.get(key,-1))
	if id<0:return
	var rest := world_rest[id]
	var local := local_rest[id]
	rig.set_bone_pose_rotation(id,local*rest.inverse()*Quaternion.from_euler(euler)*rest)

# Aim the upper arm and then the forearm in model space using each rig's
# actual rest directions. The forearm follows the posed shoulder and elbow.
func aim_limb(joint_name: String, next_name: String, direction: Vector3) -> void:
	var joint := int(joints.get(joint_name,-1))
	var next_joint := int(joints.get(next_name,-1))
	if joint<0 or next_joint<0 or rig.get_bone_parent(next_joint)!=joint:
		return
	var parent := rig.get_bone_parent(joint)
	if parent<0:return
	var parent_rotation := rig.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	var rest_rotation := local_rest[joint]
	var outgoing := rest_rotation*rig.get_bone_rest(next_joint).origin.normalized()
	var desired := parent_rotation.inverse()*direction.normalized()
	rig.set_bone_pose_rotation(joint,Quaternion(outgoing,desired)*rest_rotation)

func animate(dt: float, speed: Vector3, accel: Vector3, look_at_point: Vector3,
		charge: float, release: float, attack_side: float, at_lake: bool, speaking: bool) -> void:
	age+=dt
	lakeside=lerpf(lakeside,float(at_lake),1.-exp(-dt*5.))
	talk=lerpf(talk,float(speaking),1.-exp(-dt*9.))
	cast=lerpf(cast,charge,1.-exp(-dt*9.))
	thrust=lerpf(thrust,release,1.-exp(-dt*16.))
	casting_side=lerpf(casting_side,attack_side,1.-exp(-dt*12.))
	focus=lerpf(focus,maxf(cast,.7*thrust),1.-exp(-dt*8.))
	expression()
	var look := look_at_point-global_position
	var turn := 0.
	if look.length_squared()>.001:
		var yaw:=atan2(look.x,look.z)
		turn=angle_difference(rotation.y,yaw)
		rotation.y=lerp_angle(rotation.y,yaw,1.-exp(-dt*4.))
	var local_speed := speed*global_basis
	var local_accel := accel*global_basis
	var pitch := clampf(local_speed.z*.037-local_speed.y*.064,-.31,.40)
	var bank := clampf(turn*-1.22-local_accel.x*.022-local_speed.x*.016,-.37,.37)
	var goal := Vector3((pitch+.10*thrust-.13*cast)*(1.-lakeside),0.,bank*(1.-lakeside))
	var ticks:=maxi(1,ceili(dt/.01667))
	var step:=dt/ticks
	for i in ticks:
		spring+=(goal-tilt)*78.*step
		spring*=exp(-step*11.)
		tilt+=spring*step
	drag_pose=drag_pose.lerp(tilt,1.-exp(-dt*3.4))
	body.rotation=tilt
	body.position.y=lerpf(.043,.024,lakeside)*sin(age*2.1)+.045*cast
	var breath:=sin(age*2.2)
	var nod:=clampf(-atan2(look.y,maxf(.65,Vector2(look.x,look.z).length())),-.26,.26)
	bone("上半身",Vector3(.028*breath+.09*thrust-.10*cast,.17*thrust*casting_side,tilt.z*-.21))
	bone("頭",Vector3(nod*.62-tilt.x*.45-.14*cast+.035*talk*sin(age*8.8),
		.05*sin(age*.81)+clampf(turn*.32,-.25,.25),.09+.032*breath-tilt.z*.38))
	for sign: float in [-1.,1.]:
		var side: String="左" if sign>0. else "右"
		var push:=thrust*(.67+.33*sign*casting_side)
		var sway:=.085*sin(age*2.75+sign*.8)
		var lift:=clampf(local_speed.y*.039,-.18,.18)
		var upper:=Vector3(sign*.82,-.46+sway+lift,-.17).lerp(Vector3(sign*.26,-.94,.11),lakeside)
		var lower:=Vector3(sign*.75,-.36+sway+lift,-.34).lerp(Vector3(sign*.10,-.90,.39),lakeside)
		upper=upper.lerp(Vector3(sign*.77,.12,-.43),cast).lerp(Vector3(sign*.29,-.05,.96),push)
		lower=lower.lerp(Vector3(sign*.22,.70,.58),cast).lerp(Vector3(-sign*.12,.03,1.),push)
		bone(side+"肩",Vector3(-cast*.055,0.,sign*(cast*.082+push*.054)))
		aim_limb(side+"腕",side+"ひじ",upper)
		aim_limb(side+"ひじ",side+"手首",lower)
		bone(side+"手首",Vector3(.08*sin(age*3.+sign),sign*(.07+.10*cast),-sign*(.16+.07*breath+.18*push)))
		bone(side+"人指１",Vector3(.04,0.,sign*(.17-.14*push)))
		bone(side+"中指１",Vector3(.04,0.,sign*(.22-.15*push)))
		var tuck:=lerpf(.19,.014,lakeside)+sign*.11*sin(age*2.05)+.15*cast
		bone(side+"足",Vector3(tuck+local_speed.z*.024,0.,sign*(.026+.041*thrust)))
		bone(side+"ひざ",Vector3(-tuck*.94-.10*(1.-lakeside),0.,0.))
		bone(side+"足首",Vector3(tuck*.43,0.,0.))
	for key: String in ["頭リボン元","頭リボンＡ","頭リボンＢ","前髪Ａ","前髪Ｂ","前髪Ｃ","前髪Ｄ","前髪Ｅ"]:
		bone(key,Vector3(drag_pose.x*.46+.05*sin(age*3.2),.09*thrust*casting_side,-drag_pose.z*.61+.066*sin(age*3.76)))
	for row: int in [0,6,12]:
		for sector in range(0,24,3):
			var wave:=sin(age*3.0+sector*.37-row*.15)*(.021+.003*row)*(.45+.55*(1.-lakeside))
			bone("fs%d_%d" % [row,sector],Vector3(-drag_pose.x*.21+wave,.014*sin(age*2.3+sector),-drag_pose.z*.18))

func expression() -> void:
	if not face:
		return
	smile=clampf(.16+.70*lakeside+.14*talk-.37*focus,0.,1.)
	face.set_blend_shape_value(smile_index,smile)
	if blink_index>=0:
		var eyelid:=maxf(0.,1.-absf(fposmod(age+2.7,4.65)-.093)/.093)
		face.set_blend_shape_value(blink_index,smoothstep(0.,1.,eyelid)*(1.-.25*smile))
	if focus_index>=0:face.set_blend_shape_value(focus_index,.74*focus)
	if voice_index>=0:face.set_blend_shape_value(voice_index,talk*(.17+.16*absf(sin(age*13.))))
