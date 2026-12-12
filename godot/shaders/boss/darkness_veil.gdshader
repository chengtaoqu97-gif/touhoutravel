shader_type spatial;
render_mode unshaded, blend_mix, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform float darkness = 0.0;
uniform float clock_time = 0.0;
uniform vec3 player_pos = vec3(0.0);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Rendered on an inverted sphere centered at the player with radius 1.15m.
	// Everything outside 1.0m from Marisa is occluded by pitch-black twilight darkness.
	float shimmer = 0.03 * sin(world_pos.x * 4.0 + clock_time * 3.0) * cos(world_pos.z * 4.0 - clock_time * 2.5);
	ALBEDO = vec3(0.015, 0.008, 0.028) + vec3(0.012, 0.005, 0.024) * shimmer;
	ALPHA = clamp(darkness * 0.975, 0.0, 0.985);
}
