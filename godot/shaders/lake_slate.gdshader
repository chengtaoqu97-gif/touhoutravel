shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/hemisphere.gdshaderinc"
global uniform float genso_daylight;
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
	float wet=1.-smoothstep(.08,1.13,point.y+.12*bedding);
	vec3 value=COLOR.rgb*mix(vec3(.76,.82,.88),vec3(1.15,1.13,1.08),g);
	vec3 mineral_edge=vec3(.044,.051,.058)*smoothstep(.57,.86,g.b);
	ALBEDO=(value*mix(.91,1.08,smoothstep(-.75,.65,bedding))+mineral_edge)
		*mix(vec3(1.),vec3(.69,.79,.84),wet);
	ROUGHNESS=mix(.96,.56,wet);
	EMISSION=hemisphere_fill(normalize(outward),point,genso_daylight,ALBEDO);
}
void light() {
	float facing=dot(NORMAL,LIGHT);
	float band=.14+.54*smoothstep(-.09,.28,facing)+.25*smoothstep(.44,.78,facing);
	DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*band/PI;
}
