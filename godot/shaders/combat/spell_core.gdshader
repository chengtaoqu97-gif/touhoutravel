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
	float pulse = 1.0 + spell * 0.06 * sin(axial * 1.4 - clock_time * 26.0);
	float r = mix(0.04, radius * mix(0.55, 0.56, spell), flare) * pulse;
	VERTEX.xy *= r;
	VERTEX.z = -axial;
}

void fragment() {
	float facing = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
	float core_mask = smoothstep(0.08, 0.72, facing);
	float streak = 0.88 + 0.12 * sin(axial * 2.8 - clock_time * 32.0 + atan(radial.y, radial.x) * 4.0);
	vec3 laser_tint = mix(vec3(1.5, 2.4, 2.8), vec3(2.8, 2.6, 2.1), core_mask);
	vec3 spark_tint = mix(vec3(2.8, 2.35, 1.55), vec3(3.8, 3.6, 3.25), core_mask) * streak;
	ALBEDO = mix(laser_tint, spark_tint, spell);
	ALPHA = energy * smoothstep(0.02, 0.35, facing) * 0.96;
}
