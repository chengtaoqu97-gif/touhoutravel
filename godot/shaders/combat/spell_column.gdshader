shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float reach = 30.0;
uniform float radius = 0.15;
uniform float spell = 0.0;
uniform float shell = 1.0;
uniform float clock_time = 0.0;
uniform float energy = 1.0;

varying float axial;
varying vec2 radial;

void vertex() {
	float t = UV.y;
	axial = t * t * reach;
	radial = VERTEX.xy;
	float flare = 1.0 - exp(-axial / mix(0.42, 2.6, spell));
	float angular = UV.x * TAU;
	float ripple = 1.0 + (0.045 * sin(axial * 1.9 - clock_time * 24.0 + angular * 3.0)
		+ 0.028 * sin(axial * 3.6 - clock_time * 34.0 - angular * 5.0)) * mix(0.35, 1.0, spell);
	VERTEX.xy *= mix(0.055, radius * 1.12, flare) * ripple;
	VERTEX.z = -axial;
}

void fragment() {
	vec2 n = normalize(radial);
	float a = atan(n.y, n.x);
	float facing = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - facing, 0.75);
	float helix1 = 0.5 + 0.5 * sin(a * 4.0 + axial * 0.85 - clock_time * 18.0);
	float helix2 = 0.5 + 0.5 * sin(-a * 6.0 + axial * 1.35 - clock_time * 24.0);
	float helix3 = 0.5 + 0.5 * sin(a * 8.0 - axial * 0.65 - clock_time * 30.0);
	float braid = smoothstep(0.64, 0.96, helix1) + 0.72 * smoothstep(0.70, 0.98, helix2) + 0.58 * smoothstep(0.76, 0.99, helix3);
	float saw = abs(fract(axial * 0.32 - clock_time * 4.2 + a * 0.318 + 0.12 * sin(a * 8.0)) - 0.5);
	float jag = 1.0 - smoothstep(0.018, 0.12, saw);
	float arc_bolt = 1.0 - smoothstep(0.008, 0.045, abs(fract(axial * 0.55 - clock_time * 7.5 - a * 0.477 + 0.18 * sin(axial * 1.7 + a * 5.0)) - 0.5));
	vec3 rainbow = 0.55 + 0.45 * cos(a * 1.5 + axial * 0.18 - clock_time * 3.8 + vec3(0.0, 2.094, 4.189));
	vec3 laser_col = mix(vec3(0.32, 0.98, 1.0), vec3(1.0, 0.82, 0.28), helix1 * 0.65 + helix3 * 0.35);
	vec3 spark_col = mix(vec3(1.0, 0.84, 0.36), rainbow * 1.65, 0.86);
	vec3 base = mix(laser_col, spark_col, spell);
	float end_fade = 1.0 - smoothstep(reach - 1.5, reach + 0.1, axial);
	ALBEDO = base * (0.72 + 1.05 * rim + 0.92 * braid + 0.68 * jag) * mix(1.12, 1.48, spell)
		+ vec3(1.4, 1.7, 2.2) * (0.75 * arc_bolt);
	ALPHA = energy * end_fade * clamp(0.32 + 0.54 * rim + 0.30 * braid + 0.22 * jag + 0.25 * arc_bolt, 0.0, 0.98);
}
