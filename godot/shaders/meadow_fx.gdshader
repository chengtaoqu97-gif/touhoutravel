shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
global uniform vec3 spark_wind_dir;
varying flat vec3 effect;
void vertex(){
	effect=INSTANCE_CUSTOM.rgb;
	vec3 p=MODEL_MATRIX[3].xyz;
	vec2 v=VERTEX.xy;
	float seed=effect.z;
	float life=fract(TIME*.84+seed);
	p+=spark_wind_dir*life*7.+vec3(sin(seed*27.+TIME*7.),2.-life*4.,cos(TIME*8.+seed*14.));
	float a=TIME*9.+seed*30.;
	v=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*v*vec2(.21,.115)*sin(life*3.14159);
	POSITION=PROJECTION_MATRIX*(VIEW_MATRIX*vec4(p,1.)+vec4(v,0.,0.));
}
void fragment(){
	vec2 uv=vec2(UV.x-.5,1.-UV.y);
	float shape=abs(uv.x)*1.7+abs(uv.y-.5)*2.;
	ALBEDO=mix(vec3(.37,.32,.10),vec3(.89,.58,.2),effect.z);
	ALPHA=effect.y*(1.-smoothstep(.71,.92,shape));
}
