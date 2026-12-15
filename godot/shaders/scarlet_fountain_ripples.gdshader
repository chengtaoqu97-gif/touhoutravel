shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled, depth_draw_never;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	float angle = atan(p.y, p.x);
	float wave = radius * 4.7 - TIME * 1.13 + sin(angle * 7.0 + TIME * 0.78) * 0.11;
	float crest = pow(0.5 + 0.5 * cos(wave * 6.2831853), 13.0);
	float striation = 0.64 + 0.36 * sin(angle * 9.0 + radius * 8.0 - TIME);
	float fade = (1. - smoothstep(0.68, 0.99, radius)) * smoothstep(0.12, 0.34, radius);
	ALBEDO = vec3(0.66, 0.87, 0.86);
	ALPHA = crest * striation * fade * 0.49;
}
