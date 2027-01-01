shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, specular_disabled;
// Inverted-hull contour drawn as the toon body's next pass. Width grows a little with
// distance so the silhouette stays readable without thickening close-ups.
#include "res://shaders/wild/npr_common.gdshaderinc"
uniform bool lift_mode = false;
uniform float width = .0048;
varying flat vec4 inst;
varying vec4 paint;

void vertex() {
	inst = INSTANCE_CUSTOM;
	paint = COLOR;
	vec3 v = npr_deform(VERTEX, COLOR, INSTANCE_CUSTOM, TIME, lift_mode);
	float dist = length((MODELVIEW_MATRIX * vec4(v, 1.0)).xyz);
	VERTEX = v + NORMAL * width * COLOR.a * clamp(.65 + dist * .038, .65, 1.65);
}

void fragment() {
	if (paint.a < .01 || npr_ign(FRAGCOORD.xy) > inst.z) discard;
	vec3 tinted = pow(max(paint.rgb, vec3(.03)), vec3(1.4)) * .30 + vec3(.026, .022, .042);
	ALBEDO = mix(vec3(.048, .038, .065), tinted, .72) * npr_exposure();
}
