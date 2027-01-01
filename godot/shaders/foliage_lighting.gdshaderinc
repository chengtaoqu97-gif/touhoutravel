// Natural photorealistic botanical shading: smooth wrapped canopy diffuse,
// rich deep-forest shade core, and Beer-Lambert backlit leaf translucency.
float woodland_diffuse(float facing) {
	float wrap = clamp((facing + 0.32) / 1.32, 0.0, 1.0);
	return 0.09 + 0.91 * (0.42 * wrap + 0.58 * wrap * wrap);
}

vec3 woodland_transmission(float facing, float back_view, float rim) {
	float through = smoothstep(-0.08, 0.78, -facing);
	float edge = smoothstep(0.05, 0.68, rim);
	float glow = through * (0.42 + 0.58 * edge) * smoothstep(-0.22, 0.80, back_view);
	float rim_catch = smoothstep(0.52, 0.94, rim) * smoothstep(0.04, 0.90, back_view);
	return vec3(0.95, 1.06, 0.34) * glow * 0.76 + vec3(0.42, 0.44, 0.24) * rim_catch;
}

// Natural botanical chlorophyll depth: shaded interior leaves sit in cool deep
// forest green while sunlit outer tips warm gently without artificial neon tint.
vec3 woodland_leaf(vec3 pigment, float pulp, float height, float day) {
	float opening = smoothstep(0.16, 0.88, height * 0.68 + pulp * 0.48);
	float vein = smoothstep(0.50, 0.86, pulp);
	vec3 stain = mix(vec3(0.52, 0.64, 0.58), vec3(1.03, 1.05, 0.84), opening);
	vec3 tips = vec3(0.085, 0.088, 0.018) * vein * opening * day;
	vec3 leaf = pigment * stain + tips;
	float y = dot(leaf, vec3(0.24, 0.65, 0.11));
	return mix(leaf, vec3(y), 0.10) * mix(vec3(0.72, 0.82, 0.86), vec3(0.99, 0.98, 0.90), opening);
}

// Relief from the same filtered bark sample. The bounded slope avoids
// sparkling on grazing silhouettes when the camera flies past a branch.
vec3 bark_normal(vec3 n, vec3 p, float h) {
	vec3 dx=dFdx(p), dy=dFdy(p);
	vec3 u=cross(dy,n), v=cross(n,dx);
	float det=dot(dx,u);
	vec3 slope=(dFdx(h)*u+dFdy(h)*v)*sign(det)/max(abs(det),.000001);
	return normalize(n-slope*inversesqrt(1.+dot(slope,slope)*6.));
}
