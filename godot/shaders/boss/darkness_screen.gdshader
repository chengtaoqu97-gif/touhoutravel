shader_type canvas_item;

uniform vec2 center_uv = vec2(0.5, 0.5);
uniform float radius_uv_y = 0.16;
uniform float aspect = 1.777;
uniform float darkness = 0.0;
uniform float clock_time = 0.0;

void fragment() {
	// Aspect-corrected distance from Marisa's projected screen position, measured in real meters (1.0 = 1m).
	vec2 delta = (UV - center_uv) * vec2(aspect, 1.0);
	float ang = atan(delta.y, delta.x);
	float ripple = 0.032 * sin(ang * 5.0 + clock_time * 2.4) + 0.022 * cos(ang * 9.0 - clock_time * 3.1);
	float dist_m = length(delta) / max(0.001, radius_uv_y) + ripple;

	// Clear visibility right around Marisa (0..0.42m), smooth radial gradient out to 1.0m, pitch dark beyond 1.05m.
	float grad = smoothstep(0.42, 1.05, dist_m);
	float rim = smoothstep(0.48, 0.86, dist_m) * (1.0 - smoothstep(0.86, 1.25, dist_m));
	vec3 col = mix(vec3(0.010, 0.005, 0.020), vec3(0.11, 0.032, 0.18), rim * 0.65);
	float alpha = pow(grad, 1.25) * clamp(darkness * 0.99, 0.0, 0.992);
	COLOR = vec4(col, alpha);
}
