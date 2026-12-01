shader_type spatial;
render_mode unshaded,cull_disabled,shadows_disabled;
global uniform float genso_daylight;
void vertex() {
	float phase=INSTANCE_CUSTOM.x*6.283185;
	float orbit=TIME*.059+INSTANCE_CUSTOM.y*1.3;
	float wing=abs(VERTEX.x);
	VERTEX.y+=wing*sin(TIME*(4.6+INSTANCE_CUSTOM.z)+phase)*.52;
	float s=sin(orbit),c=cos(orbit);
	VERTEX.xz=mat2(vec2(c,-s),vec2(s,c))*VERTEX.xz;
	VERTEX.xz+=vec2(s*27.,c*21.);
	VERTEX.y+=sin(orbit*2.+phase)*.96;
}
void fragment() {
	ALBEDO=mix(vec3(.19,.23,.29),vec3(.285,.303,.304),genso_daylight);
}
