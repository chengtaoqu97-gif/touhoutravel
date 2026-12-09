shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, specular_disabled;
// Three additive Fresnel shells around the kedama core make the soft glowing fuzz.
#include "res://shaders/wild/npr_common.gdshaderinc"
varying flat vec4 inst;
varying vec3 strand;
varying float layer;

vec3 coat(float v) {
	int i = int(floor(v + .001));
	if (i == 1) return vec3(1.0, .82, .52);
	if (i == 2) return vec3(1.0, .76, .83);
	return vec3(1.0, .96, .90);
}

void vertex() {
	inst = INSTANCE_CUSTOM;
	layer = COLOR.r;
	strand = NORMAL;
	float t = TIME * .9 + inst.y * 20.0;
	float wave = sin(NORMAL.x * 7.1 + t) * sin(NORMAL.y * 6.3 - t * .7) * sin(NORMAL.z * 5.9 + t * 1.3);
	// Static per-vertex tufts break the silhouette; the slow wave keeps it breathing.
	float tuft = fract(sin(dot(NORMAL, vec3(12.9898, 78.233, 45.164))) * 43758.5453);
	VERTEX += NORMAL * (.018 * wave * (1.0 + layer) + .045 * layer * (tuft - .35) + .010 * sin(dot(NORMAL, vec3(9.0, 4.0, 7.0)) + t * 2.0));
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 e = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float fres = 1.0 - abs(dot(n, e));
	float strands = .5 + .5 * sin(strand.x * 41.0 + strand.y * 23.0) * sin(strand.y * 37.0 - strand.z * 29.0 + layer * 5.0);
	// Densest just inside the outline, thinning to nothing at the silhouette itself.
	float a = smoothstep(.05, .55, fres) * (1.0 - smoothstep(.62, .98, fres)) * (1.0 - layer * .45) * (.30 + .70 * strands);
	ALBEDO = coat(inst.x) * (.45 + .35 * npr_exposure()) + vec3(fract(inst.x) * .6);
	ALPHA = clamp(a * .34, 0.0, 1.0) * inst.z;
}
