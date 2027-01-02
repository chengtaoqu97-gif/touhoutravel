shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://shaders/meadow_pigment.gdshaderinc"
#include "res://shaders/combat/spark_field.gdshaderinc"
#include "res://shaders/woodland_wind.gdshaderinc"
#include "res://shaders/meadow_state.gdshaderinc"
#include "res://shaders/hemisphere.gdshaderinc"
#include "res://shaders/pbr_common.gdshaderinc"
global uniform vec3 meadow_impact;
global uniform float genso_visual_quality;
global uniform float genso_daylight;
uniform vec2 fade_distance = vec2(40., 56.);
varying flat vec3 root_pigment;
varying flat float seed;
varying flat float wind_bank;
varying flat float spell_glow;

#include "res://shaders/weather_light.gdshaderinc"
#include "res://shaders/canopy_raytrace.gdshaderinc"
global uniform vec3 genso_sun_direction;
varying flat vec3 grass_rt;
varying flat vec3 meadow_fill;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	cloud_penumbra=sky_occlusion(root);
	seed = INSTANCE_CUSTOM.r;
	root_pigment = meadow_pigment(INSTANCE_CUSTOM.b, INSTANCE_CUSTOM.a);
	float distance_to_view = distance(root, CAMERA_POSITION_WORLD);
	float fade = 1.0 - smoothstep(fade_distance.x, fade_distance.y, distance_to_view);
	wind_bank=.5;
	spell_glow=0.;
	grass_rt = vec3(1.0, 1.0, 0.0);
	meadow_fill = vec3(0.);
	if (fade < .001) {
		// Collapsed blades do not rasterize; skip wind and impact work.
		VERTEX=vec3(0.);
	} else {
		meadow_fill=hemisphere_fill(vec3(0.,1.,0.),root,genso_daylight,vec3(1.));
		if (genso_visual_quality > 0.05) {
			vec3 rt = trace_canopy_ray(root.xz, genso_sun_direction, 0.35, 0.5);
			grass_rt = vec3(rt.x, rt.z, rt.y);
		}
		vec3 wind=summer_breeze(root,TIME);
		wind_bank=wind.z;
		float flicker=0.;
		if (genso_visual_quality>.36 && distance_to_view<31.) {
			flicker=sin(TIME*3.4-dot(root.xz,vec2(.49,-.29))+seed*2.);
		}
		vec4 wake=broom_wind(root);
		vec2 flex=wind.xy*.094 + vec2(.008,.014)*flicker + wake.xz*.64;
		float lay=wind.z*.12+wake.w*.71;
		vec4 state=meadow_sample(root.xz);
		float hit=state.a*sin((1.-state.a)*8.2+.85);
		vec2 push=root.xz-meadow_impact.xz;
		if(dot(push,push)>5.) push=fract(root.xz)-.5;
		flex+=push/max(length(push),.05)*hit*.31;
		lay+=max(hit,0.)*.62;
		if(UV2.x>.45){
			float form=floor(seed*4.);
			// Tips open into daisies, yellow cups, lilac bells and blush stars.
			float tip=step(.8,UV2.y);
			VERTEX.y+=tip*(form==1.?.036:form==2.?-.048:form==3.?.018:.0);
			if(form==3.) VERTEX.xz*=1.+.08*tip;
			VERTEX.xz*=.82+.11*form;
		}
		NORMAL=normalize(NORMAL+to_branch_space(MODEL_MATRIX,vec3(-flex.x,0.,-flex.y))*UV.y*1.9);
		if (genso_spell_power > .001 && spark_near_segment(root, 10.0)) {
			vec4 field = spark_segment_offset(root);
			float radial = length(field.xz);
			float weight = genso_spell_power * (1.0 - smoothstep(2.2, 9.0, radial))
				* (1.0 - smoothstep(1.0, 6.0, abs(field.y)));
			float pulse = .88 + .12 * sin(radial * 1.9 - TIME * 12.0 - field.w * .16);
			vec2 side = field.xz + vec2(-.13, .09) * (seed - .5);
			flex += side / max(length(side), .02) * (.26 + .14 * seed) * weight * pulse;
			lay += weight * pulse * .87;
			spell_glow = weight * (.82 + .18 * pulse);
		}

		// Roots stay anchored. Model columns convert the world-space gust into
		// the instance frame regardless of tuft azimuth or scale.
		float bend = UV.y * UV.y;
		vec2 local_flex = vec2(dot(flex, MODEL_MATRIX[0].xz) / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz),
			dot(flex, MODEL_MATRIX[2].xz) / dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz));
		VERTEX.xz += local_flex * bend * (.77 + .36 * INSTANCE_CUSTOM.g);
		VERTEX.y *= 1.0 - min(lay, .88) * bend;
		VERTEX *= fade * fade;
	}
}

