shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://shaders/pbr_common.gdshaderinc"
global uniform float genso_daylight;
global uniform float genso_dusk;
global uniform vec3 genso_sun_direction;
varying float backlight;
uniform sampler2D strand:repeat_disable,filter_linear_mipmap;
varying float sun;
void vertex(){
	float wind=TIME*1.57+VERTEX.x*.55+VERTEX.z*.31;
	VERTEX.x+=(.056*sin(wind)+.037*sin(2.43*wind+VERTEX.z))*UV.y;
	VERTEX.z+=.048*cos(wind*.81+VERTEX.y*.59)*UV.y;
	NORMAL=normalize(vec3(.22*sin(wind),1.,.41));
	sun=smoothstep(1.75,8.8,VERTEX.y);
	vec3 eye=normalize(CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz-VERTEX);
	backlight=smoothstep(.31,.91,dot(-eye,genso_sun_direction));
}
void fragment(){
	vec4 blade=texture(strand,UV);
	float fade=smoothstep(5.,32.,-VERTEX.z);
	if (blade.a<mix(.28,.086,fade)) discard;
	vec3 tint=COLOR.rgb*mix(.835,1.14,blade.g)*mix(.75,1.09,sun);
	ALBEDO=tint*vec3(.482,.513,.552);
	ROUGHNESS=pbr_spec_aa(NORMAL, 0.56);
	METALLIC=0.0;
	vec3 wn=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 wv=normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 ibl=pbr_ibl_specular(wn, wv, genso_sun_direction, ALBEDO, ROUGHNESS, 0.0, 0.04, genso_daylight, genso_dusk, 0.85);
	EMISSION=tint*(vec3(.105,.138,.162)+(vec3(.37,.36,.302)+vec3(.38,.317,.09)*backlight)*genso_daylight+genso_dusk*vec3(.28,.17,.13))+ibl;
}
void light(){
	float ndl=dot(NORMAL,LIGHT);
	float wrap=clamp((ndl+0.35)/1.35,0.0,1.0);
	float back=max(0.0,-ndl)*0.32;
	vec3 diff_brdf;
	vec3 spec_brdf;
	pbr_direct_brdf(NORMAL, VIEW, LIGHT, ALBEDO, ROUGHNESS, 0.0, 0.04, diff_brdf, spec_brdf);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (mix(vec3(wrap/3.14159265), diff_brdf, 0.55) + vec3(0.45, 0.58, 0.20) * (back/3.14159265));
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * spec_brdf * 0.68;
}
