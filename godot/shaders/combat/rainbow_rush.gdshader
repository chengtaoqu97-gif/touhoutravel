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
		VERTEX.xy *= mix(0.103, 0.125, star) * near_mask;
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
	float glint = pow(max(dot(NORMAL, normalize(VIEW + vec3(-0.36, 0.55, 0.70))), 0.0), 9.0);
	float lit = 0.54 + 0.45 * key + 0.10 * face;
	vec3 edge = mix(tint, vec3(0.83, 0.95, 1.0), 0.20);
	if (form.y > 0.5) {
		float t = local_ink.z;
		// A prismatic jet, faceted around the real flight direction.
		float band = 1.0 - smoothstep(0.03, 0.24, abs(t - 0.28));
		float falloff = (1.0 - t) * smoothstep(0.32, 1.05, -VERTEX.z);
		ALBEDO = tint * (0.62 + 0.26 * key + 0.11 * band);
		EMISSION = tint * (0.28 + 0.28 * band) * falloff;
		ALPHA = form.z * falloff * (0.48 + 0.22 * face);
	} else {
		float rim = 1.0 - smoothstep(0.07, 0.52, face);
		// The orb's refractive belt fades to small poles. On stars the lighting
		// is carried by planar bevels with a contrasting central facet.
		float belt = (1.0 - smoothstep(0.065, 0.17, abs(local_ink.z + local_ink.x * 0.35))) * (1.0 - form.x);
		float prism = (1.0 - smoothstep(0.22, 0.78, length(local_ink.xy))) * form.x;
		ALBEDO = mix(tint * lit, edge, 0.50 * rim + 0.38 * prism + 0.22 * belt);
		EMISSION = tint * (0.23 + 0.24 * form.w + 0.45 * rim + 0.27 * glint)
			+ edge * (0.54 * glint + 0.17 * belt);
		ALPHA = form.z;
	}
}
