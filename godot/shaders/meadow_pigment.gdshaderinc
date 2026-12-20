// A common oil-paint undercolour for the terrain and the first centimetres
// of the grass. Tone comes from the same world-space brush atlas in both.
vec3 meadow_pigment(float tone, float forest) {
	float stroke = smoothstep(.15, .82, tone);
	vec3 pasture = mix(vec3(.272,.340,.239), vec3(.557,.574,.366), stroke);
	vec3 moss = mix(vec3(.169,.258,.210), vec3(.398,.451,.261), stroke);
	return mix(pasture, moss, forest);
}
