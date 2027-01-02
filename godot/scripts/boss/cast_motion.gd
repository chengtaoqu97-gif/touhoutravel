extends SkeletonModifier3D
## Visual pass after IK / authored animation. Godot restores the source pose
## after skinning, so these offsets never feed back into hitboxes or sockets.
const Spring = preload("res://scripts/player/marisa_dynamics.gd").Spring
const Ink = preload("res://shaders/marisa_ink.gdshader")
const CastShader = preload("res://shaders/cast_npr_sss.gdshader")
enum Role { CIRNO, RUMIA, AYA, MEILING, PATCHOULI }
const TRUNK := ["上半身2", "上半身2", "ribs", "Chest", "Chest"]
const SHOULDERS := [["左肩","右肩"], ["左肩","右肩"], ["shoulder.L","shoulder.R"],
	["ClavicleL","ClavicleR"], ["Sleeve.L","Sleeve.R"]]
const ELBOWS := [["左ひじ","右ひじ"], ["左ひじ","右ひじ"], ["lower_arm.L","lower_arm.R"],
	["ElbowL","ElbowR"], ["Forearm.L","Forearm.R"]]
const PERIOD := [8.4,10.7,9.3,12.1,13.7]
const DETAILS := ["iris","eye","brow","mouth","lash","sclera","teeth","blush","highlight","lining","inner","outline"]

var role: Role
var lead := 0.
var gesture := 0.
var follow := 0.
var beat := 0.
var second := false
var _time := 0.
var _breath := 0.
var _ease := 0.
var _elbows := PackedInt32Array()
var _arms := [Spring.new(),Spring.new()]
var _last_v := Vector3.ZERO
var _soft := Spring.new()
var _cloth := Spring.new()
var _tips := Spring.new()
var _torso: int
var _shoulders := PackedInt32Array()
var _stream := PackedInt32Array()
var _response := PackedVector3Array()
var _inverse: Array[Basis] = []
var _reader: AnimationPlayer

static func line(weight: float, fine: bool = false, src: BaseMaterial3D = null) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Ink
	mat.set_shader_parameter("weight", weight)
	mat.set_shader_parameter("fine_strands", fine)
	if src != null:
		var has_tex := src.albedo_texture != null
		mat.set_shader_parameter("has_paint", has_tex)
		mat.set_shader_parameter("tint", src.albedo_color)
		if has_tex:
			mat.set_shader_parameter("paint", src.albedo_texture)
		mat.set_shader_parameter("tint_mix", 0.84 if has_tex else 0.76)
	return mat

