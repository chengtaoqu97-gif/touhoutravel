// The four opposed pairs of original stone lanterns illuminate only their
// immediate surrounds. This term has no shadow atlas, viewport or light node.
float hakurei_footlight(vec3 p) {
	float zi = p.z < 9. ? 5.6 : (p.z<16.15 ? 12.4 : (p.z<24.45 ? 19.9 : 29.));
	vec3 toward = vec3(abs(p.x)-2.97, p.y-1.43, p.z-zi);
	float falloff = max(0.,1.-dot(toward,toward)*.077);
	return falloff*falloff;
}
