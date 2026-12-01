shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform float presence : hint_range(0.,1.) = 1.;
uniform float flash = 0.;
varying vec4 pigment;

void vertex() {
	pigment = COLOR;
}

void fragment() {
	// Use stable ordered coverage only during holstering. Metal still writes depth.
	ivec2 cell = ivec2(FRAGCOORD.xy) & ivec2(3);
	int rank = 4 * ((cell.x & 1) * 2 + ((cell.x ^ cell.y) & 1)) +
		((cell.x >> 1) & 1) * 2 + (((cell.x ^ cell.y) >> 1) & 1);
	if (presence < (float(rank) + 0.5) / 16.0) { discard; }
	ALBEDO = pigment.rgb;
	ROUGHNESS = 0.52;
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 2.4);
	EMISSION = pigment.rgb * (0.12 + 0.18 * rim + pigment.a * (0.93 + flash * 3.5));
}

void light() {
	float facing = max(dot(NORMAL, LIGHT), 0.0);
	float toon = 0.15 + 0.48 * smoothstep(0.02,0.17,facing) + 0.24 * smoothstep(0.60,0.72,facing);
	DIFFUSE_LIGHT += toon * ATTENUATION * LIGHT_COLOR / PI;
}
