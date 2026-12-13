shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform vec2 extent;
uniform vec3 tint : source_color;
uniform float time;
uniform float crescendo;

float random(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898,78.233))) * 43758.5453);
}

float ridge(float x, float seed) {
	return 0.06*sin(x*9.0+seed) + 0.028*sin(x*19.0-seed)
		+ 0.009*sin(x*66.0+seed) + 0.003*cos(x*145.0);
}

void fragment() {
	vec2 uv = (SCREEN_UV - 0.5) * extent;
	float y = 0.19 - uv.y;
	float h = abs(y);
	float ripple = sin(h * 490.0 + 1.4 * time + sin(uv.x*33.0)) * sin(h*284.0 + uv.x*16.0);
	if (y < 0.0) { h += 0.012 * ripple; }
	vec2 p = vec2(uv.x, h);
	vec3 sky = mix(vec3(0.94,0.43,0.4), vec3(.32,.23,.47), smoothstep(0.,.29,h));
	sky = mix(sky, vec3(.027,.051,.157), smoothstep(.18,.67,h));
	sky += .09*tint * (1.0 - smoothstep(.0,.6,h)) + crescendo*vec3(.11,.01,.034);
	vec2 m = p - vec2(-.49,.47);
	float moon = length(m);
	sky += vec3(.97,.68,.49) * (.24*exp(-6.*moon)+.14*exp(-36.*abs(moon-.106)));
	sky = mix(sky, vec3(1.,.88,.67), 1.-smoothstep(.102,.104,moon));
	float cloud = sin(h*61. + sin(p.x*7. + time*.09)) + sin(h*103. - p.x*5.);
	sky = mix(sky, vec3(.81,.48,.6), .38*smoothstep(.9,1.9,cloud)*(1.-smoothstep(.29,.62,h)));
	vec2 cells = p*47.;
	float s = random(floor(cells));
	vec2 star = fract(cells)-vec2(.15+.7*s,.15+.7*fract(s*81.));
	sky += (1.-smoothstep(.01,.08,length(star))) * step(.74,s) * (.47+.32*sin(97.*s+time*1.6));
	for(int i=0; i<3; i++){
		float j = float(i);
		float edge = .122 - j*.046 + ridge(uv.x, 3.2 + j*4.4);
		edge += .01 * random(vec2(floor(uv.x*400.),j));
		vec3 rock = mix(vec3(.29,.21,.38),vec3(.054,.066,.18),j*.49);
		sky = mix(sky, rock + .028*sin(uv.x*21.+h*13.), 1.-smoothstep(edge,edge+.004,h));
	}
	if(y<0.) {
		sky = mix(sky, vec3(.02,.047,.124), .45+h);
		sky += (.023+.024*ripple) + vec3(.85,.45,.32)*exp(-17.*abs(m.x)) * smoothstep(.2,.8,ripple);
	}
	sky *= 1. - .48 * smoothstep(.40,1.13,length(uv*vec2(.88,1.23)));
	ALBEDO = OUTPUT_IS_SRGB ? sky : pow(max(sky,vec3(0.)),vec3(2.2));
}
