extends Node3D

const PUBLIC_MODEL := preload("res://boss/rumia/dusk_fairy.glb")
const LOCAL_MODEL := "res://boss/rumia/local/rumia.glb"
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

func _ready() -> void:
	add_child(body)
	var resource := character_model
	if not resource:resource=load(LOCAL_MODEL) as PackedScene if ResourceLoader.exists(LOCAL_MODEL) else PUBLIC_MODEL
	var figure := resource.instantiate() as Node3D
	body.add_child(figure)
	for part in figure.find_children("*","MeshInstance3D",true,false):
		var candidate:=part as MeshInstance3D
		var index:=candidate.find_blend_shape_by_name("LakeSmile")
		if index>=0:
			face=candidate
			smile_index=index
			break
	figure.position.y = -.82
	rig = figure.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	for i in rig.get_bone_count():
		joints[rig.get_bone_name(i)]=i
		local_rest.append(rig.get_bone_rest(i).basis.get_rotation_quaternion())
		world_rest.append(rig.get_bone_global_rest(i).basis.get_rotation_quaternion())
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

func bone(key: String, euler: Vector3) -> void:
	var id := int(joints.get(key,-1))
	if id<0:return
	var rest := world_rest[id]
	var local := local_rest[id]
	rig.set_bone_pose_rotation(id,local*rest.inverse()*Quaternion.from_euler(euler)*rest)

func animate(dt: float, speed: Vector3, accel: Vector3, target: Vector3, prep: float, strike: float, at_lake := false) -> void:
	age+=dt
	smile=lerpf(smile,1. if at_lake else 0.,1.-exp(-dt*5.))
	if face:face.set_blend_shape_value(smile_index,smile)
	var to_player := target-global_position
	if to_player.length_squared()>.01:
		rotation.y=lerp_angle(rotation.y,atan2(to_player.x,to_player.z),1.-exp(-dt*3.1))
	var v := speed*global_basis
	var a := accel*global_basis
	var goal := Vector3(clampf(v.z*.019-v.y*.042,-.34,.32),0.,clampf(-a.x*.026-v.x*.023,-.37,.37))
	var step := minf(.045,dt)
	spring+=(goal-tilt)*63.*step
	spring*=exp(-step*9.)
	tilt+=spring*step
	drag_pose=drag_pose.lerp(tilt,1.-exp(-dt*3.4))
	body.rotation=tilt
	body.position.y=.047*sin(age*2.1)
	cast=lerpf(cast,smoothstep(0.,.58,.7-prep) if prep>0. else 0.,1.-exp(-dt*8.))
	var breath:=sin(age*2.2)
	bone("頭",Vector3(clampf(-atan2(to_player.y,maxf(1.,Vector2(to_player.x,to_player.z).length())),-.23,.23)-cast*.12,.06*sin(age*.81),.105+.032*breath-tilt.z*.32))
	for s: float in [-1.,1.]:
		var side: String="左" if s>0. else "右"
		var lift: float=.37+breath*.055+cast*.51+v.y*.018-smile*.55
		bone(side+"腕",Vector3(.09,-s*(strike*.78+.08*sin(age*1.63)),s*lift))
		bone(side+"ひじ",Vector3(.09,-s*(.16+strike*.32),s*.045))
		bone(side+"手首",Vector3(.10*sin(age*2.+s),s*.12,-s*(.15+.05*breath)))
		bone(side+"人指１",Vector3(.03,0.,s*.095))
		bone(side+"足",Vector3(.13+v.z*.02+s*.07*sin(age*1.8),0.,s*.035))
		bone(side+"ひざ",Vector3(-.19-.10*absf(v.y)*.1-.07*cos(age*1.8+s),0.,0.))
	for key in ["頭リボンＡ","頭リボンＢ","前髪Ａ","前髪Ｃ"]:
		bone(key,Vector3(drag_pose.x*.45,0.,-drag_pose.z*.64+.10*sin(age*2.85)))
	for i in range(0,24,3):
		bone("fs0_"+str(i),Vector3(-drag_pose.x*.43+.035*sin(age*2.3+i),0.,-drag_pose.z*.35))
