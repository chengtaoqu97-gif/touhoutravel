shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// Authentic Touhou Project counter-rotating starlight focus ring around Marisa's hitbox core.
// Rendered on a camera-facing quad centered at waist height (render_priority = 13).
uniform float spin = 0.0;
uniform float focus = 0.0;
uniform float graze_flash = 0.0;
uniform float opacity = 1.0;

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float r = length(q);
	if (r > 1.0) { discard; }
	float ang = atan(q.y, q.x);

	// 1. Inner exact-hitbox crimson-gold accent halo just outside the white-red core sphere
	float inner_ring = 1.0 - smoothstep(0.018, 0.052, abs(r - 0.36));

	// 2. Counter-rotating double square / 8-point Marisa star-octagram filigree
	float c1 = cos(spin * 0.65);
	float s1 = sin(spin * 0.65);
	vec2 q1 = mat2(vec2(c1, s1), vec2(-s1, c1)) * q;
	float sq1 = max(abs(q1.x), abs(q1.y));
	float oct1 = 1.0 - smoothstep(0.014, 0.044, abs(sq1 - 0.44));

	float c2 = cos(-spin * 0.65 + 0.785398);
	float s2 = sin(-spin * 0.65 + 0.785398);
	vec2 q2 = mat2(vec2(c2, s2), vec2(-s2, c2)) * q;
	float sq2 = max(abs(q2.x), abs(q2.y));
	float oct2 = 1.0 - smoothstep(0.014, 0.044, abs(sq2 - 0.44));
	float octagram = max(oct1, oct2) * (0.28 + 0.72 * focus);

	// 3. Outer rotating Touhou magic ring with 12 delicate rune ticks + 4 bright star tips
	float outer_ring = 1.0 - smoothstep(0.016, 0.046, abs(r - 0.78));
	float ticks = step(0.80, abs(cos((ang + spin * 0.9) * 6.0))) * (1.0 - smoothstep(0.025, 0.075, abs(r - 0.78)));

	// 4 rotating starlight diamond sparks orbiting the outer ring
	float star_ang = ang - spin * 1.15;
	float star_wave = pow(max(0.0, cos(star_ang * 2.0)), 14.0) + pow(max(0.0, sin(star_ang * 2.0)), 14.0);
	float star_sparks = star_wave * (1.0 - smoothstep(0.02, 0.13, abs(r - 0.78))) * (0.45 + 0.55 * focus);

	// 4. Crisp dark-ink backing right behind the outer ring so gold lines pop over bright clouds/water
	float dark_back = (1.0 - smoothstep(0.046, 0.095, abs(r - 0.78))) * (1.0 - outer_ring) * (0.25 + 0.35 * focus);

	// 5. Electric golden-cyan shockwave expanding outward when Marisa grazes a bullet
	float g_r = mix(0.36, 0.96, 1.0 - graze_flash);
	float g_ring = (1.0 - smoothstep(0.02, 0.10, abs(r - g_r))) * graze_flash;

	vec3 rose = vec3(1.0, 0.38, 0.54);
	vec3 gold = vec3(1.0, 0.90, 0.52);
	vec3 cyan = vec3(0.58, 0.96, 1.0);
	vec3 hot_white = vec3(1.55, 1.50, 1.40);

	vec3 col = mix(rose, gold, 0.48 + 0.38 * focus);
	col = mix(col, mix(gold, cyan, 0.35), outer_ring * 0.6 + octagram * 0.5);
	col = mix(col, hot_white, clamp(star_sparks * 0.85 + g_ring * 0.75 + ticks * 0.45, 0.0, 1.0));
	col = mix(col, vec3(0.04, 0.04, 0.10), dark_back * 0.72);
	col += vec3(0.38, 0.32, 0.16) * graze_flash;

	float body_a = inner_ring * (0.55 + 0.35 * focus)
		+ octagram * 0.58
		+ outer_ring * (0.52 + 0.42 * focus)
		+ ticks * (0.36 + 0.34 * focus)
		+ star_sparks * 0.85
		+ g_ring * 0.95
		+ dark_back * 0.42;
	float a = clamp(body_a, 0.0, 1.0) * opacity * (0.68 + 0.32 * focus + 0.32 * graze_flash);
	if (a < 0.01) { discard; }
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 0.96);
}
