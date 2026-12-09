shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, specular_disabled;
// STG items and yokai drops. Bright values feed the global Bloom instead of lights.
// INSTANCE_CUSTOM.x kind: 0 small P, 1 large P, 2 blue point, 3 dew, 4 coin, 5 fluff, 6 nectar, 7 ectoplasm.
#include "res://shaders/wild/npr_common.gdshaderinc"
varying flat vec4 inst;
varying vec2 luv;
varying vec3 lpos;

void vertex() {
	inst = INSTANCE_CUSTOM;
	luv = UV;
	lpos = VERTEX;
}

float box(vec2 p, vec2 c, vec2 h) {
	vec2 d = abs(p - c) - h;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

float glyph_p(vec2 p) {
	float bar = box(p, vec2(.38, .50), vec2(.056, .28));
	float bowl = abs(length((p - vec2(.47, .37)) * vec2(1.0, 1.08)) - .125) - .047;
	return min(bar, max(bowl, .38 - p.x));
}

float glyph_dian(vec2 p) {
	float d = box(p, vec2(.47, .20), vec2(.034, .10));
	d = min(d, box(p, vec2(.585, .245), vec2(.10, .030)));
	d = min(d, max(box(p, vec2(.50, .51), vec2(.20, .112)), -box(p, vec2(.50, .51), vec2(.148, .066))));
	for (int i = 0; i < 4; i++) {
		vec2 q = p - vec2(.29 + float(i) * .14, .80);
		q = vec2(q.x * .92 + q.y * .38, -q.x * .38 + q.y * .92);
		d = min(d, (length(q / vec2(.030, .050)) - 1.0) * .030);
	}
	return d;
}

void fragment() {
	int k = int(round(inst.x));
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 e = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(n, e), 0.0, 1.0), 2.4);
	vec3 col;
	if (k <= 2) {
		vec3 base = k == 2 ? vec3(.26, .46, .98) : vec3(.95, .24, .25);
		if (luv.x < -.5) {
			col = base * .8;
		} else {
			float g = k == 2 ? glyph_dian(luv) : glyph_p(luv);
			float border = box(luv, vec2(.5), vec2(.42));
			col = base * (1.05 + .25 * (1.0 - luv.y));
			col = mix(col, base * 1.5 + .25, smoothstep(-.035, 0.0, border));
			col = mix(col, vec3(1.0, .98, .95), 1.0 - smoothstep(0.0, .018, g));
		}
		col *= 1.35;
	} else if (k == 3) {
		col = mix(vec3(.30, .90, .52), vec3(.88, 1.0, .92), fres * .45) * 1.45;
	} else if (k == 4) {
		float sheen = .62 + .38 * n.y + pow(max(dot(reflect(-e, n), npr_key_dir()), 0.0), 10.0) * .9;
		col = vec3(.80, .54, .31) * sheen * 1.2 + vec3(.25, .12, .03) * fres;
	} else if (k == 5) {
		col = vec3(1.0, .95, .86) * (1.05 + fres * .6);
	} else if (k == 6) {
		col = mix(vec3(1.0, .60, .11), vec3(1.0, .91, .58), clamp(fres + .25 - lpos.y * 1.5, 0.0, 1.0)) * 1.5;
	} else {
		col = mix(vec3(.50, .82, .97), vec3(.95, 1.0, 1.0), fres * .5) * 1.45;
	}
	ALBEDO = col * mix(.78, 1.0, npr_exposure());
}
