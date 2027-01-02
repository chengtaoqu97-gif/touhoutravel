shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;

global uniform vec3 genso_sun_direction;
global uniform vec3 genso_moon_direction;
global uniform float genso_daylight;
global uniform float genso_dawn;
global uniform float genso_dusk;
global uniform float genso_visual_quality;
#include "res://shaders/hemisphere.gdshaderinc"
#include "res://shaders/character_sss_npr.gdshaderinc"

// Matches MarisaAppearance.Finish. All finishes use anisotropic mip-filtered look-ups.
const int PAINT = 0;
const int HAIR = 1;
const int SKIN = 2;
const int CLOTH = 3;
const int POLISH = 4;
const int BROOM = 5;
const int SKIRT = 6;
const int BRASS = 7;
const int FIGURE = 8;

uniform int finish = 0;
uniform bool under_brim = false;
uniform bool has_paint = true;
uniform bool has_baked_ao = false;
uniform float face_blush : hint_range(0.0, 1.0) = 0.0;
uniform float eye_sparkle : hint_range(-0.5, 1.0) = 0.0;
uniform float close_eye_l : hint_range(0.0, 1.0) = 0.0;
uniform float close_eye_r : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;

varying vec3 paint_world;
varying vec3 strand_axis;
varying float frag_curv;
varying float strand_height;
varying float mat_is_skin;
varying float mat_is_gold;
varying float mat_is_white;
varying float mat_is_leather;
varying float baked_ao;
varying float baked_ridge;

#include "res://shaders/weather_light.gdshaderinc"

#include "res://shaders/ridge_light.gdshaderinc"
#include "res://shaders/sun_trace.gdshaderinc"
varying vec3 shelter;
varying vec2 ridge;
varying float light_budget;
varying vec3 indirect_light;

void vertex() {
	paint_world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	cloud_penumbra = sky_occlusion(paint_world);
	shelter = trace_garden(paint_world,genso_sun_direction);
	ridge = ridge_visibility(paint_world.xz)*(1.-genso_indoor)*(1.-smoothstep(360.,680.,paint_world.y));
	strand_axis = vec3(0., -1., 0.);
	strand_height = 0.;
	baked_ao = has_baked_ao ? clamp(UV2.x, 0.25, 1.0) : 1.0;
	baked_ridge = has_baked_ao ? clamp(UV2.y, 0.0, 1.0) : 0.5;
	if (finish == HAIR) {
		// Comb curved anime hair locks along gravity + slight forward sweep for angel-ring halo.
		vec3 axis = vec3(0., -1., .16);
		vec3 flow = axis - NORMAL * dot(NORMAL, axis);
		strand_axis = mat3(MODELVIEW_MATRIX) * flow * inversesqrt(max(dot(flow, flow), .001));
		strand_height = smoothstep(0.95, 1.54, VERTEX.y);
	} else if (finish == BROOM) {
		strand_height = smoothstep(.41, .72, VERTEX.z);
	}
}

// Fine close-up anime cloth twill, gently fading before pixel aliasing can appear.
float twill(vec2 uv) {
	vec2 weave = vec2(uv.x + uv.y, uv.y - uv.x) * 144.;
	vec2 footprint = fwidth(weave);
	float visible = 1. - smoothstep(.14, .32, max(footprint.x, footprint.y));
	vec2 thread = abs(fract(weave) - .5) * 4. - 1.;
	return dot(thread, vec2(.64, .36)) * visible;
}

