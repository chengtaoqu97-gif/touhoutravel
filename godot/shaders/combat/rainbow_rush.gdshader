shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, fog_disabled, shadows_disabled;

varying flat vec3 tint;
varying flat vec4 form;
varying vec3 local_ink;

vec3 decode_octahedron(vec2 encoded) {
	vec2 a = encoded * 2.0 - 1.0;
	vec3 n = vec3(a, 1.0 - abs(a.x) - abs(a.y));
	float fold = clamp(-n.z, 0.0, 1.0);
	n.xy += mix(vec2(fold), vec2(-fold), step(vec2(0.0), n.xy));
	return normalize(n);
}

void vertex() {
	tint = COLOR.rgb;
	float star = INSTANCE_CUSTOM.r;
	float tail = UV.y;
	float roll = INSTANCE_CUSTOM.g * 6.2831853;
	float depth = -MODELVIEW_MATRIX[3].z;
	// Reduce the projected size (not just opacity) during near-camera passes.
	// That prevents stacks of large faces filling the screen with post glow.
	float near_mask = smoothstep(0.57, 1.62, depth);
	form = vec4(star, tail, near_mask * INSTANCE_CUSTOM.a, sin(roll) * 0.5 + 0.5);
	if (tail > 0.5) {
		local_ink = vec3(VERTEX.xy, UV.x);
		VERTEX.xy *= mix(0.145, 0.175, star) * (1.0 - 0.55 * UV.x) * near_mask;
		VERTEX.z = UV.x * INSTANCE_CUSTOM.b;
	} else {
		vec2 axis = vec2(cos(roll), sin(roll));
		mat2 rotation = mat2(axis, vec2(-axis.y, axis.x));
		NORMAL = mix(NORMAL, decode_octahedron(UV2), star);
		NORMAL.xy = rotation * NORMAL.xy;
		VERTEX.xy *= mix(1.0, UV.x, star);
		local_ink = VERTEX;
		VERTEX.xy = rotation * VERTEX.xy;
		VERTEX.z *= mix(0.96, 0.57, star);
		VERTEX *= near_mask * mix(0.285, 0.375, star);
	}
}

void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float key = clamp(dot(NORMAL, vec3(-0.51, 0.66, 0.55)), 0.0, 1.0);
	float glint = pow(max(dot(NORMAL, normalize(VIEW + vec3(-0.36, 0.55, 0.70))), 0.0), 8.0);
	float lit = 0.68 + 0.52 * key + 0.16 * face;
	vec3 edge = mix(tint, vec3(0.92, 0.98, 1.0), 0.42);
	if (form.y > 0.5) {
		float t = local_ink.z;
		// A prismatic jet, faceted around the real flight direction.
		float band = 1.0 - smoothstep(0.02, 0.26, abs(t - 0.22));
		float shimmer = 0.8 + 0.2 * sin(t * 18.0 - TIME * 22.0);
		float falloff = pow(max(1.0 - t, 0.0), 1.15) * smoothstep(0.26, 0.96, -VERTEX.z);
		vec3 core_jet = mix(tint * 1.35, vec3(1.15, 1.08, 1.0), 0.42 * (1.0 - t));
		ALBEDO = core_jet * (0.78 + 0.28 * key + 0.22 * band);
		EMISSION = (tint * (0.75 + 0.72 * band) + vec3(0.95, 0.97, 1.0) * (0.35 * band)) * falloff * shimmer;
		ALPHA = form.z * falloff * (0.72 + 0.24 * face);
	} else {
		float rim = 1.0 - smoothstep(0.05, 0.58, face);
		// The orb's refractive belt fades to small poles. On stars the lighting
		// is carried by planar bevels with a contrasting central facet.
		float belt = (1.0 - smoothstep(0.06, 0.19, abs(local_ink.z + local_ink.x * 0.35))) * (1.0 - form.x);
		float prism = (1.0 - smoothstep(0.18, 0.80, length(local_ink.xy))) * form.x;
		vec3 rainbow_rim = mix(edge, tint.gbr * 1.25 + vec3(0.15), 0.32 * rim);
		ALBEDO = mix(tint * lit, rainbow_rim, 0.58 * rim + 0.48 * prism + 0.28 * belt);
		EMISSION = tint * (0.52 + 0.36 * form.w + 0.88 * rim + 0.52 * glint)
			+ rainbow_rim * (0.85 * glint + 0.35 * belt + 0.28 * prism);
		ALPHA = form.z;
	}
}
