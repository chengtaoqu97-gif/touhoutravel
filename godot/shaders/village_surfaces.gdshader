shader_type spatial;
render_mode cull_back, ambient_light_disabled;

#include "res://shaders/hemisphere.gdshaderinc"
#include "res://shaders/rider_contact.gdshaderinc"
#include "res://shaders/weather_light.gdshaderinc"
#include "res://shaders/canopy_raytrace.gdshaderinc"

global uniform float genso_daylight;
global uniform float genso_dusk;
global uniform float genso_night;
global uniform float genso_visual_quality;
global uniform vec3 genso_sun_direction;

uniform sampler2D pigment : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform int finish = 0;
uniform float ground_y = 18.40;
uniform vec2 village_origin = vec2(-2520.0, -900.0);

varying vec3 v_world;
varying vec3 v_world_nrm;
varying vec4 v_color;

vec2 triplanar_uv(vec3 p, vec3 n) {
	vec3 a = abs(n);
	if (a.y >= a.x && a.y >= a.z) {
		return p.xz;
	}
	return (a.x > a.z) ? vec2(p.z, p.y) : vec2(p.x, p.y);
}

// Elevation-aware ray-traced neighbor building & canopy shadow for 3D architecture.
// Starts at t = 4.2 m above the fragment's own height so roofs never self-occlude.
vec2 trace_village_ray(vec2 xz, float y_rel, vec3 sun_dir, float quality) {
	vec4 g0 = canopy_gi_local(xz);
	float sky_ao = mix(g0.y, 1.0, smoothstep(1.5, 9.5, y_rel));
	if (sun_dir.y <= 0.03) {
		return vec2(1.0, sky_ao);
	}
	vec2 horiz = sun_dir.xz;
	float hlen = max(0.06, length(horiz));
	vec2 ray_xz = horiz / hlen;
	float tan_e = sun_dir.y / hlen;
	int steps = (quality > 0.65) ? 6 : 4;
	float max_hit = 0.0;
	float t = 4.4;
	for (int i = 0; i < 6; i++) {
		if (i >= steps) { break; }
		vec2 q = xz + ray_xz * t;
		vec4 p = canopy_gi_local(q);
		float ray_h = max(0.0, y_rel) + t * tan_e + 0.72;
		float cone = 0.45 + t * 0.045;
		float hit = smoothstep(-cone, cone * 0.7, p.x - ray_h) * smoothstep(1.2, 2.8, p.x);
		if (p.z > 0.42) {
			float dapple = 0.5 + 0.35 * sin(q.x * 0.82 + q.y * 0.64) * cos(q.x * 0.55 - q.y * 0.88);
			hit *= mix(0.48, 0.92, dapple);
		}
		max_hit = max(max_hit, hit);
		t += max(2.8 + t * 0.22, (p.w - 1.5) * 0.55);
		if (t > 96.0 || max_hit > 0.94) { break; }
	}
	return vec2(1.0 - 0.84 * clamp(max_hit, 0.0, 1.0), sky_ao);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_color = COLOR;
	cloud_penumbra = sky_occlusion(v_world);
}

