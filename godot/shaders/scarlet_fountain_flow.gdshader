shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled, depth_draw_never;

void fragment() {
	// UV.y travels with the water, not the viewer or the estate scale.
	float t = TIME * 2.28;
	float beads = pow(0.5 + 0.5 * sin(6.2831853 * (UV.y * 5.2 - t + UV.x)), 5.0);
	float glint = pow(0.5 + 0.5 * sin(6.2831853 * (UV.y * 11.0 - t * 1.4 + UV.x)), 7.0);
	ALBEDO = mix(vec3(0.19, 0.55, 0.62), vec3(0.77, 0.95, 0.93), clamp(beads + 0.26 * glint, 0., 1.));
	ALPHA = (0.25 + 0.63 * beads + 0.09 * glint) * smoothstep(0., 0.055, UV.y) *
		(1. - smoothstep(0.915, 1., UV.y));
}
