shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/hemisphere.gdshaderinc"
#include "res://shaders/pbr_common.gdshaderinc"
global uniform float genso_daylight;
global uniform float genso_dusk;
global uniform vec3 genso_sun_direction;
global uniform float genso_visual_quality;
uniform sampler2D mineral : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 point;
varying vec3 outward;
void vertex() {
	point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	outward=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	vec3 g;
	if (genso_visual_quality>.54) {
		vec3 w=abs(outward); w*=w; w*=w; w/=max(.001,dot(w,vec3(1.)));
		g=texture(mineral,point.zy*vec2(.51,.72)).rgb*w.x
			+texture(mineral,point.xz*.59).rgb*w.y+texture(mineral,point.xy*vec2(.51,.72)).rgb*w.z;
	} else {
		// A single oblique sheet; unlike a dominant-axis switch it does
		// not split the mesh into sharp texture seams on compact clients.
		vec2 sheet=vec2(dot(point.xz,vec2(.42,-.48)),point.y*.64+dot(point.xz,vec2(.09,.13)));
		g=texture(mineral,sheet).rgb;
	}
	float bedding=sin(point.y*3.35+point.x*.075+.55*sin(point.z*.24));
	float wet=1.-smoothstep(.08,1.18,point.y+.12*bedding);
	vec3 value=COLOR.rgb*mix(vec3(.76,.82,.88),vec3(1.15,1.13,1.08),g);
	vec3 mineral_edge=vec3(.044,.051,.058)*smoothstep(.57,.86,g.b);
	ALBEDO=(value*mix(.91,1.08,smoothstep(-.75,.65,bedding))+mineral_edge)
		*mix(vec3(1.),vec3(.64,.75,.81),wet);
	ROUGHNESS=pbr_spec_aa(NORMAL, mix(.84-.16*g.b, .22, wet));
	METALLIC=0.0;
	vec3 wn_ls=normalize(outward);
	vec3 wv_ls=normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 ibl_ls=pbr_ibl_specular(wn_ls, wv_ls, genso_sun_direction, ALBEDO, ROUGHNESS, 0.0, mix(0.042, 0.058, wet), genso_daylight, genso_dusk, .84);
	EMISSION=hemisphere_fill(wn_ls,point,genso_daylight,ALBEDO)+ibl_ls;
}
void light() {
	vec3 diff_brdf;
	vec3 spec_brdf;
	pbr_direct_brdf(NORMAL, VIEW, LIGHT, ALBEDO, ROUGHNESS, 0.0, 0.048, diff_brdf, spec_brdf);
	DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*diff_brdf;
	SPECULAR_LIGHT+=LIGHT_COLOR*ATTENUATION*spec_brdf;
}
