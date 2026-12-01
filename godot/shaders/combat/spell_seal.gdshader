shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float clock_time = 0.0;
uniform float energy = 1.0;

float line_at(float d, float size, float aa) {
	return 1.0 - smoothstep(size, size + aa, abs(d));
}

float square_line(vec2 p, float a, float s, float aa) {
	vec2 q = mat2(vec2(cos(a),-sin(a)), vec2(sin(a),cos(a))) * p;
	return line_at(max(abs(q.x),abs(q.y)) - s,0.007,aa);
}

void fragment() {
	vec2 p = UV*2.0-1.0;
	float r = length(p);
	float aa = max(0.0018, fwidth(r)*0.8);
	float a = atan(p.y,p.x);
	float ring = line_at(r-0.91,0.006,aa) + line_at(r-0.858,0.004,aa);
	float angle = a + clock_time*1.7;
	float sector = floor(mod(angle+PI/8.0,TAU)/(PI/4.0));
	float local = mod(angle+PI/8.0,PI/4.0)-PI/8.0;
	float bar = round((r - 0.727) / 0.038);
	float broken = mod(floor(sector/exp2(clamp(bar,0.,2.))),2.);
	float ink = line_at((r-0.727) - bar*0.038,0.007,aa) *
		step(-0.1,bar)*step(bar,2.1)*(1.0-smoothstep(0.15,0.18,abs(local))) *
		mix(1.0,smoothstep(0.014,0.043,abs(local)),broken);
	float inner = square_line(p,-clock_time*1.55,0.411,aa) +
		square_line(p,-clock_time*1.55+PI/4.0,0.411,aa) + line_at(r-0.59,0.008,aa);
	float seed = line_at(r-0.302,0.005,aa) * smoothstep(0.45,0.60,cos(a*12.0+clock_time*8.0));
	float soft = 0.045*exp(-34.0*abs(r-0.90)) + 0.05*exp(-29.0*abs(r-0.58));
	float mask = ring + ink + inner + seed;
	ALBEDO = mix(vec3(1.1,0.42,0.08),vec3(2.7,1.82,0.61),min(1.0,mask));
	ALPHA = energy * clamp(mask+soft,0.0,1.0);
}