void fragment() {
	vec3 wp = v_world;
	vec3 wn = normalize(v_world_nrm);
	float y_local = wp.y - ground_y;
	float eye_dist = distance(wp, CAMERA_POSITION_WORLD);
	float close = 1.0 - smoothstep(28.0, 88.0, eye_dist);
	float night = smoothstep(0.12, 0.88, genso_night + 0.52 * genso_dusk);
	float dusk_warm = max(night, genso_dusk * 0.78);

	vec2 p_uv = triplanar_uv(wp, wn);
	vec3 pat = texture(patina, p_uv * 0.09 + vec2(0.17, 0.31)).rgb;
	vec3 tex = texture(pigment, p_uv * 0.72).rgb;

	vec3 base = v_color.rgb;
	float rough = 0.78;
	float metal = 0.0;
	float height_bump = 0.0;
	vec3 emission_extra = vec3(0.0);
	float spec_kind = 0.25;

	if (finish == 0) {
		// Finish 0: Kawara smoked blue-gray glazed clay roof tiles
		float tile_x = UV.x / 0.28;
		float tile_y = UV.y / 0.27;
		float rib = 0.5 + 0.5 * cos(tile_x * TAU);
		float course = fract(tile_y);
		float lip = 1.0 - smoothstep(0.0, 0.14, course);
		float clay_var = dot(tex, vec3(0.32, 0.48, 0.20));
		base *= (0.86 + 0.30 * clay_var) * mix(0.84, 1.16, rib);
		base *= 1.0 - 0.17 * lip;
		// Kiln glaze sheen & dielectric sky return on sky-facing rounded ribs
		float sky_up = clamp(wn.y, 0.0, 1.0);
		float glaze = sky_up * (0.42 + 0.58 * rib) * (0.72 + 0.28 * pat.b);
		base = mix(base, base * vec3(0.90, 0.98, 1.14) + vec3(0.022, 0.030, 0.044) * glaze, 0.70);
		emission_extra += vec3(0.028, 0.042, 0.068) * glaze * (0.35 + 0.65 * genso_daylight);
		// Subtle weathered moss in older tile valleys
		float lichen = smoothstep(0.62, 0.88, pat.g) * (1.0 - rib) * sky_up;
		base = mix(base, base * vec3(0.74, 0.94, 0.70), lichen * 0.32);
		height_bump = (rib * 0.014 - lip * 0.009 + (clay_var - 0.5) * 0.003) * close;
		rough = clamp(0.42 - 0.16 * glaze + 0.14 * lichen, 0.20, 0.78);
		spec_kind = 0.78;
	} else if (finish == 1) {
		// Finish 1: Aged Keyaki & Hinoki structural timber
		vec2 wood_uv = vec2(p_uv.x * 0.45, p_uv.y * 1.35);
		vec3 grain = texture(pigment, wood_uv).rgb;
		float fiber = dot(grain, vec3(0.35, 0.45, 0.20));
		base *= 0.78 + 0.54 * fiber;
		base *= mix(vec3(0.90, 0.88, 0.86), vec3(1.08, 1.02, 0.96), pat.r);
		float damp = 1.0 - smoothstep(0.02, 0.75, max(0.0, y_local));
		base *= mix(1.0, 0.78, damp);
		height_bump = (fiber - 0.5) * 0.008 * close;
		rough = clamp(0.64 + 0.18 * (1.0 - fiber), 0.42, 0.88);
		spec_kind = 0.38;
	} else if (finish == 2) {
		// Finish 2: White Shikkui lime plaster & Namako-kabe mortar
		float lime = dot(tex, vec3(0.33, 0.44, 0.23));
		base *= 0.88 + 0.22 * lime;
		float rain_wash = smoothstep(0.35, 0.78, pat.g * 0.65 + pat.b * 0.35);
		base *= mix(vec3(0.92, 0.91, 0.89), vec3(1.03, 1.02, 0.99), rain_wash);
		height_bump = (lime - 0.5) * 0.0035 * close;
		rough = 0.86;
		spec_kind = 0.14;
	} else if (finish == 3) {
		// Finish 3: Ishigaki cut granite, flagstones & bridge river piers
		vec3 gran = texture(pigment, p_uv * 0.86).rgb;
		float mineral = dot(gran, vec3(0.30, 0.50, 0.20));
		base *= 0.74 + 0.48 * mineral;
		float flecks = smoothstep(0.62, 0.88, gran.b);
		base += vec3(0.035, 0.038, 0.040) * flecks;
		// Wet river moss near waterline (wp.y < 1.8m on bridge piers & quay)
		float river_wet = 1.0 - smoothstep(0.15, 1.85, wp.y);
		float moss = smoothstep(0.45, 0.78, pat.g) * max(river_wet, (1.0 - smoothstep(0.0, 0.65, max(0.0, y_local))) * 0.45);
		base = mix(base, base * vec3(0.62, 0.84, 0.56), moss * 0.58);
		base *= mix(1.0, 0.68, river_wet * 0.75);
		height_bump = (mineral - 0.5) * 0.011 * close;
		rough = mix(0.82 - 0.16 * flecks, 0.28, river_wet * 0.85);
		spec_kind = mix(0.38, 0.78, river_wet);
	} else if (finish == 4) {
		// Finish 4: Vermilion bridge lacquer, noren shop curtains & nodate parasols
		float weave = 0.5 + 0.5 * sin(UV.x * 38.0) * sin(UV.y * 38.0);
		float lacquer = smoothstep(0.25, 0.65, base.r - base.b);
		base *= mix(0.90 + 0.16 * weave, 0.94 + 0.12 * pat.r, lacquer);
		height_bump = mix((weave - 0.5) * 0.002, (pat.r - 0.5) * 0.002, lacquer) * close;
		rough = mix(0.76, 0.36, lacquer);
		spec_kind = mix(0.22, 0.68, lacquer);
	} else if (finish == 5) {
		// Finish 5: Sculpted Bronze Dragon God Statue, bells & giboshi finials
		float cast_grain = dot(tex, vec3(0.34, 0.46, 0.20));
		float verdigris = smoothstep(0.38, 0.76, pat.g * 0.7 + wn.y * 0.35);
		vec3 patina_col = vec3(0.16, 0.36, 0.30);
		base = mix(base * (0.85 + 0.35 * cast_grain), mix(base, patina_col, 0.52), verdigris * 0.55);
		metal = mix(0.82, 0.42, verdigris * 0.6);
		rough = mix(0.26, 0.54, verdigris * 0.65);
		height_bump = (cast_grain - 0.5) * 0.004 * close;
		spec_kind = 0.95;
	} else if (finish == 6) {
		// Finish 6: Shoji paper / Stained glass (v_color.a > 0.5) OR Canal / Paddy clear water (v_color.a <= 0.5)
		if (v_color.a > 0.5) {
			float gx = abs(fract(UV.x * 2.8) - 0.5);
			float gy = abs(fract(UV.y * 2.6) - 0.5);
			float mullion = 1.0 - smoothstep(0.42, 0.47, max(gx, gy));
			vec3 frame_col = vec3(0.10, 0.065, 0.045);
			vec3 pane_col = base * (0.92 + 0.14 * pat.r);
			base = mix(frame_col, pane_col, mullion);
			float warm_glow = (0.10 + 1.45 * dusk_warm) * mullion;
			vec3 lamp_tint = mix(vec3(1.0, 0.64, 0.24), base * vec3(1.35, 0.85, 0.45), 0.45);
			emission_extra += lamp_tint * warm_glow;
			rough = mix(0.75, 0.38, mullion);
			spec_kind = 0.55;
		} else {
			// Clear flowing roadside canal, chozuya basin & rice paddy water
			float rip1 = sin(wp.x * 5.2 + wp.z * 3.8 - TIME * 2.4);
			float rip2 = cos(wp.x * 3.4 - wp.z * 6.1 + TIME * 1.9);
			height_bump = (rip1 + rip2) * 0.0022;
			vec3 view_w = normalize(CAMERA_POSITION_WORLD - wp);
			float fres = 0.06 + 0.94 * pow(1.0 - clamp(dot(wn, view_w), 0.0, 1.0), 4.0);
			vec3 sky_refl = mix(vec3(0.08, 0.18, 0.26), vec3(0.32, 0.54, 0.78), genso_daylight);
			sky_refl = mix(sky_refl, vec3(0.68, 0.38, 0.22), genso_dusk * 0.7);
			base = mix(base * 0.65, sky_refl, clamp(fres * 0.78, 0.12, 0.85));
			emission_extra += sky_refl * (0.14 + 0.24 * fres);
			rough = 0.12;
			spec_kind = 0.90;
		}
	} else {
		// Finish 7: Glowing Chochin Paper Lanterns, Dragon Orb & Night Sparrow Grill
		float hoop = 0.86 + 0.14 * sin(wp.y * 44.0);
		base *= hoop;
		float glow_power = 0.52 + 2.15 * dusk_warm;
		emission_extra += base * vec3(1.45, 0.82, 0.38) * glow_power * hoop;
		rough = 0.48;
		spec_kind = 0.25;
	}

	// Screen-space micro-relief normal perturbation
	if (genso_visual_quality > 0.38 && abs(height_bump) > 1e-6 && eye_dist < 85.0) {
		vec3 dx = dFdx(VERTEX);
		vec3 dy = dFdy(VERTEX);
		vec3 right = cross(dy, NORMAL);
		vec3 up = cross(NORMAL, dx);
		float det = dot(dx, right);
		vec3 slope = (right * dFdx(height_bump) + up * dFdy(height_bump)) * sign(det) / max(abs(det), 1e-8);
		NORMAL = normalize(NORMAL - slope / (1.0 + length(slope) * 1.4));
		wn = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	}

	// Ray-traced neighbor shadow & RTAO from 2048x2048 canopy_probes.png
	vec2 rt = trace_village_ray(wp.xz, y_local, normalize(genso_sun_direction), genso_visual_quality);
	float rt_shadow = rt.x;
	float rt_ao = rt.y;

	// Warm street-level lantern bounce at dusk & night onto nearby timber, walls, eaves & flagstones
	if (dusk_warm > 0.01 && finish != 7) {
		float street_h = 1.0 - smoothstep(0.2, 5.2, abs(y_local - 2.2));
		float izakaya_boost = 1.0 + 0.85 * (1.0 - smoothstep(8.0, 26.0, length(wp.xz - (village_origin + vec2(140.0, -92.0)))));
		emission_extra += base * vec3(0.42, 0.20, 0.07) * dusk_warm * street_h * izakaya_boost * 0.48;
	}

	base = sky_shade(max(base, vec3(0.004)), cloud_penumbra);
	base *= 1.0 - rider_contact(wp) * smoothstep(0.45, 0.88, wn.y);

	ALBEDO = base;
	ROUGHNESS = rough;
	METALLIC = metal;

	vec3 gi = hemisphere_fill(wn, wp, genso_daylight, base + vec3(0.032)) * mix(0.46, 1.0, rt_ao);
	if (finish <= 4) {
		gi += (base + vec3(0.038)) * vec3(0.075, 0.088, 0.112) * (0.38 + 0.62 * genso_daylight) * mix(0.5, 1.0, rt_ao);
	}
	// Bring shaded timber in the gate market up to the canal quarter's ambient level.
	float arcade = 1.0 - smoothstep(15.0, 28.0, abs(wp.x - village_origin.x));
	arcade *= 1.0 - smoothstep(20.0, 28.0, abs(wp.z - village_origin.y - 77.0));
	gi += arcade * (base + vec3(.064, .044, .03)) * (.14 + .29 * genso_daylight);
	// The old perimeter uses much darker vertex colours than the canal.
	// Retain diffuse sky return under the tiled eaves and along plaster walls.
	vec3 reflected=mix(vec3(.095,.112,.178),vec3(.203,.239,.286),genso_daylight);
	float clearance=.51+.49*smoothstep(.05,1.63,y_local);
	gi+=reflected*clearance*(.74+.26*rt_ao)*(sqrt(base)+vec3(.081));
	EMISSION = gi + emission_extra;

	// Pass ray-traced shadow, RTAO & specular class safely via BACKLIGHT (#version 300 es compliant!)
	BACKLIGHT = vec3(rt_shadow, rt_ao, spec_kind);
}

