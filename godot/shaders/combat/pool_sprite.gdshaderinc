
uniform int family = 0; // 0 danmaku, 1 P item, 2 impact, 3 hit flare
varying flat vec4 item;

// Use the render pass's view matrix so the same sprites orient correctly in lake reflections.
void vertex() {
	item = INSTANCE_CUSTOM;
	vec3 centre = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz;
	vec2 q = VERTEX.xy;
	if (family == 0 && item.x < 0.1) {
		vec3 axis = normalize((VIEW_MATRIX * vec4(MODEL_MATRIX[2].xyz, 0.0)).xyz);
		float side = length(axis.xy);
		vec2 tangent = side > 0.01 ? axis.xy / side : vec2(1.0, 0.0);
		vec2 normal = vec2(-tangent.y, tangent.x);
		// Shorten the tail when looking along the trajectory. Keep its head round head-on.
		centre.xy += tangent * ((q.x - 0.48) * (0.15 + 0.34 * side));
		centre.xy += normal * q.y * 0.17;
	} else {
		float size = length(MODEL_MATRIX[0].xyz);
		if (family == 1) {
			// Preserve the glyph at playable viewing distances.
			size = max(size, min(0.55, -centre.z * 0.0038));
		}
		float spin = 0.0;
		if (family == 3) {
			spin = item.y * 6.283 * step(0.5, fract(item.y * 7.0));
		} else if (family == 0) {
			spin = item.y * 6.283 + TIME * (2.0 + item.x);
		} else if (family == 2) {
			spin = item.y * 6.283 + item.z * 1.2;
		}
		mat2 rotation = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin)));
		centre.xy += rotation * q * size;
	}
	VERTEX = centre;
}

float edge(float d, float aa) {
	return 1.0 - smoothstep(-aa, aa, d);
}

float box_distance(vec2 p, vec2 half_size) {
	vec2 d = abs(p) - half_size;
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);
}

float star_distance(vec2 p) {
	// Fold five identical sectors and measure against the actual straight star edge.
	float sector = 1.25663706;
	float a = abs(mod(atan(p.x, -p.y) + 0.5 * sector, sector) - 0.5 * sector);
	vec2 q = length(p) * vec2(cos(a), sin(a));
	vec2 start = vec2(0.75, 0.0);
	vec2 v = vec2(0.30 * cos(0.5 * sector), 0.30 * sin(0.5 * sector)) - start;
	return ((q.x - start.x) * v.y - q.y * v.x) / length(v);
}

