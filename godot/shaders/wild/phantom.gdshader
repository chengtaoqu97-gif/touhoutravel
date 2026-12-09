shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled, specular_disabled;
// Tadpole-shaped phantom: a pale core trailing a long tail of drifting mist.
// UV.y runs from the head (0) to the tail tip (1). COLOR.b marks orbiting chill motes.
#include "res://shaders/wild/npr_common.gdshaderinc"
varying flat vec4 inst;
varying vec2 suv;
varying float mote;
varying vec2 corner;

void vertex() {
	inst = INSTANCE_CUSTOM;
	suv = UV;
	mote = COLOR.b;
	float seed = inst.y * 6.2832;
	if (COLOR.b > .5) {
		float a = TIME * .7 + COLOR.g * 6.2832 + seed;
		vec3 c = VERTEX;
		c = vec3(c.x * cos(a) - c.y * sin(a), c.x * sin(a) + c.y * cos(a), c.z + .08 * sin(TIME * 1.3 + COLOR.g * 9.0));
		mat3 to_local = inverse(mat3(MODEL_MATRIX));
		vec3 right = normalize(to_local * INV_VIEW_MATRIX[0].xyz);
		vec3 up = normalize(to_local * INV_VIEW_MATRIX[1].xyz);
		float s = .042 * (.6 + .4 * sin(TIME * 3.0 + COLOR.g * 17.0));
		VERTEX = c + (right * UV2.x + up * UV2.y) * s;
		corner = UV2;
	} else {
		float t = UV.y;
		float tail = smoothstep(.16, 1.0, t);
		float lag = clamp(inst.w, -1.0, 1.0);
		VERTEX.x += (sin(TIME * 2.4 + seed - t * 6.0) * .19 + lag * .34) * pow(tail, 1.5);
		VERTEX.y += sin(TIME * 1.8 + seed * 1.3 - t * 5.0) * .07 * tail;
		corner = vec2(0.0);
	}
}

void fragment() {
	float flash = fract(inst.x);
	if (mote > .5) {
		float d = length(corner);
		ALBEDO = vec3(.74, .95, 1.0) * 1.7;
		ALPHA = (1.0 - smoothstep(.15, 1.0, d)) * .85 * inst.z;
	} else {
		float t = suv.y;
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 e = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		float fres = pow(1.0 - abs(dot(n, e)), 2.0);
		float core = 1.0 - smoothstep(.10, .30, t);
		float mist = .5 + .5 * sin(suv.x * 18.85 + t * 9.0 - TIME * 1.6) * sin(suv.x * 12.566 - t * 13.0 + TIME * 1.1 + inst.y * 7.0);
		float trail = pow(1.0 - smoothstep(.2, 1.0, t), 1.25);
		float a = core * .62 + (1.0 - core) * (.12 + .22 * mist) * trail + fres * .22 * trail;
		vec3 col = mix(vec3(.56, .83, .92), vec3(.90, .98, 1.0), clamp(core * .8 + fres * .4, 0.0, 1.0)) * (1.05 + .75 * core);
		ALBEDO = mix(col, vec3(1.3), flash);
		ALPHA = clamp(a + flash * .3, 0.0, 1.0) * inst.z;
	}
}
