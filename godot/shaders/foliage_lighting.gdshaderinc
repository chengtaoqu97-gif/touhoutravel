// Three broad paint values preserve silhouettes. Thin leaf margins scatter
// the actual directional light, so they follow the sun and moon automatically.
float woodland_diffuse(float facing) {
	return .12 + .52 * smoothstep(-.10, .17, facing)
		+ .28 * smoothstep(.38, .68, facing);
}

vec3 woodland_transmission(float facing, float back_view, float rim) {
	float through = smoothstep(.06, .70, -facing);
	float edge = smoothstep(.05, .63, rim);
	float glow = through * edge * smoothstep(-.13, .76, back_view);
	float silver = smoothstep(.62,.95,rim)*smoothstep(.12,.92,back_view);
	return vec3(1.00, 1.03, .47) * glow * .48 + vec3(.17,.15,.08)*silver;
}
