shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, skip_vertex_transform;

// Inverted-hull dark ink outline synced with passers.gdshader villager gait.
void vertex() {
	vec3 gait = INSTANCE_CUSTOM.rgb * 2. - 1.;
	float sway = gait.x;
	float joint = abs(UV.x);
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	if (joint == 1.) {
		float weight = clamp((.86 - v.y) / .74, 0., 1.);
		v.z += mix(.24, .158, UV.y) * sway * sign(UV.x) * weight;
		v.y += .066 * max(gait.y * sign(UV.x), 0.) * weight;
	} else if (joint == 2.) {
		v.z -= .29 * sway * sign(UV.x) * (1.37 - v.y);
	} else if (joint == 3.) {
		float a = gait.z * .23;
		mat2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		n.xz = r * n.xz;
		v.xz = r * v.xz;
	} else if (joint == 4.) {
		v.z += sway * v.x * (.96 - v.y) * 1.25;
	}
	v.y += (.024 * gait.y * gait.y + .006 * gait.z) * smoothstep(.18, 1.28, v.y);
	v.x += .03 * sway * smoothstep(.1, 1.2, v.y);
	vec3 p = (MODELVIEW_MATRIX * vec4(v, 1.)).xyz;
	float depth = max(-p.z, .001);
	float ppm = VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]) * .5 / depth;
	float width = min(clamp(.42 + ppm * .00085, .45, 1.02) / ppm, .0048);
	width *= smoothstep(.2, .8, depth) * (1. - smoothstep(38., 66., depth));
	vec3 n_view = normalize(MODELVIEW_NORMAL_MATRIX * n);
	VERTEX = (p + n_view * width) * (1. + 1.05 * width / depth);
}

void fragment() {
	ALBEDO = vec3(.062, .052, .082);
}
