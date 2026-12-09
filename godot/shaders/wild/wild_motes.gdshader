shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
// Petal light and sparkles. x kind (0 gold petal, 1 white star, 2 chill blue, 3 fluff), y seed, z life.
varying flat vec4 inst;
varying vec2 corner;

void vertex() {
	inst = INSTANCE_CUSTOM;
	corner = VERTEX.xy;
	vec3 centre = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float size = length((MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	float a = inst.y * 6.2832 + TIME * (inst.y - .5) * 3.0;
	vec2 c = vec2(corner.x * cos(a) - corner.y * sin(a), corner.x * sin(a) + corner.y * cos(a));
	VERTEX = centre + vec3(c * size, 0.0);
}

void fragment() {
	int k = int(round(inst.x));
	vec2 p = corner;
	float shape;
	vec3 col;
	if (k == 0) {
		shape = 1.0 - smoothstep(.35, 1.0, length(p * vec2(2.2, 1.0)));
		col = vec3(1.0, .80, .30) * 1.6;
	} else if (k == 1) {
		float star = min(abs(p.x), abs(p.y));
		shape = (1.0 - smoothstep(.0, .18, star)) * (1.0 - smoothstep(.3, 1.0, length(p))) + (1.0 - smoothstep(0.0, .45, length(p)));
		col = vec3(1.0, .97, .90) * 1.4;
	} else if (k == 2) {
		shape = 1.0 - smoothstep(.1, 1.0, length(p));
		col = vec3(.62, .90, 1.0) * 1.4;
	} else {
		shape = 1.0 - smoothstep(.2, 1.0, length(p));
		col = vec3(1.0, .93, .88) * 1.1;
	}
	ALBEDO = col;
	ALPHA = clamp(shape, 0.0, 1.0) * (1.0 - inst.z) * .9;
}
