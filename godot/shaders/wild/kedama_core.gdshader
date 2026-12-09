shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, specular_disabled;
// Faceless kedama: a soft, slightly lumpy ball of loose magic. No eyes, no limbs.
#include "res://shaders/wild/npr_common.gdshaderinc"
varying flat vec4 inst;

vec3 coat(float v) {
	int i = int(floor(v + .001));
	if (i == 1) return vec3(1.0, .84, .56);
	if (i == 2) return vec3(1.0, .79, .85);
	return vec3(1.0, .97, .92);
}

float fluff(vec3 p) {
	return sin(p.x * 7.1 + p.y * 3.3) * sin(p.y * 6.3 - p.z * 4.7) * sin(p.z * 5.9 + p.x * 2.9);
}

void vertex() {
	inst = INSTANCE_CUSTOM;
	float t = TIME * .9 + inst.y * 20.0;
	VERTEX += NORMAL * (.010 * sin(dot(NORMAL, vec3(7.0, 5.0, 6.0)) + t * 2.0) + .009 * fluff(NORMAL * 2.0 + t * .3));
}

void fragment() {
	if (npr_ign(FRAGCOORD.xy) > inst.z) discard;
	vec3 a = coat(inst.x);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 e = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float lit = smoothstep(-.45, .55, dot(n, npr_key_dir()));
	vec3 col = mix(a * vec3(.74, .72, .82), a, lit) * npr_key_color();
	float fres = pow(1.0 - clamp(dot(n, e), 0.0, 1.0), 2.0);
	// Loose magic glows on its own after dark instead of turning into a dark ball.
	float night = 1.0 - smoothstep(0.0, .6, clamp(genso_daylight, 0.0, 1.0));
	col = (col * .86 + a * fres * .16) * npr_exposure() + a * (.04 + .40 * night);
	ALBEDO = mix(col, vec3(1.0), fract(inst.x) * .92);
}
