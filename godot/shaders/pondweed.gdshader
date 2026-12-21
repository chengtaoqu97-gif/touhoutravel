shader_type spatial;
render_mode cull_disabled,specular_disabled;
global uniform float genso_daylight;
varying vec3 location;
void vertex(){
	vec3 root=MODEL_MATRIX[3].xyz;
	float sway=sin(dot(root.xz,vec2(.32,.81))-TIME*1.7+VERTEX.y*3.);
	VERTEX.xz+=vec2(.12,.064)*sway*COLOR.a*COLOR.a;
	VERTEX.y-=smoothstep(18.,24.,distance(root,CAMERA_POSITION_WORLD))*2.;
	location=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	float ripple=sin(location.x*6.2+TIME)+sin(location.z*7.6-TIME*.7);
	float ray=(1.-smoothstep(.04,.35+fwidth(ripple),abs(ripple)))*genso_daylight;
	ALBEDO=COLOR.rgb*vec3(.42,.65,.67)*(.89+.36*ray);
	EMISSION=ALBEDO*(.15+COLOR.a*.16);
	ROUGHNESS=.79;
}