void light() {
	float rt_shadow = LIGHT_IS_DIRECTIONAL ? BACKLIGHT.x : 1.0;
	float rt_ao = BACKLIGHT.y;
	float spec_kind = BACKLIGHT.z;

	float atten = ATTENUATION * rt_shadow;
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float toon = 0.72 * smoothstep(0.02, 0.48, ndl) + 0.28 * smoothstep(0.56, 0.92, ndl);
	float diff = mix(ndl, toon, 0.26);

	DIFFUSE_LIGHT += (LIGHT_COLOR / PI) * atten * diff;

	// Cool skylight shadow fill in cast shadows so carved details stay legible without bleaching
	if (LIGHT_IS_DIRECTIONAL && (1.0 - atten) > 0.01) {
		DIFFUSE_LIGHT += (1.0 - atten) * rt_ao * vec3(0.052, 0.098, 0.185) * (0.38 + 0.62 * genso_daylight) * 0.36;
	}

	// Energy-normalized GGX-style specular (LIGHT_COLOR / PI)
	if (ndl > 0.001 && spec_kind > 0.18) {
		float gloss = clamp(1.0 - ROUGHNESS, 0.04, 0.96);
		vec3 hv = normalize(VIEW + LIGHT);
		float ndh = max(dot(NORMAL, hv), 0.0);
		float vdh = max(dot(hv, VIEW), 0.0);
		float fresnel = 0.04 + 0.96 * pow(1.0 - vdh, 5.0);
		float power = mix(10.0, 120.0, gloss * gloss);
		float spec = pow(ndh, power) * (power * 0.035 + 0.18) * ndl * gloss;
		vec3 spec_tint = (spec_kind > 0.92)
			? mix(vec3(1.0, 0.80, 0.44), ALBEDO * 1.6, 0.45) * 1.35
			: mix(vec3(0.55, 0.62, 0.72), vec3(1.0, 0.97, 0.92), fresnel) * (0.32 + 0.68 * fresnel);
		SPECULAR_LIGHT += (LIGHT_COLOR / PI) * atten * spec * spec_tint;
	}
}
