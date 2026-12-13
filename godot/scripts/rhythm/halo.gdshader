shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;

uniform float time;
uniform float power;
uniform float petals = 8.;
uniform vec3 tint : source_color;

float line(float d, float width) {
	return 1. - smoothstep(width, width + max(0.002, fwidth(d)), abs(d));
}

void fragment() {
	vec2 p = UV * 2. - 1.;
	float r = length(p);
	float a = atan(p.y, p.x) + time*.19;
	float b = a - time*.43;
	float flower = line(r - .52 - .19*cos(petals*b),.003);
	flower += line(r - .52 + .19*cos(petals*b),.003);
	float ring = line(r-.91,.005) + line(r-.76,.003) + .65*line(r-.94,.002);
	ring += line(r-.835,.036)*step(.81,cos(80.*a));
	ring += line(abs(r-.835) + abs(sin(a*8.))*.19 - .054,.006);
	float flare = .25*exp(-14.*abs(r-.76)) + .23*exp(-4.*r);
	ALBEDO = mix(tint, vec3(1.,.8,.47),.46);
	ALPHA = clamp((ring + flower + flare)*(.52+.28*power),0.,1.);
}
