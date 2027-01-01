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

# The expression decals, lashes and irises lie over the face. Outlining
# those coplanar layers darkens the eyes and breaks the blink shape.
static func _stroke(part: StringName, surface: int, finish: Finish, material_name: String) -> float:
	if finish == Finish.PAINT:
		return 0.
	if finish == Finish.BROOM:
		return .62
	if material_name == "MarisaHeadDetails":
		return 0.
	if part == &"脸" and surface != 0:
		return 0.
	match part:
		&"脸", &"头", &"Head": return .86
		&"Hair", &"Spring_01_braid", &"Spring_02_long_r", &"Spring_03_long_l", &"Spring_04_long_back": return .84
		&"身", &"纽扣", &"束带": return .92
		&"Body", &"Spring_06_bow_tails", &"Spring_07_neck_tails": return 1.04
		&"帽", &"裙", &"Midnight Hat", &"Spring_05_skirt": return 1.15
		&"Star pendant": return .95
	return 1.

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
		var smooth_outline := has_new_body and (part.name == &"Hair" or _is_new_marisa_part(part.name))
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
			var key := "%d_%d_%.2f_%d_%d" % [source.get_instance_id(), finish, stroke, int(under_brim), int(smooth_outline)]
			if not painted.has(key):
				var material := ShaderMaterial.new()
				material.shader = PORTRAIT
				material.set_shader_parameter("has_paint", has_tex)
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
					line.set_shader_parameter("use_smooth_normal", smooth_outline)
					material.next_pass = line
				painted[key] = material
			part.set_surface_override_material(surface, painted[key])
