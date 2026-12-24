shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float opacity = 0.0;
uniform bool inside = false;
uniform float focus = 0.0;
uniform float graze_flash = 0.0;
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	if (FRONT_FACING == inside) { discard; }
	float ndv = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.35);
	float eq = exp(-abs(local_pos.y) * 5.2);
	float scan = pow(max(0.0, sin(local_pos.y * 9.0 - TIME * 4.5)), 8.0) * (0.28 + 0.72 * graze_flash);
	float star_shimmer = 0.5 + 0.5 * sin(atan(local_pos.z, local_pos.x) * 8.0 + TIME * 3.2);
	vec3 cyan = vec3(0.42, 0.86, 1.0);
	vec3 gold = vec3(1.0, 0.90, 0.50);
	vec3 violet = vec3(0.76, 0.62, 1.0);
	vec3 base_col = mix(cyan, mix(gold, violet, 0.25 * star_shimmer), clamp(focus * 0.45 + graze_flash * 0.85, 0.0, 1.0));
	ALBEDO = base_col + vec3(0.55, 0.48, 0.28) * (graze_flash + scan * 0.45);
	float base_a = mix(0.012, inside ? 0.09 : 0.30, rim) + eq * (0.04 + 0.08 * focus) + scan * 0.14;
	ALPHA = clamp((opacity * (1.0 + 0.38 * focus) + graze_flash * 0.52) * base_a, 0.0, 0.74);
}