void fragment() {
	vec3 pigment = has_paint ? texture(paint, UV).rgb * tint.rgb : tint.rgb;
	float value = dot(pigment, vec3(.25, .60, .15));
	float maxc = max(pigment.r, max(pigment.g, pigment.b));
	float minc = min(pigment.r, min(pigment.g, pigment.b));
	float sat = (maxc - minc) / max(maxc, 0.001);

	vec3 color = pigment;
	float stitch = 0.;
	float rim_strength = .22;
	float rough = .86;
	float ao = baked_ao;
	float ao_soft = smoothstep(0.24, 0.94, ao);

	mat_is_skin = (finish == SKIN) ? 1.0 : 0.0;
	mat_is_gold = (finish == BRASS) ? 1.0 : 0.0;
	mat_is_white = 0.0;
	mat_is_leather = (finish == POLISH) ? 1.0 : 0.0;

	if (finish == HAIR) {
		// Luminous honey-blonde anime hair with warm golden AO between layered locks.
		color = mix(vec3(value), pigment, 0.94) * vec3(1.03, 1.00, 0.95);
		color *= mix(vec3(1.04, 1.00, 0.93), vec3(0.95, 0.89, 0.80), strand_height * 0.65);
		color *= mix(vec3(0.76, 0.56, 0.42), vec3(1.02, 1.00, 0.98), ao_soft);
		rim_strength = .46;
		rough = .38;
	} else if (finish == SKIN) {
		// On closed-eye expressions (blink, wink, happy ^ ^, wince > <), replace the entire painted eye socket
		// (white sclera, dark lash shadow, orange tear duct) & eyeball dish seamlessly with Marisa's exact vertical
		// nose-bridge skin gradient so closed eyes look 100% mainstream anime clean with zero white or shadow bleed.
		float lid_mask = 0.0;
		if (has_baked_ao && (close_eye_l > 0.01 || close_eye_r > 0.01)) {
			// A constant texture axis has singular derivatives with anisotropic sampling.
			vec3 grad_skin = textureLod(paint, vec2(clamp(UV.x, 0.26, 0.395), 0.655), 1.0).rgb * tint.rgb;
			vec3 mid_skin = textureLod(paint, vec2(0.355, 0.655), 1.0).rgb * tint.rgb;
			if (close_eye_l > 0.01) {
				float c_l = smoothstep(0.26, 0.72, close_eye_l);
				float in_ball_l = step(0.86, UV.x) * step(0.80, UV.y);
				float in_sock_l = 1.0 - smoothstep(0.76, 1.08, length((UV - vec2(0.335, 0.532)) / vec2(0.068, 0.080)));
				float ml_ball = in_ball_l * c_l;
				float ml_sock = in_sock_l * c_l;
				pigment = mix(pigment, grad_skin, ml_sock);
				pigment = mix(pigment, mid_skin, ml_ball);
				lid_mask = max(lid_mask, max(ml_ball, ml_sock));
			}
			if (close_eye_r > 0.01) {
				float c_r = smoothstep(0.26, 0.72, close_eye_r);
				float in_ball_r = step(0.86, UV.x) * step(UV.y, 0.22);
				float in_sock_r = 1.0 - smoothstep(0.76, 1.08, length((UV - vec2(0.335, 0.784)) / vec2(0.068, 0.080)));
				float mr_ball = in_ball_r * c_r;
				float mr_sock = in_sock_r * c_r;
				pigment = mix(pigment, grad_skin, mr_sock);
				pigment = mix(pigment, mid_skin, mr_ball);
				lid_mask = max(lid_mask, max(mr_ball, mr_sock));
			}
			ao_soft = mix(ao_soft, 0.96, lid_mask);
		}
		// Porcelain anime face skin: creamy warm ivory-peach with subtle rosy AO under chin & hairline.
		color = pigment * vec3(1.02, 0.995, 0.985);
		color *= mix(vec3(0.90, 0.77, 0.78), vec3(1.0), ao_soft);
		if (face_blush > 0.005 && has_baked_ao) {
			// UV-locked anime bilateral cheek blush right below both eyes (immune to head tilt/skinning!).
			vec2 d_l = (UV - vec2(0.415, 0.538)) / vec2(0.036, 0.068);
			vec2 d_r = (UV - vec2(0.415, 0.768)) / vec2(0.036, 0.068);
			float b_l = exp(-dot(d_l, d_l) * 1.85);
			float b_r = exp(-dot(d_r, d_r) * 1.85);
			float blush_mask = clamp(b_l + b_r, 0.0, 1.0) * face_blush;
			// Delicate anime blush hatches appear gently at strong shy/flustered blush (> 0.45).
			float phase = (UV.y * 195.0 + UV.x * 58.0) * TAU * 0.5;
			float hatch = (1.0 - smoothstep(1.2, 3.0, fwidth(phase))) * smoothstep(0.45, 0.95, face_blush) * clamp(b_l * b_l + b_r * b_r, 0.0, 1.0)
				* smoothstep(0.55, 0.92, sin(phase));
			color = mix(color, color * vec3(1.03, 0.62, 0.60) + vec3(0.10, 0.015, 0.025), blush_mask * 0.56);
			color = mix(color, vec3(0.92, 0.40, 0.42), hatch * 0.34);
		}
		rim_strength = .18;
		rough = .82;
	} else if (finish == PAINT) {
		// Hide tiny lower-iris reflection glints (UV islands C37/C38) whenever that eye is closed.
		if (close_eye_l > 0.35 && UV.x < 0.012 && UV.y > 0.914 && UV.y < 0.943) {
			discard;
		}
		if (close_eye_r > 0.35 && UV.x > 0.971 && UV.x < 0.981 && UV.y > 0.964 && UV.y < 0.992) {
			discard;
		}
		// Crisp glowing anime eyes, lashes & facial expressions: reactive golden iris sparkle!
		float iris_gold = smoothstep(0.26, 0.58, pigment.r) * smoothstep(0.14, 0.42, pigment.g) * smoothstep(0.28, 0.62, sat);
		float spark = clamp(eye_sparkle, -0.45, 1.0);
		color = pigment * vec3(1.03, 1.02, 1.01);
		// Keep the iris gradient under bright noon light without dimming the glints.
		color *= 1.0 - 0.14 * iris_gold * genso_daylight;
		color *= 1.0 + iris_gold * spark * vec3(0.23, 0.19, 0.09);
		rim_strength = .08;
		rough = .22;
	} else if (finish == FIGURE) {
		// Automatic mainstream anime multi-material classification on character body atlas:
		// gold stars/buckles/buttons, porcelain skin, pearl-white apron/lace, leather boots/pouch, deep velvet dress.
		float gold_mask = smoothstep(0.28, 0.52, pigment.r)
			* smoothstep(0.16, 0.34, pigment.g)
			* smoothstep(1.38, 1.85, pigment.r / max(pigment.b, 0.02))
			* smoothstep(1.16, 1.52, pigment.g / max(pigment.b, 0.02))
			* smoothstep(0.32, 0.54, sat);
		float skin_mask = (1.0 - gold_mask)
			* smoothstep(0.34, 0.56, value)
			* smoothstep(1.06, 1.24, pigment.r / max(pigment.b, 0.02))
			* smoothstep(0.10, 0.24, sat)
			* (1.0 - smoothstep(0.42, 0.58, sat));
		float white_mask = (1.0 - gold_mask) * (1.0 - skin_mask)
			* smoothstep(0.46, 0.68, value)
			* (1.0 - smoothstep(0.16, 0.30, sat));
		float dark_cloth = (1.0 - gold_mask) * (1.0 - skin_mask) * (1.0 - white_mask)
			* (1.0 - smoothstep(0.15, 0.36, value));
		float leather_mask = (1.0 - gold_mask) * (1.0 - skin_mask) * (1.0 - white_mask) * (1.0 - dark_cloth)
			* smoothstep(0.14, 0.34, sat);

		mat_is_gold = gold_mask;
		mat_is_skin = skin_mask;
		mat_is_white = white_mask;
		mat_is_leather = leather_mask;

		// Preserve snowy pearl-white apron/lace with sculpted lavender folds, deep velvety plum-indigo dress, luminous porcelain arms/legs, bright gold stars.
		vec3 white_col = pigment * vec3(0.91, 0.91, 0.94) * mix(vec3(0.75, 0.74, 0.85), vec3(0.97, 0.97, 0.99), ao_soft);
		vec3 skin_col = pigment * vec3(0.98, 0.945, 0.925) * mix(vec3(0.84, 0.69, 0.71), vec3(1.0), ao_soft);
		vec3 dark_col = (pigment * vec3(0.96, 0.93, 1.02) + vec3(0.014, 0.012, 0.024)) * mix(vec3(0.70, 0.66, 0.78), vec3(1.0), ao_soft);
		vec3 gold_col = pigment * vec3(1.08, 1.02, 0.90) * mix(vec3(0.78, 0.64, 0.42), vec3(1.04, 1.02, 0.96), ao_soft);
		vec3 leather_col = pigment * vec3(1.02, 0.98, 0.95) * mix(vec3(0.74, 0.64, 0.60), vec3(1.0), ao_soft);

		color = pigment * mix(vec3(0.78, 0.74, 0.82), vec3(1.0), ao_soft);
		color = mix(color, dark_col, dark_cloth);
		color = mix(color, leather_col, leather_mask);
		color = mix(color, white_col, white_mask);
		color = mix(color, skin_col, skin_mask);
		color = mix(color, gold_col, gold_mask);

		if (genso_visual_quality > .79) {
			color *= 1. + twill(UV) * (0.010 * (dark_cloth + white_mask * 0.4));
		}
		rim_strength = mix(0.20, 0.34, dark_cloth) + 0.14 * gold_mask + 0.08 * leather_mask;
		rough = mix(0.78, 0.84, dark_cloth);
		rough = mix(rough, 0.42, leather_mask);
		rough = mix(rough, 0.24, gold_mask);
	} else if (finish == CLOTH || finish == SKIRT) {
		// Witch hat velvet + luminous pearl-satin bow + crisp ivory lace with visible sculpted pleats in noon sun.
		float felt = 1. - smoothstep(.16, .48, value);
		mat_is_white = (1.0 - felt) * (1.0 - smoothstep(0.16, 0.32, sat));
		vec3 pearl_col = pigment * vec3(0.90, 0.90, 0.93) * mix(vec3(0.73, 0.72, 0.84), vec3(0.97, 0.97, 0.99), ao_soft);
		vec3 velvet_col = (pigment * vec3(0.92, 0.90, 1.04) + vec3(0.016, 0.014, 0.032)) * mix(vec3(0.72, 0.70, 0.84), vec3(1.0), ao_soft);
		color = mix(pearl_col, velvet_col, felt);
		if (finish == SKIRT) {
			color *= mix(vec3(.78,.80,.88), vec3(1.), smoothstep(.65,1.,COLOR.r));
			float footprint = max(.001,fwidth(COLOR.g));
			stitch = 1. - smoothstep(.26, 1.18, COLOR.g / footprint);
			float seam = 1. - smoothstep(.02,.053 + footprint*.42,abs(COLOR.g-.29));
			color *= 1. - seam * .24 * (1. - smoothstep(.08,.28,footprint));
			color = mix(color, vec3(.08,.065,.10), stitch);
		}
		if (genso_visual_quality > .79) {
			color *= 1. + twill(UV) * (0.012 * felt);
		}
		rim_strength = mix(0.18, 0.36, felt);
		rough = mix(0.62, 0.84, felt);
	} else if (finish == BRASS) {
		float bevel = smoothstep(.20,.88,abs(dot(NORMAL, VIEW)));
		vec3 base_gold = has_paint ? vec3(.95,.70,.30) : max(pigment, vec3(.58,.38,.12));
		color = mix(base_gold * vec3(.68,.54,.40), base_gold * 1.15, bevel);
		rough = .22;
		rim_strength = .46;
	} else if (finish == POLISH) {
		rough = .34;
		rim_strength = .36;
	} else if (finish == BROOM) {
		rough = mix(.45, .92, strand_height);
		rim_strength = mix(.22, .36, strand_height);
	}

	// Subtle anime ridge lift on hair crests & lace folds for crisp sculptural readability.
	if (has_baked_ao && finish != SKIN && finish != PAINT) {
		color *= 0.97 + 0.06 * smoothstep(0.32, 0.78, baked_ridge);
	}

	ALBEDO = sky_shade(color, cloud_penumbra);
	// Geometric Specular AA: fold normal curvature into roughness so specular highlights never pixel-shimmer.
	vec3 dndx = dFdx(NORMAL);
	vec3 dndy = dFdy(NORMAL);
	float spec_aa = clamp(dot(dndx, dndx) + dot(dndy, dndy), 0.0, 0.32);
	ROUGHNESS = clamp(sqrt(rough * rough + spec_aa * 0.70), 0.16, 0.96);

	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 eye = mat3(INV_VIEW_MATRIX) * VIEW;
	float edge = 1. - clamp(abs(dot(n, eye)), 0., 1.);
	// Stylized mainstream anime two-step crisp silhouette rim light (masked cleanly by AO so crevices stay clean).
	float rim_aa = min(0.14, 0.4 * fwidth(edge));
	float rim_step = smoothstep(0.56 - rim_aa, 0.86 + rim_aa, edge) * smoothstep(0.35, 0.78, ao);
	float solar = smoothstep(-.28, .72, dot(n, genso_sun_direction))
			* (.52 + .48 * max(0., -dot(eye, genso_sun_direction)));
	float lunar = smoothstep(-.28, .72, dot(n, genso_moon_direction))
			* (.52 + .48 * max(0., -dot(eye, genso_moon_direction)));
	vec3 gold_rim = mix(vec3(1.0, .92, .76), vec3(1., .64, .40), max(genso_dusk, genso_dawn * .60));
	vec3 rim = mix(vec3(.48, .64, .92) * lunar, gold_rim * solar, genso_daylight);

	// Use a single sky integral. Avoid paying for both environment ambient
	// and an unshadowed material fill on pale skin and fabric.
	vec3 indirect = hemisphere_fill(n, paint_world, genso_daylight, vec3(1.));
	float brim = (under_brim && (finish == SKIN || finish == PAINT)) ? 1. : 0.;
	float sun_up = smoothstep(.12,.80,genso_sun_direction.y);
	vec3 tint_sky = mix(vec3(.108,.111,.159),vec3(.115,.109,.102),genso_daylight);
	indirect = indirect*.76+tint_sky;
	indirect += vec3(.079,.043,.009)*shelter.z*genso_daylight*(.68-.32*n.y);
	indirect *= shelter.y*(1.-.33*ridge.y)*(.76+.24*ao_soft);
	indirect *= mix(vec3(1.),vec3(.72,.78,.89),cloud_penumbra);
	indirect += vec3(.085,.073,.074)*mat_is_skin;
	if (finish == PAINT) indirect += vec3(.103,.095,.091);
	if (finish == HAIR) {
		float arc = abs(dot(strand_axis, VIEW) - .15);
		indirect += vec3(.078,.063,.036)*(1.-smoothstep(.022,.135,arc))*ao_soft*shelter.x;
	}
	indirect += vec3(.095,.095,.145)*(1.-genso_daylight)+vec3(.13,.10,.095)*genso_indoor;
	float vis = mix(1.,shelter.x,genso_daylight)*(1.-ridge.x*.71);
	light_budget = vis*(1.-brim*.26*sun_up);
	float edge_light = rim_step*rim_strength*.61*(1.-stitch)*vis*(1.-cloud_penumbra*.68);
	frag_curv = char_curvature(NORMAL, VERTEX);
	indirect_light = color*indirect + rim*edge_light;
	EMISSION = indirect_light;

}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	vec3 incident = LIGHT_COLOR * ATTENUATION / PI;
	if (LIGHT_IS_DIRECTIONAL) incident *= light_budget;
	float key = max(LIGHT_COLOR.x, max(LIGHT_COLOR.y, LIGHT_COLOR.z)) / PI;
	float ao_shadow = mix(0.80, 1.0, smoothstep(0.26, 0.86, baked_ao));

	vec3 shade;
	vec3 skin_spec = vec3(0.0);
	if (mat_is_skin > 0.5) {
		// Pre-Integrated RGB Subsurface Scattering (SSS) for porcelain anime skin:
		// curvature-scaled dermal scatter, rosy hemoglobin terminator, backlit translucency & soft living sheen.
		char_skin_sss_brdf(NORMAL, VIEW, LIGHT, frag_curv, baked_ao, ROUGHNESS, shade, skin_spec);
	} else if (finish == HAIR) {
		// Silky blonde anime hair cel ramp: warm golden-apricot terminator, clean honey-caramel shadow.
		float lit = smoothstep(-0.14, 0.18, ndl + 0.05);
		float broad = smoothstep(0.28, 0.68, ndl);
		float terminator = 1.0 - smoothstep(0.015, 0.15, abs(ndl + 0.02));
		shade = mix(vec3(0.46, 0.34, 0.30), vec3(0.88, 0.84, 0.79), lit);
		shade += vec3(0.16, 0.145, 0.12) * broad + vec3(0.22, 0.095, 0.032) * terminator;
		shade *= ao_shadow;
	} else if (finish == PAINT) {
		// Eyes & lashes: gentle even illumination so eyes stay sparkling and clear without harsh creases.
		float lit = smoothstep(-0.45, 0.35, ndl);
		shade = mix(vec3(0.66, 0.62, 0.66), vec3(0.96, 0.95, 0.94), lit);
	} else {
		// Mainstream anime fabric/leather/gold cel + soft wrap ramp (cool lavender shadows on white lace, rich indigo on dark cloth).
		float lit = smoothstep(-0.12, 0.17, ndl + 0.03);
		float broad = smoothstep(0.32, 0.70, ndl);
		float terminator = 1.0 - smoothstep(0.015, 0.135, abs(ndl + 0.01));
		vec3 shadow_col = mix(vec3(0.24, 0.23, 0.34), vec3(0.54, 0.55, 0.69), mat_is_white);
		shadow_col = mix(shadow_col, vec3(0.44, 0.30, 0.20), mat_is_gold);
		vec3 lit_col = mix(vec3(0.85, 0.84, 0.84), vec3(0.91, 0.91, 0.93), mat_is_white);
		shade = mix(shadow_col, lit_col, lit);
		shade += vec3(0.16, 0.155, 0.15) * broad;
		shade += mix(vec3(0.12, 0.055, 0.08), vec3(0.18, 0.11, 0.04), mat_is_gold) * terminator;
		float lambert = clamp(0.75 * ndl + 0.25, 0.0, 1.0);
		shade = mix(shade, mix(shadow_col, vec3(0.95, 0.94, 0.93), lambert), 0.24);
		shade *= ao_shadow;
	}

	// Smooth filmic highlight protection: preserves sculpted white hat bow & rosy cheek detail even in blazing noon sun!
	float pale = smoothstep(0.44, 0.88, dot(ALBEDO, vec3(0.25, 0.60, 0.15)));
	float shoulder = 1.0 / (1.0 + (0.58 + 0.76 * pale) * max(key - 0.28, 0.0));
	if (finish == SKIN && under_brim) {
		shoulder *= 0.72;
	} else if (mat_is_skin > 0.5) {
		shoulder *= 0.82;
	} else if (finish == PAINT) {
		shoulder *= 0.74;
	}
	// Compress the combined estimate with one scale for all RGB channels,
	// preserving the hue of gold braid and warm skin as the sun moves.
	vec3 lighting = incident * shade * shoulder;
	vec3 total = indirect_light + ALBEDO * lighting;
	float peak = max(total.r,max(total.g,total.b));
	float hot = max(0.,peak-.70);
	DIFFUSE_LIGHT += lighting * (1.-hot*hot/((hot+.28)*max(peak,.01)));
	incident *= .58/(1.+hot*2.);

	if (mat_is_skin > 0.5) {
		SPECULAR_LIGHT += incident * skin_spec * shoulder;
	}

	// Stylized anime speculars: silky angel-ring hair halo, metallic gold sparkle, satin sheen, leather gloss, eye glint.
	vec3 h = VIEW + LIGHT;
	h *= inversesqrt(max(dot(h, h), 0.0001));
	float front = smoothstep(-0.08, 0.48, ndl);
	float ndh = max(0.0, dot(NORMAL, h));

	if (finish == HAIR) {
		// Dual-band Kajiya-Kay anime angel-ring highlight ribbon across golden hair locks.
		float tilt = dot(strand_axis, h);
		float aa_soft = 0.025 * ROUGHNESS;
		float ribbon = 1.0 - smoothstep(0.032, 0.115 + aa_soft, abs(tilt - 0.15));
		float core = 1.0 - smoothstep(0.012, 0.048 + aa_soft, abs(tilt - 0.15));
		float echo = (1.0 - smoothstep(0.020, 0.095 + aa_soft, abs(tilt + 0.17))) * genso_visual_quality;
		float ring_mask = smoothstep(0.32, 0.80, baked_ao) * (0.72 + 0.28 * baked_ridge);
		vec3 gloss = (vec3(0.32, 0.25, 0.15) * ribbon + vec3(0.26, 0.22, 0.14) * core + vec3(0.11, 0.085, 0.055) * echo) * ring_mask;
		SPECULAR_LIGHT += incident * gloss * front;
	} else if (finish == PAINT) {
		// Crisp eye cornea specular twinkle on golden irises.
		float glint = smoothstep(0.955, 0.996, ndh);
		SPECULAR_LIGHT += incident * vec3(0.55, 0.50, 0.40) * glint * front;
	} else if (mat_is_gold > 0.25 || finish == BRASS) {
		// Crisp anime metallic-gold specular sparkle (skirt stars, buttons, boot buckles, hat star).
		float spec_exp = mix(0.84, 0.96, 1.0 - ROUGHNESS);
		float peak = smoothstep(spec_exp - 0.10, 0.995, ndh);
		float metal_w = finish == BRASS ? 1.0 : mat_is_gold;
		SPECULAR_LIGHT += incident * vec3(0.92, 0.72, 0.30) * peak * (0.55 + 0.45 * peak) * metal_w * front;
	} else if (mat_is_leather > 0.25 || finish == POLISH || finish == BROOM) {
		// Smooth semi-glossy leather boots/pouch & polished broom shaft.
		float peak = smoothstep(0.80, 0.985, ndh);
		float w = (finish == POLISH || finish == BROOM) ? 1.0 : mat_is_leather;
		SPECULAR_LIGHT += incident * vec3(0.26, 0.21, 0.16) * peak * peak * (1.0 - ROUGHNESS) * w * front;
	}

	if ((finish == CLOTH || finish == SKIRT || finish == FIGURE) && genso_visual_quality > 0.35 && mat_is_skin < 0.5) {
		// Delicate silk/velvet grazing sheen on witch hat velvet, satin bow & dress pleats.
		float sheen = smoothstep(0.52, 0.95, 1.0 - abs(dot(NORMAL, VIEW))) * smoothstep(-0.04, 0.52, ndl);
		vec3 sheen_tint = mix(vec3(0.14, 0.15, 0.24), vec3(0.16, 0.16, 0.20), mat_is_white);
		SPECULAR_LIGHT += incident * sheen_tint * sheen * (0.65 + 0.35 * baked_ao);
	}
}
