shader_type spatial;
render_mode cull_disabled, diffuse_toon, ambient_light_disabled;
#include "res://shaders/hemisphere.gdshaderinc"
global uniform float genso_daylight;
global uniform float genso_night;
global uniform float genso_dusk;
uniform sampler2D brush : repeat_enable,filter_linear_mipmap;
varying vec3 town;
varying vec3 norm;
varying vec3 fill;
void vertex(){
	town=VERTEX;
	norm=NORMAL;
	if(COLOR.a>.85){
		VERTEX.y+=max(0.,3.8-VERTEX.y)*.53;
		VERTEX.x+=sin(TIME*1.9+town.x*.47+town.y)*.11;
	}
	fill=hemisphere_fill(NORMAL,(MODEL_MATRIX*vec4(VERTEX,1.)).xyz,genso_daylight,vec3(1.));
}
void fragment(){
	if(!FRONT_FACING){NORMAL=-NORMAL;}
	int k=int(round(COLOR.a*10.));
	vec3 a=abs(norm);
	vec2 uv=a.y>max(a.x,a.z)?town.xz:vec2(a.x>a.z?town.z:town.x,town.y);
	float grain=texture(brush,uv*vec2(.32,.82)).r;
	vec3 wash=pow(COLOR.rgb,vec3(1.36))*(.88+.28*grain);
	float lamp=clamp(genso_night+.7*genso_dusk,0.,1.);
	vec3 light_color=vec3(0.);
	float polish=.8;
	if(k==0){
		vec2 tile=uv*vec2(4.6,3.8);
		float edge=smoothstep(.04,.16,fract(tile.y));
		float fade=1.-smoothstep(.24,.85,length(fwidth(tile)));
		wash*=mix(1.,.90+.18*sin(tile.x*6.283)+.16*edge,fade);
		polish=.71; wash*=.69;
	}else if(k==6){
		vec2 p=abs(fract(uv*vec2(3.2,2.6))-.5);
		float pane=1.-smoothstep(.38,.47,max(p.x,p.y));
		wash*=mix(.21,.89,pane);
		light_color=vec3(1.,.50,.16)*(.05+lamp*.94)*pane;
	}else if(k==7){
		light_color=vec3(1.,.38,.08)*(.12+lamp*2.2);
	}else if(k==8){
		float wave=sin(uv.x*2.7+uv.y*9.3-TIME*1.6)+sin(uv.x*4.+uv.y*12.+TIME*2.4);
		float fres=pow(1.-abs(dot(VIEW,NORMAL)),4.);
		vec3 sky=mix(vec3(.08,.20,.28),vec3(.56,.78,.93),genso_daylight);
		float eddy=texture(brush,uv*.09+vec2(TIME*.019,.014*wave)).g;
		float shadow=1.-smoothstep(1.6,2.7,abs(uv.x-3.84));
		wash=mix(vec3(.018,.115,.134),sky,.035+.18*fres+.025*wave+.17*eddy)*(1.-.5*shadow);
		polish=.66;
		light_color=sky*.08+vec3(1.,.43,.12)*lamp*max(0.,wave)*.23;
		polish=.52;
	}else if(k==9){
		wash=mix(wash,vec3(.11,.24,.12),.34);
		light_color=wash*.46*genso_daylight;
	}
	ALBEDO=wash;
	EMISSION=light_color+wash*fill*mix(.55,.95,smoothstep(.0,2.,town.y));
	ROUGHNESS=polish;
}
