shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, skip_vertex_transform;

global uniform float genso_daylight;

// Mainstream anime-game delicate color-harmonized micro-ink contour.
// Measured in screen space so portraits stay hairline-fine (~0.5–1.0 px)
// and chase-camera silhouettes read cleanly without heavy black marker bloat.
uniform float weight = 1.;
uniform bool fine_strands = false;
uniform bool use_smooth_normal = false;
uniform bool has_paint = false;
uniform sampler2D paint : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tint_mix = 0.80;
uniform vec3 ink : source_color = vec3(.048, .038, .068);
varying float distance_fade;

void vertex() {
	vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX, 1.)).xyz;
	float depth = max(-p.z, .001);
	float ppm = VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]) * .5 / depth;
	float mask = use_smooth_normal ? COLOR.a : 1.0;
	// Reduce high-contrast subpixel gaps at chase distance.
	float dist_taper = smoothstep(55.0, 190.0, ppm);
	float px_width = clamp(0.42 + ppm * 0.00088, 0.46, 1.08) * weight * mask * mix(0.62, 1.0, dist_taper);
	float resolved_width = max(px_width, mix(.61,.76,dist_taper) * mask);
	float width = min(resolved_width / ppm, 0.0046);
	distance_fade = fine_strands ? 1. - smoothstep(130., 560., ppm) : (1. - smoothstep(90., 320., ppm)) * 0.35;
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
	VERTEX = (p + n_view * width) * (1. + 1.05 * width / depth);
}

void fragment() {
	vec3 base = has_paint ? texture(paint, UV).rgb * tint.rgb : tint.rgb;
	float value = dot(base, vec3(0.25, 0.60, 0.15));
	float maxc = max(base.r, max(base.g, base.b));
	float minc = min(base.r, min(base.g, base.b));
	float sat = (maxc - minc) / max(maxc, 0.001);

	// Harmonized anime colored ink: warm rosy-brown on skin, warm umber on blonde hair,
	// soft slate-lavender on white lace/apron, deep velvety indigo on dark cloth.
	vec3 chroma_ink = pow(max(base, vec3(0.03)), vec3(1.42)) * 0.34 + vec3(0.022, 0.018, 0.038);
	float is_skin = smoothstep(0.38, 0.62, value) * smoothstep(1.06, 1.24, base.r / max(base.b, 0.02)) * (1.0 - smoothstep(0.40, 0.56, sat));
	float is_white = smoothstep(0.50, 0.72, value) * (1.0 - smoothstep(0.14, 0.28, sat));

	vec3 skin_ink = mix(base * vec3(0.44, 0.25, 0.23), vec3(0.32, 0.16, 0.14), 0.45);
	vec3 lace_ink = base * vec3(0.30, 0.27, 0.38);
	vec3 hair_ink = pow(max(base, vec3(0.04)), vec3(1.30)) * vec3(0.36, 0.22, 0.12);

	vec3 target = chroma_ink;
	target = mix(target, lace_ink, is_white * 0.85);
	target = mix(target, skin_ink, is_skin * 0.90);
	if (fine_strands) {
		target = mix(target, hair_ink, 0.85);
	}
	vec3 line_col = mix(ink, target, tint_mix);
	// Soften slightly on distant sub-pixel strands and match night/dusk exposure naturally.
	line_col = mix(line_col, base * .80, distance_fade * .68);
	line_col *= mix(0.52, 1.0, genso_daylight);
	ALBEDO = line_col;
}
