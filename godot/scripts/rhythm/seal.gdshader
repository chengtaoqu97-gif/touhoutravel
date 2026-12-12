shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

varying vec4 ink;
varying float strength;

void vertex() {
	ink = INSTANCE_CUSTOM;
	strength = COLOR.a;
}

void fragment() {
	vec2 p = UV*2.-1.;
	float r = length(p);
	float mark = 0.;
	if (ink.w > 2.5) {
		// Shards from the counterspell.
		r = (abs(p.x)*2.1 + abs(p.y))*.66;
	} else if (ink.w > 1.5) {
		// Paper seal with gold edges, inner border and a vermilion stamp.
		r = max(abs(p.x)*1.6,abs(p.y)*.71);
		mark = max(step(abs(r-.38),.031),step(abs(abs(p.x)*2.+abs(p.y)*.52-.21),.06));
	} else if (ink.w > .5) {
		r = length(p*vec2(1.48,.76));
	}
	float core = 1.-smoothstep(.12,.48,r);
	float edge = 1.-smoothstep(.49,.58,r);
	vec3 col = mix(ink.rgb*.79, vec3(1.), core);
	col = mix(col,vec3(1.,.95,.76),mark*.88);
	col += .34*exp(-62.*abs(r-.5));
	ALBEDO = OUTPUT_IS_SRGB ? col : pow(max(col,vec3(0.)),vec3(2.2));
	ALPHA = strength * max(edge, .67*(1.-smoothstep(.43,1.,r)));
}
