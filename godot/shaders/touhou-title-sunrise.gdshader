shader_type canvas_item;
render_mode unshaded;
// The valley is a single painting. Animate light in image space so the
// river, lantern and solar disc remain registered at any aspect ratio.
uniform vec2 span = vec2(1.0);
uniform vec2 corner = vec2(0.);
uniform float motion = 1.;
float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
	q += dot(q, q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float mist(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),
		mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),f.x),f.y);
}
void fragment(){
	vec2 uv = corner + UV * span;
	vec3 c = texture(TEXTURE,uv).rgb;
	float t = TIME * motion;
	vec2 d = (uv-vec2(.719,.302))*vec2(2.20,1.);
	float r = length(d);
	float light = 1.-smoothstep(.05,.98,r);
	if (d.y > 0. && light>0.) {
		float a = d.x / max(.001,r);
		float band = mist(vec2(a*16.+.32*sin(t*.39),1.4+.1*t));
		float shafts = smoothstep(.29,.96,band) * smoothstep(.01,.18,d.y);
		c += vec3(1.,.80,.40)*shafts*light*.21;
		if (uv.y>.41 && uv.y<.81 && uv.x>.44 && uv.x<.755) {
			float glints = smoothstep(.52,.93,mist(vec2(uv.x*88.,uv.y*360.-t*2.3)));
			c += vec3(1.,.96,.74)*glints*smoothstep(.16,.36,c.r-c.b)*.43;
		}
	}
	// Wisps of low fog follow the tree line, behind the gate.
	float fog = smoothstep(.36,.57,uv.y)*(1.-smoothstep(.60,.84,uv.y))
		*smoothstep(.17,.38,uv.x)*(1.-smoothstep(.66,.78,uv.x));
	if(fog>.001){
		vec2 at = uv*vec2(7.,20.)+vec2(t*.115,.21*sin(uv.x*18.+t*.3));
		float haze = mist(at)*.76+mist(at*2.4-vec2(.17*t,.0))*.24;
		c=mix(c,vec3(.99,.91,.81),smoothstep(.32,.84,haze)*fog*.31);
	}
	c += vec3(1.,.76,.42)*(.06+.03*sin(t*1.27))*light*light;
	vec2 flame = (uv-vec2(.924,.548))*vec2(2.2,1.);
	c += vec3(1.,.55,.13)*(.14+.06*sin(t*5.)+.03*sin(t*7.3))*(1.-smoothstep(0.,.066,length(flame)));
	float shade = .55*(1.-smoothstep(.04,.52,UV.x))+.12*smoothstep(.65,1.,UV.y);
	COLOR = vec4(mix(c,vec3(.016,.061,.111),shade),1.);
}
