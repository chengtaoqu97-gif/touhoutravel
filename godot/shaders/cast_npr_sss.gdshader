shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;

// Unified Anime Cast Shader:
// - Skin surfaces (and auto-detected skin pixels on body atlases) -> Pre-Integrated Skin SSS
// - Hair / Cloth / Metal / Eyes -> Mainstream Anime NPR (cel ramp, Kajiya-Kay hair halo, Fresnel rim)
#include "res://shaders/hemisphere.gdshaderinc"
#include "res://shaders/character_sss_npr.gdshaderinc"

// part_kind:
// 0 = SKIN_SSS, 1 = HAIR_NPR, 2 = CLOTH_NPR, 3 = METAL_NPR, 4 = DETAILS_NPR, 5 = BODY_AUTO
uniform int part_kind = 2;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_albedo_tex = false;
uniform bool use_vertex_color = false;
uniform bool use_alpha_scissor = false;
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.42;
uniform float base_roughness : hint_range(0.15, 0.98) = 0.62;
uniform float rim_scale : hint_range(0.0, 1.5) = 0.52;
uniform vec3 emission_tint : source_color = vec3(0.0);
uniform float emission_strength : hint_range(0.0, 4.0) = 0.0;

global uniform vec3 genso_sun_direction;
global uniform vec3 genso_moon_direction;
global uniform float genso_daylight;
global uniform float genso_dusk;
global uniform float genso_dawn;
global uniform float genso_visual_quality;

varying vec3 world_pos;
varying vec3 strand_axis;
varying float frag_skin_mask;
varying float frag_curv;
varying vec3 frag_indirect;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Hair lock tangent direction in view space for Kajiya-Kay angel-ring sheen.
	vec3 up_axis = normalize(mat3(MODELVIEW_MATRIX) * vec3(0.0, 1.0, 0.0));
	vec3 view_nrm = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	vec3 ortho = up_axis - view_nrm * dot(up_axis, view_nrm);
	strand_axis = length(ortho) > 0.001 ? normalize(ortho) : up_axis;
}

void fragment() {
	vec4 tex = has_albedo_tex ? texture(albedo_tex, UV) : vec4(1.0);
	vec4 base = tex * albedo_tint;
	if (use_vertex_color) {
		base *= COLOR;
	}
	if (use_alpha_scissor && base.a < alpha_scissor) {
		discard;
	}
	vec3 col = base.rgb;

	// Classify skin vs non-skin per pixel so combined body/outfit atlases get true SSS on skin
	// and crisp NPR on garments simultaneously.
	float is_skin = 0.0;
	if (part_kind == 0) {
		is_skin = 1.0;
	} else if (part_kind == 5) {
		is_skin = char_detect_skin_mask(col);
	}
	frag_skin_mask = is_skin;
	frag_curv = char_curvature(NORMAL, VERTEX);

	// Warm porcelain sub-dermal lift on skin; subtle sculptural shading on non-skin.
	float rough = mix(base_roughness, 0.50, is_skin);
	if (part_kind == 1) {
		rough = 0.38;
	} else if (part_kind == 3) {
		rough = 0.28;
	} else if (part_kind == 4) {
		rough = 0.24;
	}

	ALBEDO = col;
	ROUGHNESS = char_spec_aa(NORMAL, rough);
	METALLIC = (part_kind == 3) ? 0.38 : 0.0;

	vec3 wn = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 wv = normalize(mat3(INV_VIEW_MATRIX) * VIEW);

	// Single calibrated sky + indoor hemisphere fill (matches Marisa's ambient energy cleanly).
	vec3 hemi = hemisphere_fill(wn, world_pos, genso_daylight, vec3(1.0));
	vec3 ambient_floor = mix(vec3(0.11, 0.12, 0.17), vec3(0.12, 0.115, 0.11), genso_daylight);
	vec3 indirect = hemi * 0.72 + ambient_floor;
	indirect += vec3(0.095, 0.076, 0.072) * is_skin;
	if (part_kind == 4) {
		indirect += vec3(0.12, 0.11, 0.105);
	}
	indirect += vec3(0.09, 0.095, 0.145) * (1.0 - genso_daylight) + vec3(0.16, 0.115, 0.095) * genso_indoor;

	float rim_w = mix(rim_scale, rim_scale * 0.52, is_skin);
	if (part_kind == 4) {
		rim_w = 0.0;
	}
	vec3 rim = char_npr_rim(wn, wv, genso_sun_direction, genso_moon_direction, genso_daylight, genso_dusk, genso_dawn, genso_indoor, rim_w, 0.85);

	frag_indirect = col * indirect + rim * 0.58 + emission_tint * emission_strength;
	EMISSION = frag_indirect;
}

void light() {
	vec3 incident = LIGHT_COLOR * ATTENUATION / PI;
	float key = max(LIGHT_COLOR.x, max(LIGHT_COLOR.y, LIGHT_COLOR.z)) / PI;

	vec3 diff_sss = vec3(0.0);
	vec3 spec_sss = vec3(0.0);
	vec3 diff_npr = vec3(0.0);
	vec3 spec_npr = vec3(0.0);

	if (frag_skin_mask > 0.01) {
		char_skin_sss_brdf(NORMAL, VIEW, LIGHT, frag_curv, 0.88, ROUGHNESS, diff_sss, spec_sss);
	}
	if (frag_skin_mask < 0.99) {
		int npr_kind = (part_kind == 5 || part_kind == 0) ? 2 : part_kind;
		char_npr_cel_brdf(npr_kind, NORMAL, VIEW, LIGHT, normalize(strand_axis), ALBEDO, ROUGHNESS, 0.88, genso_visual_quality, diff_npr, spec_npr);
	}

	vec3 shade = mix(diff_npr, diff_sss, frag_skin_mask);
	vec3 spec = mix(spec_npr, spec_sss, frag_skin_mask);

	// Hue-preserving highlight shoulder so sunlit faces and white ribbons never clip to flat white.
	float pale = smoothstep(0.45, 0.88, dot(ALBEDO, vec3(0.25, 0.60, 0.15)));
	float shoulder = 1.0 / (1.0 + (0.52 + 0.72 * pale) * max(key - 0.28, 0.0));
	shoulder *= mix(1.0, 0.84, frag_skin_mask);
	if (part_kind == 4) {
		shoulder *= 0.78;
	}
	vec3 lighting = incident * shade * shoulder;
	vec3 total = frag_indirect + ALBEDO * lighting;
	float peak = max(total.r, max(total.g, total.b));
	float hot = max(0.0, peak - 0.74);
	DIFFUSE_LIGHT += lighting * (1.0 - hot * hot / ((hot + 0.30) * max(peak, 0.01)));
	SPECULAR_LIGHT += incident * spec * (0.62 / (1.0 + hot * 1.8));
}
