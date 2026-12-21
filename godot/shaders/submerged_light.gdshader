shader_type canvas_item;
render_mode unshaded;
uniform vec4 shaft;
uniform vec2 scroll;
void fragment() {
	// Project travelling gaps onto the refracted sun direction. Alpha only,
	// no colour/depth copy, blur chain or per-pixel integration steps.
	vec2 uv=UV;
	float path=(uv.x-.5+scroll.x)*shaft.z+(uv.y-.5)*shaft.x;
	path/=.84+.48*uv.y;
	float taper=smoothstep(.05,.96,uv.y);
	float fan=sin(path*23.+scroll.y*.56)+.65*sin(path*61.-scroll.y*.38);
	float fine=sin(path*144.+scroll.y*.63);
	float ray=pow(max(.0,.51+.26*fan+.08*fine),3.)*(1.-taper);
	float halo=1.-smoothstep(.0,.94,length((uv-vec2(.5-shaft.x*.2,0.))*vec2(1.,.75)));
	vec3 tint=mix(vec3(.015,.092,.134),vec3(.45,.90,.94),halo);
	COLOR=vec4(tint,(.045+.27*ray+.105*halo)*shaft.y + .13*taper+.08*shaft.w);
}
