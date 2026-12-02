shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;

uniform float beam_length = 30.0;
uniform float clock_time = 0.0;
uniform float energy = 0.0;
varying float axial;

void vertex() {
	axial = UV.y * UV.y * beam_length;
	VERTEX.xy *= mix(0.04, 1.94, smoothstep(0.0, 6.0, axial));
	VERTEX.z = -axial;
}

void fragment() {
	float facing = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
	float core = smoothstep(0.36, 0.81, facing);
	float band = 1.0 - smoothstep(0.06, 0.16, abs(fract(axial * 0.28 - clock_time * 4.0) - 0.5));
	vec3 iris = 0.61 + 0.39 * cos(TAU * UV.x + axial * 0.15 - clock_time * 2.0 + vec3(0.0, 2.094, 4.189));
	vec3 rim = mix(vec3(1.0, 0.72, 0.26), iris, 0.64);
	ALBEDO = mix(rim * (1.0 + 0.60 * band), vec3(2.75, 2.46, 2.12), core);
	ALPHA = energy * smoothstep(0.0, 0.26, facing) * (0.64 + 0.34 * core);
}
