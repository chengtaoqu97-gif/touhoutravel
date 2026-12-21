// Broad cool shadow bands travel along the same drift vector as the actual
// clouds. A vertex interpolant keeps the light continuous across materials.
global uniform vec4 genso_cloud_flow;
varying float cloud_penumbra;
float sky_occlusion(vec3 p) {
	if (genso_cloud_flow.z < .01) return 0.;
	vec2 q=p.xz-genso_cloud_flow.xy;
	float bank=sin(dot(q,vec2(.0081,.0142)))+.54*sin(dot(q,vec2(.0255,-.017)));
	bank+=.32*sin(dot(q,vec2(.045,.008)));
	float cover=smoothstep(.62-1.16*genso_cloud_flow.z,1.31-.85*genso_cloud_flow.z,bank);
	return cover*genso_cloud_flow.z*genso_cloud_flow.w*(1.-smoothstep(430.,990.,p.y));
}
vec3 sky_shade(vec3 color,float shade) {
	return color * mix(vec3(1.),vec3(.51,.65,.83),shade);
}
