shader_type spatial;
render_mode diffuse_toon, specular_disabled;
global uniform float genso_daylight;
#include "res://shaders/street_transport.gdshaderinc"
varying vec3 local_p;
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
}
void fragment(){
	float sun=roof_transmission(local_p,vec3(0.),-VERTEX.z);
	ALBEDO=COLOR.rgb*.83*sun;
	EMISSION=COLOR.rgb*(.198+.226*genso_daylight)*vec3(1.,.93,.87);
	float lantern=texture(street_light,local_p.xz/256.+.5).g*(1.-genso_daylight);
	EMISSION+=COLOR.rgb*vec3(.63,.292,.126)*lantern;
	ROUGHNESS=.87;
}
