// Local metres in the flat village. RGB = contact, lanterns, overhang.
// Alpha is the highest triangle in a 25 cm column, in sixteenths of a metre.
uniform sampler2D street_light : repeat_disable,filter_linear_mipmap;
global uniform vec3 genso_sun_direction;
global uniform float genso_visual_quality;

float roof_transmission(vec3 point, vec3 surface, float range_m) {
	vec3 sun=genso_sun_direction;
	float weight=smoothstep(.029,.21,sun.y)*(1.-smoothstep(72.,144.,range_m));
	if (weight<.002 || point.y>15.8 || max(abs(point.x),abs(point.z))>127.) return 1.;
	// Offset toward the street before tracing, so the height of the
	// receiver itself cannot occlude an outward-facing wall.
	vec2 start=point.xz+.235*surface.xz;
	int taps=genso_visual_quality>.71 ? 7 : 4;
	float t=.52;
	float shadow=0.;
	for (int i=0;i<7;i++) {
		if (i>=taps || shadow>.981 || point.y+t*sun.y>15.9) break;
		vec2 uv=(start+sun.xz*t)/256.+.5;
		float height=textureLod(street_light,uv,0.).a*15.9375;
		float cone=.18+.055*t;
		float gap=height-point.y-sun.y*t-.225;
		shadow=max(shadow,smoothstep(-cone,cone,gap));
		t=t*1.53+.62;
	}
	return 1.-shadow*weight*.56;
}
