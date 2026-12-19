shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float reach = 30.0;
uniform float radius = 0.15;
uniform float spell = 0.0;
uniform float clock_time = 0.0;
uniform float energy = 1.0;

varying float axial;
varying vec2 radial;

void vertex() {
	float t = UV.y;
	axial = t * t * reach;
	radial = VERTEX.xy;
	float flare = 1.0 - exp(-axial / mix(0.35, 2.2, spell));
	float pulse = 1.0 + (0.04 + spell * 0.075) * sin(axial * 1.4 - clock_time * 28.0);
	float r = mix(0.05, radius * mix(0.58, 0.60, spell), flare) * pulse;
	VERTEX.xy *= r;
	VERTEX.z = -axial;
}

void fragment() {
	float facing = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
	float core_mask = smoothstep(0.06, 0.68, facing);
	float streak = 0.86 + 0.16 * sin(axial * 2.8 - clock_time * 34.0 + atan(radial.y, radial.x) * 4.0)
		+ 0.08 * sin(axial * 5.2 + clock_time * 42.0 - atan(radial.y, radial.x) * 6.0);
	vec3 laser_tint = mix(vec3(1.6, 2.6, 3.2), vec3(3.4, 3.1, 2.5), core_mask) * streak;
	vec3 spark_tint = mix(vec3(3.2, 2.6, 1.65), vec3(4.2, 4.0, 3.6), core_mask) * streak;
	ALBEDO = mix(laser_tint, spark_tint, spell);
	ALPHA = energy * smoothstep(0.02, 0.30, facing) * 0.98;
}