## Build unified Character SSS (part_kind 0 / 5) + Anime NPR (part_kind 1..4) ShaderMaterial
## preserving source albedo texture, tint, alpha scissor, emission, and optional ink outline next_pass.
static func make_cast_material(
	src: BaseMaterial3D, part_kind: int, outline_weight: float = 0.0,
	fine_strands: bool = false, force_scissor: bool = false, ink: Color = Color(0.045, 0.036, 0.056)
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = CastShader
	mat.set_shader_parameter(&"part_kind", part_kind)
	if src != null:
		mat.set_shader_parameter(&"albedo_tint", src.albedo_color)
		if src.albedo_texture != null:
			mat.set_shader_parameter(&"has_albedo_tex", true)
			mat.set_shader_parameter(&"albedo_tex", src.albedo_texture)
		if src.vertex_color_use_as_albedo:
			mat.set_shader_parameter(&"use_vertex_color", true)
		var use_cut := force_scissor or src.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or src.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		mat.set_shader_parameter(&"use_alpha_scissor", use_cut)
		if use_cut:
			mat.set_shader_parameter(&"alpha_scissor", clampf(src.alpha_scissor_threshold if src.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.36, 0.15, 0.75))
		mat.set_shader_parameter(&"base_roughness", clampf(src.roughness, 0.22, 0.94))
		if src.emission_enabled and src.emission_energy_multiplier > 0.001:
			mat.set_shader_parameter(&"emission_tint", src.emission)
			mat.set_shader_parameter(&"emission_strength", src.emission_energy_multiplier)
	if outline_weight > 0.001:
		var pass_mat := line(outline_weight, fine_strands, src)
		pass_mat.set_shader_parameter(&"ink", ink)
		mat.next_pass = pass_mat
	return mat

static func _classify_part(nameplate: String) -> int:
	if "eye" in nameplate or "iris" in nameplate or "brow" in nameplate or "mouth" in nameplate or "lash" in nameplate or "sclera" in nameplate or "teeth" in nameplate or "blush" in nameplate or "highlight" in nameplate:
		return 4 # DETAILS_NPR
	if "hair" in nameplate or "braid" in nameplate or "bang" in nameplate or "ponytail" in nameplate:
		return 1 # HAIR_NPR
	if "face" in nameplate or "skin" in nameplate or "natural" in nameplate or "head" in nameplate:
		return 0 # SKIN_SSS
	if "body" in nameplate or "arm" in nameplate or "leg" in nameplate or "hand" in nameplate:
		return 5 # BODY_AUTO (skin pixels -> SSS, outfit pixels -> NPR)
	if "metal" in nameplate or "matel" in nameplate or "gold" in nameplate or "brass" in nameplate or "buckle" in nameplate or "star" in nameplate or "button" in nameplate or "bell" in nameplate or "pin" in nameplate:
		return 3 # METAL_NPR
	return 2 # CLOTH_NPR

func _outline(model: Node3D) -> void:
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if not mesh.skin or mesh.material_override: continue
		for i in mesh.mesh.get_surface_count():
			var src := mesh.get_active_material(i) as BaseMaterial3D
			if not src or src.next_pass: continue
			# Duplicated authored materials sometimes lose resource_name.
			var source := mesh.mesh.surface_get_material(i)
			var label := source.resource_name if source else src.resource_name
			var nameplate := (str(mesh.name)+" "+label).to_lower()
			if "outline" in nameplate: continue
			var is_detail := DETAILS.any(func(word): return word in nameplate)
			# Preserve soft alpha-blended overlays (e.g. Rumia's Blush/Highlights decals) without opaque clipping.
			if src.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and role != Role.AYA:
				if is_detail:
					continue
			var kind := _classify_part(nameplate)
			var outline_w := 0.0
			var fine := false
			if not is_detail and (src.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED or role == Role.AYA):
				if kind == 1:
					outline_w = 0.70
					fine = true
				elif kind == 0:
					outline_w = 0.58
				else:
					outline_w = 0.78
			var use_scissor := (role == Role.AYA and src.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA) or src.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			var upgraded := make_cast_material(src, kind, outline_w, fine, use_scissor)
			mesh.set_surface_override_material(i, upgraded)

func bind(model: Node3D, rig: Skeleton3D, who: Role, player: AnimationPlayer = null) -> void:
	role = who
	_reader = player
	if role != Role.PATCHOULI:
		_outline(model)
	_torso = rig.find_bone(TRUNK[role])
	for key in SHOULDERS[role]:
		_shoulders.append(rig.find_bone(key))
	for key in ELBOWS[role]:
		_elbows.append(rig.find_bone(key))
	for i in rig.get_bone_count():
		_inverse.append(rig.get_bone_global_rest(i).basis.orthonormalized().transposed())
		var key := String(rig.get_bone_name(i))
		var tip := -1.
		var amount := 1.
		match role:
			Role.CIRNO:
				if key.begins_with("髪_") and not key.ends_with("-03"):
					tip = 1. if key.ends_with("-02") else .26
				elif "Skirt" in key and not "_end" in key:
					tip = .92 if "2_0" in key else .34
					amount = .69
			Role.RUMIA:
				if key.begins_with("fs"):
					tip = .95 if key.begins_with("fs12") else .28
				elif key.begins_with("前髪"):
					tip = .6
					amount = .52
				elif key in ["頭リボンＡ","頭リボンＢ","ネクタイ1"]:
					tip = .96
					amount = 1.45
			Role.AYA:
				if key.begins_with("Dress") and key != "Dress.Center":
					tip = .92 if ".003" in key else (.56 if ".002" in key else .21)
					amount = .43
				elif key.begins_with("hair") or key.begins_with("Ribon"):
					tip = .93 if ".00" in key else .24
					amount = 1.15 if key.begins_with("Ribon") else .67
			Role.MEILING:
				if key.begins_with("Hair") or key.begins_with("Braid") or key.begins_with("Skirt"):
					tip = 1. if key.ends_with("Tip") or key.ends_with("Edge") else .28
					amount = .52 if key.begins_with("Skirt") else 1.
			Role.PATCHOULI:
				if key in ["Headwear","FallingHair","Skirt"]:
					tip = 1. if key == "FallingHair" else .32
					amount = .21 if key == "Skirt" else .56
		if tip >= 0.:
			var at := rig.get_bone_global_rest(i).origin
			_stream.append(i)
			_response.append(Vector3(tip,amount,atan2(at.x,at.z)))
	name = "CastMotion"
	rig.add_child(self)

# Gaze precedes the gesture, then the wrist and cloth settle after it.
# Two differently timed actions alternate with an unhurried neutral hold.
func advance(dt: float, rest: float, local_v: Vector3, breath: float) -> void:
	_ease = lerpf(_ease,rest,1.-exp(-dt*(13. if rest < _ease else 5.)))
	var period: float = PERIOD[role]
	_time = fposmod(_time + dt, period*2.)
	second = _time >= period
	var t := fmod(_time,period) * (.81 if second else 1.)
	lead = smoothstep(.94,1.51,t)*(1.-smoothstep(2.52,3.41,t))*_ease
	gesture = smoothstep(1.22,1.94,t)*(1.-smoothstep(2.78,3.65,t))*_ease
	follow = smoothstep(1.43,2.12,t)*(1.-smoothstep(3.01,3.93,t))*_ease
	beat = sin((t-1.73)*8.8)
	_breath = breath
	var accel := ((local_v-_last_v)/maxf(.001,dt)).limit_length(32.) if dt>0. and dt<.12 else Vector3.ZERO
	_last_v = local_v
	var shift := Vector3(lead-follow, .51*breath - .62*gesture, follow-lead)
	_soft.step(shift*.0025 - accel*.00010,dt,26.,.72)
	var wind := -local_v.limit_length(18.)*.0044 - accel*.00145
	var swish := sin(_time*TAU*3./period)
	wind += Vector3(.024*swish+.071*(lead-follow),.017*breath,.024*gesture)
	_cloth.step(wind,dt,14.,.72)
	_tips.step(_cloth.x,dt,9.3,.59)

func _turn(sk: Skeleton3D, id: int, euler: Vector3) -> void:
	if id < 0: return
	sk.set_bone_pose_rotation(id,(sk.get_bone_pose_rotation(id)*Quaternion.from_euler(_inverse[id]*euler)).normalized())

func _move(sk: Skeleton3D, id: int, shift: Vector3) -> void:
	if id < 0: return
	var p := sk.get_bone_parent(id)
	sk.set_bone_pose_position(id,sk.get_bone_pose_position(id)+(_inverse[p]*shift if p>=0 else shift))

func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if not sk or _torso < 0 or not sk.is_visible_in_tree(): return
	if role == Role.PATCHOULI:
		if not is_instance_valid(_reader) or not _reader.is_playing(): return
		var reading := _reader.current_animation == "read_loop"
		var idle := reading or _reader.current_animation == "idle"
		advance(maxf(0.,delta),1. if idle else 0.,Vector3.ZERO,sin(_time*TAU*7./PERIOD[role]))
		# Read along the page, glance up and refocus. Keep hands on the book.
		var scan := sin(_time*2.37)*.049 if reading else 0.
		_turn(sk,sk.find_bone("Head"),Vector3((.065 if second else -.14)*lead,scan+.17*gesture,.047*follow))
		_turn(sk,sk.find_bone("Neck"),Vector3(.024*_breath,-.055*follow,0.))
		_turn(sk,sk.find_bone("Forearm.R"),Vector3(-.035,.012,.026)*follow)
	# Sample elbow motion relative to the rib cage. Fast changes of
	# direction produce a short, bounded compression at the upper arm.
	var chest := sk.get_bone_global_pose(_torso).origin
	for i in 2:
		var elbow := _elbows[i]
		if elbow < 0: continue
		var at := sk.get_bone_global_pose(elbow).origin - chest
		var spring: Spring = _arms[i]
		var dt := 0. if spring.x == Vector3.ZERO or delta < .001 else delta
		var lag := spring.step(at,dt,36.,.77) - at
		_move(sk,sk.get_bone_parent(elbow),(lag*.065).limit_length(.0025))
	var soft := _soft.x.limit_length(.004)
	_move(sk,_torso,soft)
	_turn(sk,_torso,Vector3(-soft.z*4.,.033*(lead-follow),-soft.x*4.))
	for i in 2:
		var s := 1. if i==0 else -1.
		_move(sk,_shoulders[i],soft*.43+Vector3(.001*s,.0016,.0007)*_breath)
		_turn(sk,_shoulders[i],Vector3(.012*_breath,.014*s*gesture,.019*s*(lead-follow)))
	var phase := _time*TAU*5./float(PERIOD[role])
	for j in _stream.size():
		var profile := _response[j]
		var drag := _cloth.x.lerp(_tips.x,profile.x)
		var ripple := sin(phase+profile.z-1.57*profile.x)*(.009+.015*gesture)*profile.x
		_turn(sk,_stream[j],Vector3(-drag.z+drag.y*.56+ripple,.27*drag.x,drag.x+ripple)*profile.y)
