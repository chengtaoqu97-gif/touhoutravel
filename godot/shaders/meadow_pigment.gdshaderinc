// A common oil-paint undercolour for the terrain and the first centimetres
// of the grass. Tone comes from the same world-space brush atlas in both.
vec3 meadow_pigment(float tone, float forest) {
	float stroke = smoothstep(.15, .82, tone);
	vec3 pasture = mix(vec3(.351,.368,.266), vec3(.548,.554,.401), stroke);
	vec3 moss = mix(vec3(.266,.292,.229), vec3(.442,.462,.325), stroke);
	return mix(pasture, moss, forest);
}
