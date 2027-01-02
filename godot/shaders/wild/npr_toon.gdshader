shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, specular_disabled;
// Body of a wild fairy: Pre-Integrated Skin SSS (region 0) + Anime NPR hair/cloth/petals (regions 1..12).
#include "res://shaders/wild/npr_common.gdshaderinc"
#include "res://shaders/character_sss_npr.gdshaderinc"
uniform bool lift_mode = false;
varying flat vec4 inst;
varying vec4 paint;
varying vec2 disc;

void vertex() {
	inst = INSTANCE_CUSTOM;
	paint = COLOR;
	disc = UV;
	VERTEX = npr_deform(VERTEX, COLOR, INSTANCE_CUSTOM, TIME, lift_mode);
}

void fragment() {
	if (npr_ign(FRAGCOORD.xy) > inst.z) discard;
	vec3 albedo = npr_albedo(paint.r, inst.x);
	int region = int(round(paint.r * 15.0));
	if (region == 8) {
		// Sunflower disc: interlocking seed spirals, darker towards the middle.
		float radius = length(disc);
		float angle = atan(disc.y, disc.x);
		float seeds = .5 + .5 * sin(angle * 13.0 + radius * 38.0) * sin(-angle * 8.0 + radius * 31.0);
		albedo *= mix(.55, 1.08, smoothstep(.12, .95, radius)) * (.80 + .32 * seeds);
	}
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 e = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 l = npr_key_dir();
	vec3 key = npr_key_color();
	float day = clamp(genso_daylight, 0.0, 1.0);
	vec3 col;
	if (region == 6) {
		// Luminous fairy eye highlights.
		col = vec3(.72 + .38 * npr_exposure());
	} else if (region == 0) {
		// Pre-Integrated Subsurface Scattering for fairy skin (face, cheeks, arms, legs).
		float curv = char_curvature(NORMAL, VERTEX);
		vec3 sss_d;
		vec3 sss_s;
		char_skin_sss_brdf(n, e, l, curv, 0.90, 0.50, sss_d, sss_s);
		vec3 sky_fill = mix(vec3(0.08, 0.09, 0.14), vec3(0.14, 0.13, 0.13), day) * (0.55 + 0.45 * n.y);
		vec3 rim = char_npr_rim(n, e, genso_sun_direction, genso_moon_direction, day, genso_dusk, genso_dawn, 0.0, 0.34, 0.88);
		col = (albedo * (sss_d * key + sky_fill) + sss_s * key * 0.65 + rim * 0.45) * npr_exposure();
	} else if (region == 1) {
		// Silky Anime Hair NPR with Kajiya-Kay angel-ring highlight.
		vec3 ortho = vec3(0.0, 1.0, 0.0) - n * n.y;
		vec3 strand = length(ortho) > 0.001 ? normalize(ortho) : vec3(0.0, 1.0, 0.0);
		vec3 h_d;
		vec3 h_s;
		char_npr_cel_brdf(1, n, e, l, strand, albedo, 0.38, 0.88, 1.0, h_d, h_s);
		vec3 sky_fill = mix(vec3(0.06, 0.07, 0.12), vec3(0.11, 0.12, 0.13), day) * (0.55 + 0.45 * n.y);
		vec3 rim = char_npr_rim(n, e, genso_sun_direction, genso_moon_direction, day, genso_dusk, genso_dawn, 0.0, 0.52, 0.88);
		col = (albedo * (h_d * key + sky_fill) + h_s * key * 0.78 + rim * 0.55) * npr_exposure();
	} else if (region == 5) {
		// Fairy irises: gentle even illumination + crisp sparkle.
		col = npr_shade(albedo, n, e, .15) + albedo * .12;
	} else {
		// Dresses, aprons, ribbons, sunflowers: upgraded multi-band Anime NPR + silk grazing sheen.
		vec3 c_d;
		vec3 c_s;
		int k = (region == 9 || region == 12) ? 2 : 2;
		char_npr_cel_brdf(k, n, e, l, vec3(0.0, 1.0, 0.0), albedo, 0.62, 0.88, 1.0, c_d, c_s);
		vec3 sky_fill = mix(vec3(0.06, 0.07, 0.12), vec3(0.11, 0.12, 0.13), day) * (0.55 + 0.45 * n.y);
		vec3 rim = char_npr_rim(n, e, genso_sun_direction, genso_moon_direction, day, genso_dusk, genso_dawn, 0.0, 0.48, 0.88);
		col = (albedo * (c_d * key + sky_fill) + c_s * key * 0.65 + rim * 0.50) * npr_exposure();
	}
	ALBEDO = mix(col, vec3(1.0, .97, .93), fract(inst.x) * .85);
}
