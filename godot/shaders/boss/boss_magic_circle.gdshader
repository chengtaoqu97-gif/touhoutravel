shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 primary_color : source_color = vec3(0.45, 0.88, 1.0);
uniform vec3 accent_color : source_color = vec3(0.95, 0.98, 1.0);
uniform float clock_time = 0.0;
uniform float intensity = 1.0;
uniform float petals = 6.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) discard;
	float a = atan(p.y, p.x);
	float a1 = a + clock_time * 0.65;
	float a2 = a - clock_time * 0.95;

	float outer_ring = smoothstep(0.045, 0.0, abs(r - 0.90)) + 0.55 * smoothstep(0.025, 0.0, abs(r - 0.81));
	float inner_ring = smoothstep(0.035, 0.0, abs(r - 0.52));
	float runes = step(0.35, sin(a1 * petals * 4.0)) * smoothstep(0.055, 0.0, abs(r - 0.855));

	// Dual counter-rotating geometric star polygon
	float star_r1 = 0.64 + 0.20 * cos(a1 * petals);
	float star_r2 = 0.58 + 0.18 * cos(a2 * petals + 3.14159 / petals);
	float star1 = smoothstep(0.04, 0.0, abs(r - star_r1));
	float star2 = smoothstep(0.035, 0.0, abs(r - star_r2));

	// Spokes and soft core glow
	float spokes = pow(abs(cos(a2 * petals * 0.5)), 22.0) * smoothstep(0.90, 0.45, r) * smoothstep(0.18, 0.35, r);
	float halo = exp(-r * 3.1) * 0.45;
	float pattern = clamp(outer_ring + inner_ring * 0.85 + runes * 0.65 + star1 * 0.9 + star2 * 0.7 + spokes * 0.55 + halo, 0.0, 2.2);

	vec3 col = mix(primary_color, accent_color, clamp(star1 + outer_ring * 0.55, 0.0, 1.0));
	ALBEDO = col * (1.15 + 0.35 * sin(clock_time * 3.5)) * intensity;
	ALPHA = clamp(pattern * 0.68 * intensity, 0.0, 0.95);
}
