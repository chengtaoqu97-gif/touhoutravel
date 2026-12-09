shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// Faint light column above an unclaimed drop. The quad turns about world up.
varying flat vec4 inst;
varying vec2 puv;

void vertex() {
	inst = INSTANCE_CUSTOM;
	puv = UV;
	vec3 centre = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 up = (MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float across = length((MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	vec3 side = normalize(cross(up, centre) + vec3(.0001, 0.0, 0.0)) * across;
	VERTEX = centre + side * VERTEX.x + up * VERTEX.y;
}

vec3 tint(int k) {
	if (k == 3) return vec3(.40, 1.0, .58);
	if (k == 4) return vec3(1.0, .72, .42);
	if (k == 5) return vec3(1.0, .95, .85);
	if (k == 6) return vec3(1.0, .70, .22);
	return vec3(.55, .88, 1.0);
}

void fragment() {
	float core = 1.0 - smoothstep(0.0, .5, abs(puv.x - .5));
	float height = pow(1.0 - puv.y, 1.3) * smoothstep(0.0, .12, puv.y);
	ALBEDO = tint(int(round(inst.x)));
	ALPHA = core * core * height * .55 * inst.z;
}
