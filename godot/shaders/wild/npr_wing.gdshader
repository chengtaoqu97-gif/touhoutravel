shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;
// Gauze fairy wings. Each lobe is a quad whose u axis runs from the hinge to the tip;
// the vertex stage beats it around a tilted hinge, the fragment draws a glowing rim.
#include "res://shaders/wild/npr_common.gdshaderinc"
uniform vec3 hinge = vec3(.035, .16, .07);
uniform float flap_rate = 15.0;
uniform float flap_amp = .42;
uniform float glow = 1.0;
varying flat vec4 inst;
varying vec2 wuv;

vec3 turn(vec3 p, vec3 axis, float t) {
	return p * cos(t) + cross(axis, p) * sin(t) + axis * dot(axis, p) * (1.0 - cos(t));
}

void vertex() {
	inst = INSTANCE_CUSTOM;
	wuv = UV;
	float side = COLOR.r > .5 ? 1.0 : -1.0;
	vec3 h = vec3(hinge.x * side, hinge.y, hinge.z);
	float beat = .5 + .5 * sin(TIME * flap_rate + inst.y * 40.0 + COLOR.g * .7);
	vec3 axis = normalize(vec3(0.0, 1.0, .28 * side));
	VERTEX = h + turn(VERTEX - h, axis, -side * flap_amp * beat);
}

vec3 wing_tint(float variant) {
	int v = int(floor(variant + .001));
	if (v == 1) return vec3(1.0, .82, .84);
	if (v == 2) return vec3(.80, 1.0, .86);
	if (v == 3) return vec3(1.0, .93, .66);
	return vec3(.72, .87, 1.0);
}

void fragment() {
	vec2 q = wuv;
	float taper = mix(.32, 1.0, smoothstep(0.0, .62, q.x));
	float r = length(vec2((q.x - .55) / .46, (q.y - .5) / (.5 * taper)));
	float body = 1.0 - smoothstep(.86, 1.0, r);
	float rim = smoothstep(.60, .96, r) * body;
	float fan = (q.y - .5) / max(q.x, .06) * 2.4 + .5;
	float veins = (1.0 - smoothstep(.0, .05, abs(fract(fan) - .5))) * body * smoothstep(.12, .65, q.x);
	vec3 tint = wing_tint(inst.x);
	vec3 col = mix(tint, vec3(1.0), rim * .55 + veins * .25) * (1.0 + glow * rim * 1.35);
	ALBEDO = col * mix(.62, 1.0, npr_exposure());
	ALPHA = clamp(body * .17 + rim * .52 + veins * .13, 0.0, 1.0) * inst.z;
}
