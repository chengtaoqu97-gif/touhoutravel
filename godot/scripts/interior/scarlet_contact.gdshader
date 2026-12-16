shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 shade : source_color = vec3(.075,.036,.052);
void fragment() {
	vec2 off = (UV - .5) * 2.0;
	float edge = max(0.0, 1.0 - dot(off, off));
	ALBEDO = shade;
	ALPHA = edge * edge * .285;
}
