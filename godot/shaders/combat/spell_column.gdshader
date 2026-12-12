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
	float braid = smoothstep(0.68, 0.98, helix1) + 0.65 * smoothstep(0.75, 0.99, helix2);
	float saw = abs(fract(axial * 0.32 - clock_time * 4.2 + a * 0.318 + 0.10 * sin(a * 8.0)) - 0.5);
	float jag = 1.0 - smoothstep(0.02, 0.11, saw);
	vec3 rainbow = 0.54 + 0.46 * cos(a * 1.5 + axial * 0.16 - clock_time * 3.2 + vec3(0.0, 2.094, 4.189));
	vec3 laser_col = mix(vec3(0.32, 0.96, 1.0), vec3(1.0, 0.78, 0.25), helix1);
	vec3 spark_col = mix(vec3(1.0, 0.82, 0.32), rainbow * 1.45, 0.82);
	vec3 base = mix(laser_col, spark_col, spell);
	float end_fade = 1.0 - smoothstep(reach - 1.5, reach + 0.1, axial);
	ALBEDO = base * (0.62 + 0.95 * rim + 0.85 * braid + 0.55 * jag) * mix(1.0, 1.35, spell);
	ALPHA = energy * end_fade * clamp(0.28 + 0.52 * rim + 0.28 * braid + 0.18 * jag, 0.0, 0.95);
}
