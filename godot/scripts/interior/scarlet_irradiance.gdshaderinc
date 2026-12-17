// A single non-repeating RGB field encodes architectural contact, warm
// fixtures and window transmission, in world metres. Zero screen reads.
uniform sampler2D field : repeat_disable, filter_linear_mipmap;
uniform sampler2D quarry : repeat_enable, filter_linear_mipmap;
uniform int role = 0;
uniform int room = 0;
uniform vec4 plan;
uniform float daylight = 1.;
global uniform float genso_visual_quality;
varying vec3 place;

vec2 map_at(vec2 xz) {
	return (xz - plan.xy)/plan.zw;
}

vec3 lamp(vec3 sample_at) {
	vec3 sky = mix(vec3(.31,.41,.65),vec3(.83,.85,.92),daylight);
	vec3 flame = vec3(.93,.64,.34) * (1.04-.18*daylight);
	return sky*sample_at.b + flame*sample_at.g;
}

vec3 trim_tone(vec3 c) {
	// The interior glTF stores linear vertex RGB. Convert for GLES shading.
	return OUTPUT_IS_SRGB ? sqrt(max(vec3(.001),c)) : c;
}

uniform vec3 step_at = vec3(0.,-999.,0.);
float foot_shadow(vec3 p) {
	vec3 d=p-step_at;
	vec2 heel=d.xz*vec2(3.3,3.9);
	vec2 cast=(d.xz-vec2(.14,.21))*vec2(1.92,1.26);
	float f=max(0.,1.-dot(heel,heel));
	float g=max(0.,1.-dot(cast,cast));
	return 1.-(1.-smoothstep(.1,.48,abs(d.y)))*(.43*f*f+.27*g*g);
}
