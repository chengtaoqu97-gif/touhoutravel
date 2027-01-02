extends Node
## One lit surface per authored material and finish, shared across meshes.
const PORTRAIT := preload("res://shaders/marisa_surface.gdshader")
const INK := preload("res://shaders/marisa_ink.gdshader")
# Keep in sync with the shader. Never classify skin or eyes by pixel colour.
enum Finish { PAINT, HAIR, SKIN, CLOTH, POLISH, BROOM, SKIRT, BRASS, FIGURE }

func _ready() -> void:
	paint_model(get_parent())

static func _finish(part: StringName, material_name: String) -> Finish:
	match material_name:
		"Gold Hair":
			# Eyebrows and irises use the same atlas as the locks.
			return Finish.HAIR if part == &"Hair" else Finish.PAINT
		"MarisaHair":
			return Finish.HAIR
		"Face", "Skin", "MarisaHeadSkin":
			return Finish.SKIN
		"MarisaHeadDetails":
			return Finish.PAINT
		"MarisaUpperBody", "MarisaLowerBody", "MarisaAccessories":
			return Finish.FIGURE
		"HatVelvet", "HatLampblack", "HatVioletLining", "HatEdge", "HatIvoryLace", "HatOrchidShadow", "HatPearlSatin":
			return Finish.CLOTH
		"HatOldGold", "StarChampagne", "StarLight":
			return Finish.BRASS
		"Original Cloth":
			if part == &"裙": return Finish.SKIRT
			if part == &"纽扣": return Finish.BRASS
			return Finish.POLISH if part == &"鞋" else Finish.CLOTH
		"Original Broom":
			return Finish.BROOM
	return Finish.PAINT

# Delicate mainstream anime-game contour weights. Eyes, lashes and irises stay
# outline-free so close-ups and blinks remain clean and luminous.
static func _stroke(part: StringName, surface: int, finish: Finish, material_name: String) -> float:
	if finish == Finish.PAINT:
		return 0.
	if finish == Finish.BROOM:
		return .52
	if material_name == "MarisaHeadDetails":
		return 0.
	if part == &"脸" and surface != 0:
		return 0.
	match material_name:
		"HatIvoryLace", "HatOrchidShadow", "HatVioletLining":
			return .46
		"HatPearlSatin":
			return .60
		"HatOldGold", "StarChampagne", "StarLight":
			return .62
	match part:
		&"脸", &"头", &"Head": return .72
		&"Hair", &"Spring_01_braid", &"Spring_02_long_r", &"Spring_03_long_l", &"Spring_04_long_back": return .76
		&"身", &"纽扣", &"束带": return .78
		&"Body", &"Spring_06_bow_tails", &"Spring_07_neck_tails": return .84
		&"帽", &"裙", &"Midnight Hat", &"Spring_05_skirt": return .88
		&"Star pendant": return .62
	return .80

static func _is_new_marisa_part(part: StringName) -> bool:
	return part in [&"Body", &"Head", &"Midnight Hat", &"Star pendant",
		&"Spring_01_braid", &"Spring_02_long_r", &"Spring_03_long_l",
		&"Spring_04_long_back", &"Spring_05_skirt", &"Spring_06_bow_tails",
		&"Spring_07_neck_tails"]

static func paint_model(model: Node) -> void:
	var painted: Dictionary[String, ShaderMaterial] = {}
	var has_new_body := model.find_child("Midnight Hat", true, false) != null
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		if part.mesh == null:
			continue
		var is_new_part := has_new_body and (part.name == &"Hair" or _is_new_marisa_part(part.name))
		for surface in part.mesh.get_surface_count():
			var source := part.get_active_material(surface) as StandardMaterial3D
			if source == null or source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var has_tex := source.albedo_texture != null
			var mat_name := source.resource_name
			if not has_tex and not (mat_name.begins_with("Hat") or mat_name.begins_with("Star")):
				continue
			var finish := _finish(part.name, mat_name)
			var stroke := _stroke(part.name, surface, finish, mat_name)
			var under_brim := part.name in [&"脸", &"头", &"Head"]
			var has_ao: bool = is_new_part and part.mesh is ArrayMesh and (int((part.mesh as ArrayMesh).surface_get_format(surface)) & int(Mesh.ARRAY_FORMAT_TEX_UV2)) != 0
			var key := "%d_%d_%.2f_%d_%d_%d" % [source.get_instance_id(), finish, stroke, int(under_brim), int(is_new_part), int(has_ao)]
			if not painted.has(key):
				var material := ShaderMaterial.new()
				material.shader = PORTRAIT
				material.set_shader_parameter("sun_probes", preload("res://architecture/sun/horizon.res"))
				material.set_shader_parameter("sun_paths", preload("res://sun_paths.png"))
				material.set_shader_parameter("has_paint", has_tex)
				material.set_shader_parameter("has_baked_ao", has_ao)
				material.set_shader_parameter("tint", source.albedo_color)
				if has_tex:
					material.set_shader_parameter("paint", source.albedo_texture)
				material.set_shader_parameter("finish", finish)
				material.set_shader_parameter("under_brim", under_brim)
				if stroke > 0.:
					var line := ShaderMaterial.new()
					line.shader = INK
					line.set_shader_parameter("weight", stroke)
					line.set_shader_parameter("fine_strands", finish == Finish.HAIR)
					line.set_shader_parameter("use_smooth_normal", is_new_part)
					line.set_shader_parameter("has_paint", has_tex)
					line.set_shader_parameter("tint", source.albedo_color)
					if has_tex:
						line.set_shader_parameter("paint", source.albedo_texture)
					line.set_shader_parameter("tint_mix", 0.86 if has_tex else 0.72)
					material.next_pass = line
				painted[key] = material
			part.set_surface_override_material(surface, painted[key])
