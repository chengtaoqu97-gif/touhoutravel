shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

// x: rail / focus / Eight Trigrams / barrier / typhoon, y: battle clock,
// z: opacity, w: distance along a segmented warning track.
varying flat vec4 style;
void vertex() {
	style = INSTANCE_CUSTOM;
}
vec3 spectrum(float u) {
	return 0.54 + 0.46*cos(6.2831853*(u+vec3(0.,0.666667,0.333333)));
}
float stroke(float d, float w) {
	return 1.0 - smoothstep(w*.52, w, abs(d));
}
void fragment() {
	vec2 p = (UV-0.5)*2.0;
	float t = style.y;
	vec3 tint;
	float a;
	if (style.x < 0.5) {
		float x = abs(p.x);
		float s = style.w - UV.y;
		float arrow = fract(s*0.4+x*0.34-t*2.7);
		float pulse = stroke(arrow-0.52,0.17);
		tint = mix(spectrum(p.x*.55+t*.5+s*.035),vec3(1.0),stroke(x,.09)*.82);
		a = (.17 + .70*stroke(x-.74,.12) + .75*stroke(x,.12) + pulse*.48)
			* (1.0 - smoothstep(.78,1.0,x));
	} else if (style.x < 2.5) {
		float r = length(p);
		float u = atan(p.y,p.x+.00001) / 6.2831853 + .5;
		tint = spectrum(u+t*.26);
		if (style.x < 1.5) {
			float spokes = pow(max(0.0,cos(u*6.2831853*8.0-t*7.0)),6.0);
			a = stroke(r-.82,.055)+stroke(r-.96,.023)
				+ spokes*stroke(r-.68,.18)+.22*(1.0-smoothstep(.15,.85,r));
		} else {
			// Each octant carries a different combination of solid and broken
			// lines; the middle disc is an actual interlocking taijitu.
			float sector = fract(u+t*.031)*8.0;
			float slot = floor(sector);
			float turn = (fract(sector)-.5)*.78539816;
			vec2 local = r*vec2(sin(turn),cos(turn));
			float row = clamp(floor((local.y-.565)/.090),0.0,2.0);
			float on = mod(floor(slot/exp2(row)),2.0);
			float bars = stroke(local.y-(.606+.09*row),.029)
				* (1.-smoothstep(.159,.175,abs(local.x)))
				* max(on,smoothstep(.018,.036,abs(local.x)));
			float ring = stroke(r-.494,.014)+stroke(r-.523,.008)
				+stroke(r-.891,.017)+stroke(r-.942,.007)
				+stroke(r-.963,.035)*step(.43,fract(sector*12.));
			float theta=t*.83;
			vec2 q=mat2(vec2(cos(theta),sin(theta)),vec2(-sin(theta),cos(theta)))*p;
			float d1=length(q-vec2(.217,0.));
			float d2=length(q+vec2(.217,0.));
			float half1 = mix(step(0.,q.y),1.,1.-step(.217,d1))*step(.217,d2);
			half1=abs(half1-step(min(d1,d2),.064));
			float center = (1.-smoothstep(.428,.438,r));
			tint = mix(tint,mix(vec3(.035,.012,.07),vec3(1.,.94,.71),half1),center);
			a = bars+ring+center*.80+stroke(r-.432,.015)+.085*(1.-step(.93,r));
		}
	} else {
		float u=UV.x;
		float v=UV.y;
		tint=spectrum(u+v*.23-t*.15);
		if (style.x < 3.5) {
			float y = v+.012*sin(u*37.699+t*1.5);
			float ray = pow(max(cos(u*150.7964-t*.63),0.),15.);
			float band = stroke(fract(y*7.+t*.33)-.5,.044);
			a = .037 + .21*band + ray*.09 + stroke(y-.861,.014)*.29;
		} else {
			float w = fract(u*3.+4.*v+t*3.);
			float v2 = fract(u*4.+v*9.+t*4.3);
			float strand = stroke(w-.55,.21);
			tint = mix(spectrum(u+v-t*1.3),vec3(1.),strand*.36);
			a = .10+strand*.56+stroke(v2-.5,.12)*.44;
		}
		a *= smoothstep(0.0,.1,min(v,1.-v));
	}
	ALBEDO = tint;
	EMISSION = tint * .46;
	ALPHA = clamp(a*style.z,0.0,1.0);
}
