// Cone-traced canopy/structure soft shadows, komorebi leaf-cluster dappling,
// RTAO & chlorophyll multi-bounce GI baked by tools/bake_light.py into
// canopy_probes.png (2048x2048 RGBA linear, 3.51x2.44 m texels).
//   R: height_above_ground (0..32 m)
//   G: sky_ao (24-azimuth ray-traced hemisphere visibility, 0.18..1.0)
//   B: material_tag (0.0=open, 0.25=solid masonry/rock, 0.85=leafy canopy)
//   A: sdf_dist (Euclidean metres to blocker height > 1.1 m, 0..96 m)
uniform sampler2D canopy_probes : filter_linear_mipmap, repeat_disable;

vec2 canopy_probe_uv(vec2 xz) {
	return (xz - vec2(-4600.0, -2900.0)) / vec2(7200.0, 5000.0);
}

vec4 canopy_gi_local(vec2 xz) {
	vec2 uv = canopy_probe_uv(xz);
	vec2 border = min(uv, 1.0 - uv);
	float inside = smoothstep(0.0, 0.015, min(border.x, border.y));
	if (inside <= 0.001) {
		return vec4(0.0, 1.0, 0.0, 96.0);
	}
	vec4 s = textureLod(canopy_probes, clamp(uv, vec2(0.00025), vec2(0.99975)), 0.0);
	vec4 val = vec4(s.r * 32.0, s.g, s.b, s.a * 96.0);
	return mix(vec4(0.0, 1.0, 0.0, 96.0), val, inside);
}

// Returns vec3(shadow_transmittance, chlorophyll_scatter, sky_ao).
// Zero screen-space artifacts, works identically on Android GLES 3.0, WebGL 2 & Desktop.
vec3 trace_canopy_ray(vec2 xz, vec3 key_dir, float quality, float leaf_dapple) {
	vec4 g0 = canopy_gi_local(xz);
	float sky_ao = g0.y;
	if (key_dir.y <= 0.025) {
		return vec3(1.0, 0.0, sky_ao);
	}
	vec2 horiz = key_dir.xz;
	float hlen = max(0.06, length(horiz));
	vec2 ray_xz = horiz / hlen;
	float tan_e = key_dir.y / hlen;

	bool g0_leaf = g0.z > 0.42;
	float overhead = smoothstep(1.8, 9.2, g0.x) * (g0_leaf ? 0.56 : 0.72);
	float max_hit = overhead;
	float chloro = g0_leaf ? smoothstep(1.6, 8.0, g0.x) * 0.52 : 0.0;

	int steps = (quality > 0.75) ? 8 : ((quality > 0.45) ? 6 : 4);
	float t = 1.05;
	for (int i = 0; i < 8; i++) {
		if (i >= steps) { break; }
		vec2 q = xz + ray_xz * t;
		vec4 p = canopy_gi_local(q);
		float ray_h = t * tan_e + 0.48;
		bool is_leaf = p.z > 0.42;
		bool is_solid = p.z > 0.12 && !is_leaf;
		float cone = is_solid ? (0.32 + t * 0.030) : (0.55 + t * 0.062);
		float hit = smoothstep(-cone, cone * 0.65, p.x - ray_h) * smoothstep(0.65, 2.0, p.x);
		if (hit > 0.001) {
			if (is_leaf) {
				// Sun-locked komorebi leaf-cluster dappling at the canopy intersection point.
				float cluster = 0.5
					+ 0.30 * sin(q.x * 0.85 + q.y * 0.62) * cos(q.x * 0.58 - q.y * 0.91)
					+ 0.20 * sin(q.x * 1.95 - q.y * 1.73);
				float fleck = smoothstep(0.24, 0.76, mix(cluster, leaf_dapple, 0.45));
				hit *= mix(0.42, 1.0, fleck);
				chloro = max(chloro, hit);
			}
			max_hit = max(max_hit, hit);
		}
		t += max(1.65 + t * 0.135, (p.w - 1.35) * 0.56);
		if (t > 135.0 || max_hit > 0.96) { break; }
	}
	return vec3(1.0 - 0.90 * clamp(max_hit, 0.0, 1.0), clamp(chloro, 0.0, 1.0), sky_ao);
}
