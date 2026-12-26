// A common oil-paint undercolour for the terrain and the first centimetres
// of the grass. Rich botanical emerald-olive shadows prevent ACES blowout
// and match Arknights: Endfield hybrid anime-PBR linear reflectance.
vec3 meadow_pigment(float tone, float forest) {
	float stroke = smoothstep(.14, .84, tone);
	vec3 pasture = mix(vec3(.112,.218,.128), vec3(.355,.425,.182), stroke);
	vec3 moss = mix(vec3(.076,.168,.126), vec3(.248,.338,.148), stroke);
	return mix(pasture, moss, forest);
}
