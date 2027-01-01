shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, skip_vertex_transform;

// Skinned in the same draw list as the colour pass, including facial morphs.
// Measure width in screen space. Both near portraits and the chase camera
// need a crisp black anime ink contour without distant strands turning noisy.
uniform float weight = 1.;
uniform bool fine_strands = false;
uniform bool use_smooth_normal = false;
varying float distance_fade;
uniform vec3 ink : source_color = vec3(.018, .015, .024);

void vertex() {
	vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX, 1.)).xyz;
	float depth = max(-p.z, .001);
	float ppm = VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]) * .5 / depth;
	float mask = use_smooth_normal ? COLOR.a : 1.0;
	float width = min(clamp(.96 + ppm * .0028, 1.18, 2.95) * weight * mask / ppm, .0125);
	distance_fade = fine_strands ? 1. - smoothstep(140., 620., ppm) : 0.;
	width *= smoothstep(.08, .32, depth);
	vec3 n_local = NORMAL;
	if (use_smooth_normal) {
		vec3 unpacked = COLOR.rgb * 2.0 - 1.0;
		float len2 = dot(unpacked, unpacked);
		if (len2 > 0.01) {
			n_local = unpacked * inversesqrt(len2);
		}
	}
	vec3 n_view = normalize(MODELVIEW_NORMAL_MATRIX * n_local);
	// Bias gently along the viewing ray to keep the ink contour strictly behind the lit pass.
	VERTEX = (p + n_view * width) * (1. + 1.15 * width / depth);
}

void fragment() {
	// Soften contrast slightly only on sub-pixel hair strand tips far from camera.
	ALBEDO = mix(ink, vec3(.14, .085, .048), distance_fade * .72);
}
