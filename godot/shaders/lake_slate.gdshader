shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/hemisphere.gdshaderinc"
global uniform float genso_daylight;
uniform sampler2D mineral : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 point;
varying vec3 outward;
void vertex() {
	point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	outward=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	vec3 w=abs(outward); w*=w; w*=w; w/=max(.001,dot(w,vec3(1.)));
	vec3 g=texture(mineral,point.zy*vec2(.51,.72)).rgb*w.x
		+texture(mineral,point.xz*.59).rgb*w.y+texture(mineral,point.xy*vec2(.51,.72)).rgb*w.z;
	float bedding=sin(point.y*3.35+point.x*.075+.55*sin(point.z*.24));
	float wet=1.-smoothstep(.08,1.13,point.y+.12*bedding);
	vec3 value=COLOR.rgb*mix(vec3(.76,.82,.88),vec3(1.15,1.13,1.08),g);
	ALBEDO=value*mix(.96,1.05,smoothstep(-.75,.65,bedding))*mix(1.,.76,wet);
	ROUGHNESS=mix(.96,.56,wet);
	EMISSION=hemisphere_fill(normalize(outward),point,genso_daylight,ALBEDO);
}
void light() {
	float facing=dot(NORMAL,LIGHT);
	float band=.14+.54*smoothstep(-.09,.28,facing)+.25*smoothstep(.44,.78,facing);
	DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*band/PI;
}
