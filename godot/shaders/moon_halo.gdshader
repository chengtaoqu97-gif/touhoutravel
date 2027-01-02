shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
global uniform float genso_daylight;
varying float strength;
void vertex(){
	vec3 origin=MODELVIEW_MATRIX[3].xyz;
	float t=length(origin);
	strength=(1.-smoothstep(52.,130.,t))*smoothstep(.25,1.6,t)*(.12+.88*(1.-genso_daylight));
	origin.z+=min(.34,t*.10);
	POSITION=PROJECTION_MATRIX*vec4(origin+vec3(VERTEX.xy,0.),1.);
}
void fragment(){
	float r=length(UV*2.-1.);
	float core=max(0.,1.-r);
	ALBEDO=vec3(1.62,.76,.26);
	ALPHA=strength*(.26*core*core*core+.14*exp(-r*12.));
}
