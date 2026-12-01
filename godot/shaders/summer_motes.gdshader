shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
global uniform float genso_night;
global uniform float genso_dusk;
varying flat float twinkle;

void vertex() {
	vec3 origin=MODEL_MATRIX[3].xyz;
	origin.xz += vec2(sin(TIME*.89+origin.z),cos(TIME*.67+origin.x))*.15*genso_night;
	twinkle=.61+.39*sin(TIME*2.2+dot(origin,vec3(.713,.552,.936)));
	MODELVIEW_MATRIX=mat4(vec4(1.,0.,0.,0.),vec4(0.,1.,0.,0.),vec4(0.,0.,1.,0.),VIEW_MATRIX*vec4(origin,1.));
}
void fragment() {
	float r=length(UV-.5)*2.;
	float core=1.-smoothstep(.06,.31,r);
	float glow=pow(max(0.,1.-r),2.7)*.52;
	ALBEDO=mix(mix(vec3(1.,.95,.69),vec3(1.,.84,.53),genso_dusk),vec3(.86,.94,.61),genso_night);
	EMISSION=ALBEDO*core*mix(.34,1.02,genso_night);
	ALPHA=(core+glow)*twinkle*mix(.52,.90,genso_night);
}
