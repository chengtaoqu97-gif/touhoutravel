shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
// Drawn as material_overlay on a struck boss for a few frames.
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint = vec3(1.0, 0.92, 0.86);
void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 1.6);
	ALBEDO = tint * amount * (0.55 + 0.9 * rim);
}
