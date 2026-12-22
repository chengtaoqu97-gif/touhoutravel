shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, skip_vertex_transform;

// Skinned in the same draw list as the colour pass, including facial morphs.
// Measure width in screen space. Both near portraits and the chase camera
// need a readable line, but a distant strand must not turn into a black band.
uniform float weight = 1.;
uniform bool fine_strands = false;
varying float distance_fade;
uniform vec3 ink : source_color = vec3(.073, .060, .091);

void vertex() {
	vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX, 1.)).xyz;
	float depth = max(-p.z, .001);
	float ppm = VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]) * .5 / depth;
	float width = min(clamp(.59 + ppm * .0020, .64, 2.25) * weight / ppm, .008);
	distance_fade = fine_strands ? 1. - smoothstep(150.,680.,ppm) : 0.;
	width *= smoothstep(.08, .32, depth);
	// Bias along the viewing ray to keep the line below the colour pass.
	VERTEX = (p + MODELVIEW_NORMAL_MATRIX * NORMAL * width) * (1. + 1.3 * width / depth);
}

void fragment() {
	// Reduce contrast at sub-pixel strand tips to avoid crawling dots.
	ALBEDO = mix(ink, vec3(.27,.14,.067), distance_fade);
}