void fragment() {
	float blade = smoothstep(0.06, 0.94, UV.y);
	float sheath = smoothstep(0.02, 0.34, UV.y);
	float blade_var = (UV2.x < 0.45) ? fract(seed * 1.73 + UV2.y * 2.75) : seed;
	// Natural botanical range: deep lush emerald-olive, sunlit meadow green, and subtle dry straw tips.
	vec3 fresh = mix(vec3(0.78, 0.94, 0.68), vec3(1.08, 1.05, 0.68), blade_var);
	vec3 dry_straw = vec3(1.18, 1.02, 0.62);
	float dry_tip = smoothstep(0.76, 0.98, blade_var) * smoothstep(0.42, 0.96, UV.y);
	vec3 top_tint = mix(fresh, dry_straw, dry_tip * 0.55);
	vec3 pigment = root_pigment * mix(vec3(0.56, 0.68, 0.52), top_tint, sheath * 0.58 + blade * 0.42);
	if (genso_visual_quality > 0.36 && -VERTEX.z < 24.0) {
		float edge = abs(UV.x - 0.5);
		float wing = smoothstep(0.18, 0.48, edge);
		float midrib = 1.0 - smoothstep(0.02, 0.06 + min(0.22, fwidth(UV.x)), edge);
		float falloff = 1.0 - smoothstep(13.0, 24.0, -VERTEX.z);
		pigment *= 1.0 - 0.11 * wing * sheath * falloff;
		pigment += vec3(0.055, 0.072, 0.026) * falloff * (0.48 * wing * blade + 0.36 * midrib * sheath);
	}
	vec3 petal = seed < 0.25 ? vec3(0.95, 0.93, 0.85) : seed < 0.5 ? vec3(0.96, 0.80, 0.36) : seed < 0.75 ? vec3(0.76, 0.68, 0.89) : vec3(0.94, 0.72, 0.76);
	petal *= mix(0.80, 1.06, smoothstep(0.66, 0.98, UV2.y));
	pigment = mix(pigment, petal, step(0.45, UV2.x));
	pigment = mix(pigment, vec3(0.76, 0.58, 0.22), step(0.9, UV2.x));
	float root_ao = mix(0.74, 1.0, grass_rt.y) * mix(0.76, 1.0, smoothstep(0.0, 0.42, UV.y));
	ALBEDO = pigment * (1.0 + (wind_bank - 0.5) * 0.15 * blade) * root_ao;
	ALBEDO = sky_shade(ALBEDO, cloud_penumbra);
	vec3 sky_gi = meadow_fill * ALBEDO * 1.18;
	vec3 chloro = vec3(0.055, 0.145, 0.045) * grass_rt.z * genso_daylight * ALBEDO;
	EMISSION = (sky_gi + chloro) * mix(0.74, 1.0, grass_rt.y) + vec3(1.25, 0.92, 0.48) * (0.45 + 0.55 * blade) * spell_glow;
	ROUGHNESS = pbr_spec_aa(NORMAL, mix(0.70, 0.38, blade));
	METALLIC = 0.0;
}

void light() {
	float bilateral = abs(dot(NORMAL, LIGHT));
	// Smooth organic botanical wrap diffuse (no flat toon banding).
	float wrap_diff = 0.22 + 0.78 * (0.45 * bilateral + 0.55 * smoothstep(0.0, 0.92, bilateral));
	float back = smoothstep(-0.12, 0.88, dot(-LIGHT, VIEW));
	float sss_h = smoothstep(0.32, 0.94, UV.y);
	vec3 sss = vec3(1.12, 1.18, 0.36) * (0.34 * sss_h * (0.24 + 0.76 * back));
	float eff = min(ATTENUATION, grass_rt.x);
	DIFFUSE_LIGHT += LIGHT_COLOR * eff * (vec3(wrap_diff) + sss) * 0.31831;
	// Unified Cook-Torrance GGX waxy blade cuticle + Charlie grazing meadow sheen.
	vec3 diff_unused;
	vec3 spec_brdf;
	pbr_direct_brdf(NORMAL, VIEW, LIGHT, ALBEDO, ROUGHNESS, 0.0, 0.042, diff_unused, spec_brdf);
	float sheen = pbr_charlie_sheen(NORMAL, VIEW, LIGHT, ROUGHNESS);
	SPECULAR_LIGHT += LIGHT_COLOR * eff * (spec_brdf * (0.32 + 0.68 * sss_h) * 0.72 + vec3(1.0, 0.97, 0.80) * sheen * sss_h * 0.35);
}
