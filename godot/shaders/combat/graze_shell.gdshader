shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float opacity = 0.0;
uniform bool inside = false;

void fragment() {
	if (FRONT_FACING == inside) { discard; }
	float rim = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 2.8);
	ALBEDO = vec3(0.45, 0.78, 1.0);
	ALPHA = opacity * mix(0.013, inside ? 0.075 : 0.24, rim);
}
