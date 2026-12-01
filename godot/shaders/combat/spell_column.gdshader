shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
uniform float reach = 30.0;
uniform float radius = 0.15;
uniform float spell = 0.0;
uniform float shell = 0.0;
uniform float clock_time = 0.0;
uniform float energy = 1.0;
varying float axial;
varying vec2 radial;

void vertex() {
	float t = UV.y;
	axial = t * t * reach;
	radial = VERTEX.xy;
	float flare = 1.0 - exp(-axial / mix(0.5, 3.5, spell));
	float angular = UV.x * TAU;
	float ripple = 1.0 + shell * (0.019*sin(axial*2.2-clock_time*20.0+angular*3.0)
		+ 0.012*sin(axial*3.9-clock_time*28.0-angular*5.0));
	VERTEX.xy *= mix(0.034, radius * mix(0.57, 1.0, shell), flare) * ripple;
	VERTEX.z = -axial;
}

void fragment() {
	vec2 n = normalize(radial);
	float a = atan(n.y,n.x);
	float r = 0.5 + 0.5 * sin(a*5.0 + axial*1.13 - clock_time*16.0);
	float braid = 1.0 - smoothstep(0.025,0.13,abs(r - 0.49));
	float saw = abs(fract(axial*0.34 - clock_time*3.15 + a*0.318 + 0.08*sin(a*9.0))-0.5);
	float jag = 1.0 - smoothstep(0.025,0.095, saw);
	float radial_light = pow(1.0 - abs(dot(normalize(NORMAL),VIEW)), 0.76);
	vec3 rainbow = 0.48 + 0.47 * cos(a + axial * 0.12 - clock_time * 1.5 + vec3(0.0,2.094,4.189));
	vec3 outer = mix(mix(vec3(1.0,0.51,0.08),vec3(0.26,0.91,0.86),r),
		mix(vec3(1.0,0.69,0.27),rainbow,0.87),spell);
	vec3 white = mix(vec3(2.3,2.0,1.50),vec3(3.1,2.82,2.48),spell);
	ALBEDO = mix(white,outer * (0.68 + 0.64*radial_light + 0.75*braid + 0.43*jag),shell);
	ALPHA = energy * mix(0.98,0.50 + 0.30*radial_light + 0.13*jag,shell);
}
