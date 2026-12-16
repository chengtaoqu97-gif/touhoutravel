shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 ink_color : source_color = vec4(0.38, 0.25, 0.40, 1.0);
uniform float width_m : hint_range(0.0, 0.005, 0.00005) = 0.00085;

void vertex() {
	// Keep the pass in the same skinned mesh; do not add or modify vertices.
	VERTEX += normalize(NORMAL) * width_m;
}

void fragment() {
	ALBEDO = ink_color.rgb;
}

