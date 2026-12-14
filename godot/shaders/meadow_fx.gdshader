shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
global uniform vec3 spark_wind_dir;
varying flat vec3 effect;
void vertex(){
	effect=INSTANCE_CUSTOM.rgb;
	vec3 p=MODEL_MATRIX[3].xyz;
	vec2 v=VERTEX.xy;
	float seed=effect.z;
	if(effect.x>.75){
		float life=fract(TIME*.84+seed);
		p+=spark_wind_dir*life*7.+vec3(sin(seed*27.+TIME*7.),2.-life*4.,cos(TIME*8.+seed*14.));
		float a=TIME*9.+seed*30.;
		v=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*v*vec2(.21,.115)*sin(life*3.14159);
	}else if(effect.x>.25){
		p.y+=.25+(1.-effect.y)*1.4;
		v*=1.9-effect.y*.8;
	}else{
		v.y+=.5;
		v*=vec2(1.16,1.34+sin(TIME*12.+seed*55.)*.16);
	}
	POSITION=PROJECTION_MATRIX*(VIEW_MATRIX*vec4(p,1.)+vec4(v,0.,0.));
}
void fragment(){
	vec2 uv=vec2(UV.x-.5,1.-UV.y);
	float t=TIME*9.+effect.z*39.;
	if(effect.x>.75){
		float shape=abs(uv.x)*1.7+abs(uv.y-.5)*2.;
		ALBEDO=mix(vec3(.37,.32,.10),vec3(.89,.58,.2),effect.z);
		ALPHA=effect.y*(1.-smoothstep(.71,.92,shape));
	}else if(effect.x>.25){
		float d=length(UV-.5)+.042*sin(uv.x*19.+t)*sin(uv.y*15.);
		ALBEDO=vec3(.47,.40,.34);
		ALPHA=.5*effect.y*(1.-smoothstep(.13,.5,d));
	}else{
		float x=uv.x+uv.y*.09*sin(uv.y*9.-t);
		float d=abs(x)*1.7+uv.y+.07*sin(x*28.+t)+.09*cos(15.*x-t*.85);
		vec2 sparks=vec2(fract(uv.x*5.+sin(t*.3+uv.y)*.24),fract(uv.y*2.-t*.26+floor(uv.x*5.)*.37))-.5;
		float glow=(1.-smoothstep(.046,.12,length(sparks)))*uv.y;
		ALBEDO=mix(vec3(1.45,.20,.024),vec3(2.1,1.21,.28),1.-smoothstep(.24,.47,d))+glow;
		ALPHA=effect.y*max(glow,(1.-smoothstep(.65,.73,d))*smoothstep(0.,.12,uv.y));
	}
}
