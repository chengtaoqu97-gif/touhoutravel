shader_type spatial;
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
#include "res://shaders/meadow_pigment.gdshaderinc"
#include "res://shaders/combat/spark_field.gdshaderinc"
#include "res://shaders/woodland_wind.gdshaderinc"
#include "res://shaders/meadow_state.gdshaderinc"
#include "res://shaders/hemisphere.gdshaderinc"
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
	float blade=smoothstep(.08,.91,UV.y);
	float sheath=smoothstep(.025,.32,UV.y);
	vec3 new_growth=mix(vec3(.96,1.04,.88),vec3(1.16,1.08,.78),seed);
	vec3 pigment=root_pigment*mix(vec3(.68,.82,.90),new_growth,sheath*.62+blade*.38);
	if (genso_visual_quality>.42 && -VERTEX.z<21.) {
		float edge=abs(UV.x-.5);
		float wing=smoothstep(.22,.50,edge);
		float midrib=1.-smoothstep(.025,.045+min(.25,fwidth(UV.x)),edge);
		float falloff=1.-smoothstep(12.,21.,-VERTEX.z);
		pigment*=1.-.08*wing*sheath*falloff;
		pigment+=vec3(.078,.088,.034)*falloff*(.60*wing*blade+.31*midrib*sheath);
	}
	vec3 petal=seed<.25?vec3(.94,.89,.77):seed<.5?vec3(.97,.78,.41):seed<.75?vec3(.70,.61,.86):vec3(.95,.67,.70);
	petal*=mix(.79,1.08,smoothstep(.66,.98,UV2.y));
	pigment = mix(pigment,petal,step(.45,UV2.x));
	pigment = mix(pigment,vec3(.616,.543,.350),step(.9,UV2.x));
	float root_ao = mix(.57,1.,grass_rt.y) * mix(0.76, 1.0, sheath);
	ALBEDO = pigment * (1. + (wind_bank - .5) * .16 * blade) * root_ao;
	ALBEDO = sky_shade(ALBEDO, cloud_penumbra);
	vec3 sky_gi = meadow_fill*ALBEDO*.85;
	vec3 chloro = vec3(0.05, 0.13, 0.045) * grass_rt.z * genso_daylight * ALBEDO;
	EMISSION = (sky_gi + chloro) * mix(.57,1.,grass_rt.y) + vec3(.91, .68, .39) * (.45 + .55 * blade) * spell_glow;
	ROUGHNESS = 0.64;
}

void light() {
	float bilateral = abs(dot(NORMAL, LIGHT));
	float tone = .24 + .40 * smoothstep(.08, .55, bilateral) + .28 * smoothstep(.42, .88, bilateral);
	float back = smoothstep(-.15, .85, dot(-LIGHT, VIEW));
	vec3 glow = vec3(1.24, 1.12, 0.42) * (.26 * smoothstep(.44, .92, UV.y) * (.28 + .72 * back));
	float tip_spec = pow(max(0.0, dot(normalize(VIEW + LIGHT), NORMAL)), 14.0) * smoothstep(0.55, 0.96, UV.y) * 0.28;
	float eff = min(ATTENUATION, grass_rt.x);
	DIFFUSE_LIGHT += LIGHT_COLOR * eff * (vec3(tone) + glow + vec3(tip_spec)) * .31831;
}
