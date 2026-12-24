shader_type canvas_item;

uniform vec2 center_uv = vec2(0.5, 0.5);
uniform float radius_uv_y = 0.16;
uniform float aspect = 1.777;
uniform float darkness = 0.0;
uniform float clock_time = 0.0;

void fragment() {
	// Aspect-corrected distance from Marisa's projected screen position (1.0 = 1m).
	vec2 delta = (UV - center_uv) * vec2(aspect, 1.0);
	float ang = atan(delta.y, delta.x);
	float ripple = 0.045 * sin(ang * 5.0 + clock_time * 2.4) + 0.030 * cos(ang * 9.0 - clock_time * 3.1);
	float dist_m = length(delta) / max(0.001, radius_uv_y) + ripple;

	// Playable Touhou Twilight Veil:
	//   0..1.75m: clear around Marisa's hitbox & dodging circle
	//   1.75..4.4m: atmospheric violet twilight where incoming bullets & reading reticles remain discernible
	//   >4.4m: deep nocturnal veil preserving Rumia's iconic darkness without unfair 68ms blind hits!
	float inner_grad = smoothstep(1.10, 3.85, dist_m);
	float outer_grad = smoothstep(3.40, 5.40, dist_m);
	float rim = smoothstep(1.35, 2.85, dist_m) * (1.0 - smoothstep(2.85, 4.40, dist_m));
	vec3 col = mix(vec3(0.014, 0.008, 0.028), vec3(0.14, 0.045, 0.24), rim * 0.72);
	float veil = mix(inner_grad * 0.76, 0.92, outer_grad);
	float alpha = clamp(veil * darkness, 0.0, 0.92);
	COLOR = vec4(col, alpha);
}
