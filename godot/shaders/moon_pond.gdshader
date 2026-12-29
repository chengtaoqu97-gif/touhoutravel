shader_type spatial;
render_mode unshaded, cull_disabled;
global uniform float genso_daylight;
global uniform float genso_dusk;
uniform sampler2D brush:repeat_enable,filter_linear_mipmap;
uniform sampler2D court:repeat_disable,filter_linear_mipmap;
varying vec3 pos;
varying vec3 eye;
void vertex(){
	pos=VERTEX+vec3(-2.1,-.16,11.6);
	eye=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz-VERTEX;
}
void fragment(){
	vec2 a=texture(brush,pos.xz*.187+vec2(TIME*.008,-TIME*.016)).rg-.5;
	vec2 b=texture(brush,pos.xz*.491+vec2(TIME*.023,TIME*.037)).rg-.5;
	vec2 wave=(a*.76+b*.42)*vec2(.072,.121);
	wave.y+=sin(length(pos.xz-vec2(-8.6,8.2))*9.-TIME*2.)*.009;
	vec3 v=normalize(eye);
	vec3 ray=reflect(-v,normalize(vec3(wave.x,1.,wave.y)));
	vec2 edge=mix(vec2(-14.,0.),vec2(11.,22.),step(vec2(.0),ray.xz));
	vec2 t=(edge-pos.xz)/(sign(ray.xz)*max(abs(ray.xz),vec2(.0001))+vec2(.000001));
	vec3 hit=pos+ray*min(t.x,t.y);
	bool lateral=t.x<t.y;
	float band=lateral?(ray.x>0.?2.:3.):(ray.z>0.?1.:0.);
	vec2 uv=vec2(((lateral?hit.z-11.:hit.x+1.5)/32.)+.5,(band+clamp(1.-hit.y/13.,.01,.99))*.25);
	vec4 reflection=texture(court,uv);
	float day=genso_daylight;
	vec3 sky=mix(vec3(.08,.135,.30),vec3(.60,.76,.91),day);
	sky=mix(sky,vec3(.98,.53,.28),genso_dusk*.42);
	vec3 mir=mix(reflection.rgb*(.43+.75*day),sky,step(.985,reflection.a));
	mir+=vec3(1.14,.48,.16)*smoothstep(.3,.9,reflection.a)*(1.-step(.985,reflection.a))*(1.-day);
	float fresnel=pow(1.-clamp(v.y,0.,1.),2.);
	vec3 deep=mix(vec3(.05,.082,.125),vec3(.063,.254,.245),day);
	ALBEDO=mix(deep,mir,.32+.58*fresnel)+vec3(.16,.23,.27)*smoothstep(.036,.069,wave.y)*(.12+.5*day);
}
