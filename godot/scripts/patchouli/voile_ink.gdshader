shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, fog_disabled, shadows_disabled;
global uniform vec3 genso_player_core;
global uniform vec3 genso_battle_axis;
global uniform float genso_focus_weight;
varying flat vec3 ink;
varying flat vec4 form;
varying vec3 body;
varying flat float read_focus;
varying flat float altitude_fade;

void vertex() {
	ink = COLOR.rgb;
	float star = INSTANCE_CUSTOM.x;
	float angle = INSTANCE_CUSTOM.y * 6.28318530718;
	float mask = smoothstep(0.5,1.65,-MODELVIEW_MATRIX[3].z);
	// Depth-threat and waist-altitude separation inside Voile Library.
	vec3 world_center = MODEL_MATRIX[3].xyz;
	vec3 rel = world_center - genso_player_core;
	float dy = abs(rel.y);
	float horiz = length(rel.xz);
	float signed_depth = dot(rel, genso_battle_axis);
	read_focus = (1.0 - smoothstep(1.2, 5.2, horiz)) * (1.0 - smoothstep(0.85, 2.2, dy)) * smoothstep(-0.6, 0.9, signed_depth);
	altitude_fade = smoothstep(1.35, 3.0, dy) * 0.42 + smoothstep(-0.4, -2.5, signed_depth) * 0.32;

	// Local flight axis is -Z. Tapered geometry trails it, never a billboard.
	form = vec4(star, UV.y, mask, cos(angle));
	if (UV.y > 0.5) {
		body = vec3(VERTEX.xy, UV.x);
		VERTEX.xy *= mask * mix(0.165, 0.045, UV.x);
		VERTEX.z = UV.x * INSTANCE_CUSTOM.b;
	} else {
		mat2 roll = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)));
		vec2 oct = UV2 * 2.0 - 1.0;
		vec3 facet = vec3(oct, 1.0-abs(oct.x)-abs(oct.y));
		facet.xy -= sign(oct) * max(0.0,-facet.z);
		NORMAL = mix(NORMAL,normalize(facet),star);
		NORMAL.xy = roll * NORMAL.xy;
		VERTEX.xy *= mix(1.0,UV.x,star);
		VERTEX.z *= mix(0.94,0.57,star);
		body = VERTEX;
		VERTEX.xy = roll * VERTEX.xy;
		VERTEX *= mask * mix(0.285,0.375,star);
	}
}

void fragment() {
	float face = clamp(dot(NORMAL, VIEW),0.0,1.0);
	float keep = clamp(1.0 - altitude_fade, 0.38, 1.0);
	if (form.y > 0.5) {
		float fade = pow(max(1.0-body.z, 0.0), 1.25)*form.z;
		float spine = exp(-dot(body.xy, body.xy) * 18.0);
		vec3 trail_col = mix(ink * vec3(1.18, 1.02, 1.25), vec3(1.0, 0.98, 1.0), 0.38 * fade + 0.35 * spine);
		ALBEDO = trail_col;
		EMISSION = (ink * fade * (0.95 + 0.65 * spine) + vec3(1.0, 0.97, 0.94) * (0.48 * fade * spine)) * keep;
		ALPHA = clamp(0.82 * fade * keep, 0.0, 1.0);
	} else {
		float glint = pow(max(dot(NORMAL, normalize(VIEW+vec3(-0.52,0.59,0.05))),0.0),20.0);
		float fresnel = pow(1.0 - face, 2.2);
		float bevel = smoothstep(0.14,0.62,face);
		float ink_rim = (1.0 - smoothstep(0.16, 0.36, face)) * smoothstep(0.03, 0.16, face);
		float white_core = smoothstep(0.60, 0.88, face) * (0.45 + 0.55 * read_focus) * keep;
		float arc = 1.0-smoothstep(0.014,0.068,abs(body.y+0.24*body.x-0.24*body.z));
		float cross_arc = 1.0-smoothstep(0.012,0.055,abs(body.x-0.22*body.y+0.22*body.z));
		float crystal = smoothstep(0.38,0.92,face) * (0.78+0.22*form.w);
		float facet = mix(crystal,0.44+0.28*NORMAL.x,form.x);
		// Prismatic Fresnel tint shifts slightly along hue for an arcane jewel look.
		vec3 prism = mix(ink, ink.gbr * 1.15 + vec3(0.12), fresnel * 0.48);
		vec3 rim = prism * (0.58 + bevel * 0.62 + fresnel * 1.15);
		vec3 body_col = mix(rim, mix(ink, vec3(1.0), 0.72), facet);
		// Crisp dark plum ink silhouette around waist-height bullets for bookshelf contrast!
		body_col = mix(body_col, vec3(0.06, 0.03, 0.12), ink_rim * (0.55 + 0.30 * read_focus));
		ALBEDO = mix(body_col, vec3(1.55, 1.52, 1.58), white_core * 0.68);
		float boost = (1.0 + 0.25 * read_focus + 0.18 * genso_focus_weight * read_focus) * keep;
		EMISSION = (ink * (0.48 + 0.22 * form.w + 0.62 * arc + 0.35 * cross_arc + 0.55 * fresnel)
			+ prism * (0.42 * fresnel)
			+ vec3(0.97, 0.98, 1.0) * (1.28 * glint + 0.32 * arc + 0.24 * cross_arc + 0.36 * facet + 0.65 * white_core)) * boost;
		ALPHA = clamp(form.z * mix(0.62, 1.0, keep), 0.0, 1.0);
	}
}
