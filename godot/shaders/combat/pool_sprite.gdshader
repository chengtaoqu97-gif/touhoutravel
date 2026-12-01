shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, skip_vertex_transform;

uniform int family = 0; // 0 danmaku, 1 P item, 2 impact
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
		if (family == 0) {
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
		tint = mix(vec3(1.36,0.64,0.10), vec3(2.35,2.09,1.35), clamp(hot+0.36*rays,0.0,1.0));
		opacity = max(hot, max((1.0-smoothstep(0.25,1.8,tail))*taper*0.72, max(bloom*0.78,rays)));
	} else if (family == 0) {
		float d = star_distance(q);
		float solid = edge(d, aa);
		vec3 rim = item.x < 0.75 ? vec3(0.34,0.82,1.40) : vec3(1.36,0.42,0.66);
		tint = mix(rim, vec3(1.95,1.70,1.14), edge(d+0.095, aa));
		opacity = max(solid, 0.32*exp(-9.0*max(0.0,d)));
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