void fragment() {
	vec2 q = (UV - vec2(0.5)) * 2.0;
	float aa = clamp(max(fwidth(q.x), fwidth(q.y)) * 0.65, 0.012, 0.22);
	vec3 tint;
	float opacity;
	if (family == 1) {
		// Faceted lacquer-red square with a cream, open-counter P and two fine brackets.
		float plate = box_distance(q, vec2(0.74));
		float outline = edge(plate, aa);
		float inner = edge(box_distance(q,vec2(0.62)), aa);
		vec3 face = mix(vec3(0.48, 0.031, 0.068), vec3(1.0, 0.18, 0.17), clamp(0.55 - q.y * 0.45 - q.x * 0.12, 0.0, 1.0));
		tint = mix(vec3(1.18, 0.65, 0.31), face, inner);
		vec2 letter = q + vec2(0.015, 0.0);
		float upright = box_distance(letter - vec2(-0.155, 0.0), vec2(0.077, 0.365));
		float bowl = max(box_distance(letter - vec2(0.01,-0.16), vec2(0.223,0.203)),
			-box_distance(letter - vec2(0.01,-0.16), vec2(0.079,0.067)));
		float brace = min(box_distance(vec2(abs(q.x) - 0.447, q.y), vec2(0.026, 0.285)),
			box_distance(vec2(abs(q.x) - 0.406, abs(q.y) - 0.263), vec2(0.063, 0.024)));
		tint = mix(tint, vec3(1.7, 1.38, 0.87), edge(min(min(upright, bowl), brace), aa));
		float gleam = exp(-24.0 * abs(q.y + q.x * 0.6 - sin(TIME*1.25 + item.y*6.28)*1.65));
		tint += vec3(0.27, 0.14, 0.055) * gleam * outline;
		float glow = 0.27 * exp(-11.0 * max(0.0, plate));
		opacity = max(outline, glow) * item.w;
	} else if (family == 0 && item.x < 0.1) {
		float head = length((q - vec2(0.46,0.0)) * vec2(1.75,1.0));
		float tail = abs(q.y) / max(0.015, (q.x+1.0)*0.18);
		float taper = smoothstep(-1.0, -0.35, q.x) * (1.0-smoothstep(0.42,0.75,q.x));
		float hot = max(edge(head-0.37,aa), (1.0-smoothstep(0.1,0.7,tail))*taper);
		float rays = max(1.0 - abs(q.x-0.46)*16.0, 1.0-abs(q.y)*14.0) * max(0.0, 1.0-head);
		float bloom = exp(-head*3.7);
		tint = mix(vec3(1.30,1.08,0.22), vec3(2.35,2.25,1.70), clamp(hot+0.36*rays,0.0,1.0));
		opacity = 0.86 * max(hot, max((1.0-smoothstep(0.25,1.8,tail))*taper*0.72, max(bloom*0.78,rays)));
	} else if (family == 0) {
		float d = star_distance(q);
		float solid = edge(d, aa);
		vec3 rim = item.x < 0.75 ? vec3(0.40,1.35,0.55) : vec3(0.42,0.72,1.55);
		tint = mix(rim, vec3(1.95,1.70,1.14), edge(d+0.095, aa));
		opacity = 0.84 * max(solid, 0.40*exp(-7.0*max(0.0,d)));
	} else if (family == 3) {
		// x: 0 hit spark, .25 player hit ring, .5 cancel ring, .75 spell break, 1 cancel point; z: age 0..1
		float age = item.z;
		float r = length(q);
		float kind = round(item.x * 4.0);
		if (kind < 0.5) {
			float star = exp(-min(abs(q.x), abs(q.y)) * 18.0) * (1.0 - smoothstep(0.1, 1.0, r));
			float diag = exp(-abs(abs(q.x) - abs(q.y)) * 22.0) * (1.0 - smoothstep(0.0, 0.55, r)) * 0.55;
			float core = exp(-r * r * 30.0);
			float ring = exp(-abs(r - (0.35 + 0.55 * age)) * 26.0) * 0.6;
			tint = mix(vec3(1.6, 1.25, 0.55), vec3(2.6, 2.5, 2.2), core);
			opacity = (1.0 - age) * clamp(max(max(star, diag), max(core, ring)), 0.0, 1.0);
		} else if (kind > 3.5) {
			// Cancelled bullet: a tiny blue-white point drifting to Marisa.
			float diamond = abs(q.x) + abs(q.y);
			float core = 1.0 - smoothstep(0.30 - aa, 0.30 + aa, diamond);
			float glow = exp(-r * 3.2) * 0.7;
			tint = mix(vec3(0.55, 1.05, 1.9), vec3(2.4), core);
			opacity = (1.0 - smoothstep(0.7, 1.0, age)) * max(core, glow);
		} else {
			float radius = mix(0.12, 0.92, 1.0 - pow(1.0 - age, 2.4));
			float width = kind > 2.5 ? 0.11 : 0.06;
			float ring = exp(-abs(r - radius) / width * 2.2);
			float inner = (1.0 - smoothstep(0.0, radius, r)) * 0.22;
			vec3 c = kind < 1.5 ? vec3(1.9, 0.55, 0.70) : (kind < 2.5 ? vec3(0.65, 1.30, 2.0) : vec3(2.2, 1.70, 0.60));
			float rays = 0.0;
			if (kind > 2.5) {
				float a = atan(q.y, q.x);
				rays = pow(abs(cos(a * 8.0 + item.y * 6.28)), 30.0) * (1.0 - smoothstep(0.2, 1.0, r)) * 0.8;
			}
			tint = mix(c, vec3(2.6), 0.45 * ring);
			opacity = (1.0 - smoothstep(0.55, 1.0, age)) * clamp(ring + inner + rays, 0.0, 1.0);
		}
	} else {
		bool mist = item.x > 0.8;
		bool water = item.x > 0.25;
		float age = item.z;
		float diamond = abs(q.x) + abs(q.y);
		float core = mist ? exp(-dot(q,q)*4.8) : edge(diamond-0.66, aa);
		float cross_glow = max(0.0, 1.0-length(q)) * exp(-min(abs(q.x),abs(q.y))*11.0);
		tint = water ? mix(vec3(0.48,0.85,1.09),vec3(1.33,1.49,1.52),core) :
			mix(vec3(1.28,0.51,0.14),vec3(2.0,1.74,1.09),core);
		opacity = (1.0-smoothstep(0.24,1.0,age)) * (mist ? 0.42*core : max(core, cross_glow*0.70));
	}
	if (opacity < 0.018) { discard; }
	ALBEDO = tint;
	ALPHA = opacity;
}
