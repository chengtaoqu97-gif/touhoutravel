shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, specular_disabled;
// Body of a wild fairy: two-tone cel with a warm terminator and backlit rim.
#include "res://shaders/wild/npr_common.gdshaderinc"
uniform bool lift_mode = false;
varying flat vec4 inst;
varying vec4 paint;
varying vec2 disc;

void vertex() {
	inst = INSTANCE_CUSTOM;
	paint = COLOR;
	disc = UV;
	VERTEX = npr_deform(VERTEX, COLOR, INSTANCE_CUSTOM, TIME, lift_mode);
}

void fragment() {
	if (npr_ign(FRAGCOORD.xy) > inst.z) discard;
	vec3 albedo = npr_albedo(paint.r, inst.x);
	int region = int(round(paint.r * 15.0));
	if (region == 8) {
		// Sunflower disc: interlocking seed spirals, darker towards the middle.
		float radius = length(disc);
		float angle = atan(disc.y, disc.x);
		float seeds = .5 + .5 * sin(angle * 13.0 + radius * 38.0) * sin(-angle * 8.0 + radius * 31.0);
		albedo *= mix(.55, 1.08, smoothstep(.12, .95, radius)) * (.80 + .32 * seeds);
	}
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 e = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 col;
	if (region == 6) {
		col = vec3(.62 + .38 * npr_exposure());
	} else if (region == 5) {
		col = npr_shade(albedo, n, e, .15) + albedo * .10;
	} else {
		col = npr_shade(albedo, n, e, 1.0);
	}
	ALBEDO = mix(col, vec3(1.0, .97, .93), fract(inst.x) * .85);
}
