shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
void fragment() {
	float broad = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.3);
	float envelope = smoothstep(.01, .25, UV.y) * (1.0-smoothstep(.65, 1.0, UV.y));
	float grain = .88 + .12 * cos(UV.x * 47.1239);
	ALBEDO = vec3(.53,.66,.94);
	ALPHA = broad * envelope * grain * .056;
}
