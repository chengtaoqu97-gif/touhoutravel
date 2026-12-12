// Three broad paint values preserve silhouettes. Thin leaf margins scatter
// the actual directional light, so they follow the sun and moon automatically.
float woodland_diffuse(float facing) {
	return .20 + .43 * smoothstep(-.21, .21, facing)
		+ .26 * smoothstep(.32, .70, facing);
}

vec3 woodland_transmission(float facing, float back_view, float rim) {
	float through = smoothstep(.06, .70, -facing);
	float edge = smoothstep(.05, .63, rim);
	float glow = through * (.36+.64*edge) * smoothstep(-.24, .72, back_view);
	float silver = smoothstep(.62,.95,rim)*smoothstep(.12,.92,back_view);
	return vec3(1.03, .99, .49) * glow * .62 + vec3(.25,.22,.11)*silver;
}
