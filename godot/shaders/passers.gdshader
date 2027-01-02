shader_type spatial;
render_mode ambient_light_disabled;
global uniform vec3 genso_moon_direction;
global uniform float genso_daylight;
global uniform float genso_dusk;
global uniform float genso_dawn;
#include "res://shaders/street_transport.gdshaderinc"
#include "res://shaders/character_sss_npr.gdshaderinc"
varying vec3 local_p;
varying vec3 strand_axis;
varying float v_skin;
varying float v_hair;
varying float v_sun;
varying float v_curv;

void vertex(){
	vec3 gait=INSTANCE_CUSTOM.rgb*2.-1.;
	float sway=gait.x;
	float joint=abs(UV.x);
	if(joint==1.){
		float weight=clamp((.86-VERTEX.y)/.74,0.,1.);
		VERTEX.z+=mix(.24,.158,UV.y)*sway*sign(UV.x)*weight;
		VERTEX.y+=.066*max(gait.y*sign(UV.x),0.)*weight;
	}else if(joint==2.){
		VERTEX.z-=.29*sway*sign(UV.x)*(1.37-VERTEX.y);
	}else if(joint==3.){
		float a=gait.z*.23;
		vec2 n=NORMAL.xz;
		NORMAL.xz=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*n;
		VERTEX.xz=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*VERTEX.xz;
	}else if(joint==4.){
		VERTEX.z+=sway*VERTEX.x*(.96-VERTEX.y)*1.25;
	}
	VERTEX.y+=(.024*gait.y*gait.y+.006*gait.z)*smoothstep(.18,1.28,VERTEX.y);
	VERTEX.x+=.03*sway*smoothstep(.1,1.2,VERTEX.y);
	local_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-vec3(-2520.,18.4,-900.);
	vec3 up_a = normalize(mat3(MODELVIEW_MATRIX) * vec3(0., 1., 0.));
	vec3 vn = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	vec3 ortho = up_a - vn * dot(up_a, vn);
	strand_axis = length(ortho) > 0.001 ? normalize(ortho) : up_a;
}

void fragment(){
	float sun=roof_transmission(local_p,vec3(0.),-VERTEX.z);
	v_sun = sun;
	v_curv = char_curvature(NORMAL, VERTEX);
	vec3 col = COLOR.rgb;
	// Classify villager skin (warm peach SKIN) vs hair (deep dark HAIR) vs kimono/obi cloth.
	float is_skin = char_detect_skin_mask(col);
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	float is_hair = (1.0 - smoothstep(0.14, 0.24, luma)) * (1.0 - is_skin);
	v_skin = is_skin;
	v_hair = is_hair;

	ALBEDO = col * 0.90;
	ROUGHNESS = char_spec_aa(NORMAL, mix(mix(0.68, 0.40, is_hair), 0.50, is_skin));

	vec3 wn = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 wv = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
	vec3 rim = char_npr_rim(wn, wv, genso_sun_direction, genso_moon_direction, genso_daylight, genso_dusk, genso_dawn, 0.0, mix(0.46, 0.24, is_skin), 0.85) * sun;
	float lantern = texture(street_light, local_p.xz / 256. + .5).g * (1. - genso_daylight);
	vec3 ambient = col * ((.175 + .215 * genso_daylight) * vec3(1., .94, .89) + vec3(.06, .045, .042) * is_skin);
	EMISSION = ambient + col * vec3(.72, .34, .14) * lantern + rim * 0.48;
}

void light(){
	vec3 incident = LIGHT_COLOR * ATTENUATION * v_sun / PI;
	vec3 diff_brdf;
	vec3 spec_brdf;
	if (v_skin > 0.5) {
		char_skin_sss_brdf(NORMAL, VIEW, LIGHT, v_curv, 0.88, ROUGHNESS, diff_brdf, spec_brdf);
	} else {
		int kind = (v_hair > 0.5) ? 1 : 2;
		char_npr_cel_brdf(kind, NORMAL, VIEW, LIGHT, normalize(strand_axis), ALBEDO, ROUGHNESS, 0.88, genso_visual_quality, diff_brdf, spec_brdf);
	}
	DIFFUSE_LIGHT += incident * diff_brdf * 0.92;
	SPECULAR_LIGHT += incident * spec_brdf * 0.58;
}
