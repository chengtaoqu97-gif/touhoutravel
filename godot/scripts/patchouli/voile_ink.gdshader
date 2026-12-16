shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, fog_disabled, shadows_disabled;
varying flat vec3 ink;
varying flat vec4 form;
varying vec3 body;
void vertex() {
	ink = COLOR.rgb;
	float star = INSTANCE_CUSTOM.x;
	float angle = INSTANCE_CUSTOM.y * 6.28318530718;
	float mask = smoothstep(0.5,1.65,-MODELVIEW_MATRIX[3].z);
	// Local flight axis is -Z. Tapered geometry trails it, never a billboard.
	form = vec4(star, UV.y, mask, cos(angle));
	if (UV.y > 0.5) {
		body = vec3(VERTEX.xy, UV.x);
		VERTEX.xy *= mask * 0.137;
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
	if (form.y > 0.5) {
		float fade = (1.0-body.z)*form.z;
		ALBEDO = mix(ink,vec3(1.0),0.21*fade);
		EMISSION = ink*fade*0.42;
		ALPHA = 0.65*fade;
	} else {
		float glint = pow(max(dot(NORMAL, normalize(VIEW+vec3(-0.52,0.59,0.05))),0.0),27.0);
		float bevel = smoothstep(0.18,0.64,face);
		float arc = 1.0-smoothstep(0.016,0.06,abs(body.y+0.24*body.x-0.24*body.z));
		float crystal = smoothstep(0.45,0.93,face) * (0.65+0.2*form.w);
		float facet = mix(crystal,0.34+0.24*NORMAL.x,form.x);
		// Optical core, saturated edge, moving engraved meridian and glint.
		vec3 rim = pow(max(ink,vec3(0.001)),vec3(1.9)) * (0.34+bevel*0.48);
		ALBEDO = mix(rim, mix(ink,vec3(1.0),0.5), facet);
		EMISSION = ink*(0.16+0.10*form.w+0.31*arc)+vec3(0.92,0.95,1.0)*(0.85*glint+0.12*arc+0.15*facet);
		ALPHA = form.z;
	}
}
