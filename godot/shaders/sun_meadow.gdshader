shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, diffuse_lambert_wrap, specular_disabled;
#include "res://shaders/hemisphere.gdshaderinc"
#include "res://shaders/weather_light.gdshaderinc"
global uniform float genso_daylight;
global uniform float genso_dusk;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool ground=false;
varying vec3 pos;
varying vec3 ambient;
varying float flutter;
varying float yellow;
varying float seed;
varying vec3 local;
varying float variation;

void vertex() {
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 origin=MODEL_MATRIX[3].xyz;
	variation=fract(origin.x*17.754+origin.z*29.312);
	float wave=sin(dot(pos.xz,vec2(.32,.22))-TIME*1.76);
	flutter=wave+.4*sin(pos.z*.76-TIME*2.53+wave);
	local=VERTEX;
	yellow=0.;
	seed=0.;
	vec3 n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	if (!ground) {
		float h=clamp(VERTEX.y*.56,0.,1.);
		float lean=h*h*.104*flutter;
		VERTEX.xz+=vec2(lean,.42*lean);
		VERTEX.y-=lean*lean;
		seed=1.-step(.012,abs(COLOR.a-.53125));
		yellow=1.-step(.018,abs(COLOR.a-.5));
		n=normalize(mix(n,vec3(0,1,0),.39));
	}
	ambient=hemisphere_fill(n,pos,genso_daylight,vec3(1.));
	cloud_penumbra=sky_occlusion(pos);
}

void fragment() {
	float d=distance(pos,CAMERA_POSITION_WORLD);
	float interior=1.;
	vec3 col=COLOR.rgb;
	float day=genso_daylight;
	if (ground) {
		vec3 mottling=texture(brush,pos.xz*.071).rgb;
		vec3 dust=texture(brush,pos.xz*.71).rgb;
		float furrow=smoothstep(.23,.8,col.g+.34*(dust.r-.5));
		vec3 earth=mix(vec3(.39,.26,.15),vec3(.86,.67,.4),.33*dust.g+.67*mottling.r);
		vec3 bank=mix(vec3(.17,.29,.084),vec3(.58,.68,.29),.46*mottling.g+.36*dust.r+.18*col.b);
		float full=smoothstep(.11,.83,col.r);
		vec3 gold=mix(vec3(.49,.43,.063),vec3(1.,.8,.12),.23*col.b+.59*mottling.r+.19*dust.g+.11*flutter);
		// The canopy print follows the same gust as the plants. Average the
		// amber rings and their darker hearts before they become subpixel.
		vec2 lattice=pos.xz*vec2(1.86,2.07)+.15*flutter;
		lattice.x+=.46*mod(floor(lattice.y),2.);
		vec2 delta=fract(lattice)-.5;
		delta+=(vec2(mottling.g,dust.r)-.5)*.46;
		float radius=length(delta);
		float aa=max(.024,max(fwidth(pos.x),fwidth(pos.z))*1.72);
		float petals=1.-smoothstep(.42-aa,.42+aa,radius);
		float disc=1.-smoothstep(.135-aa,.135+aa,radius);
		vec3 head=mix(vec3(.14,.235,.069),gold,petals);
		head=mix(head,vec3(.21,.087,.03),disc);
		gold=mix(head,gold*vec3(.76,.74,.87),smoothstep(.11,.5,aa));
		float canopy=smoothstep(6.,39.,d);
		bank=mix(bank,bank*vec3(.62,.75,.43),full);
		bank=mix(bank,gold,full*canopy);
		float rim=max(abs(pos.x+1590.)-204.,abs(pos.z-3668.)-168.);
		interior=1.-smoothstep(-60.,-4.,rim);
		col=mix(bank,earth,furrow)*mix(.64,.87,full);
		col=mix(col,mix(vec3(.118,.171,.097),vec3(.221,.285,.163),mottling.g),smoothstep(-49.,-3.,rim+7.*dust.r));
		vec2 stage=abs(pos.xz-vec2(-1602.,3676.));
		col*=.52+.48*smoothstep(3.6,6.6,max(stage.x,stage.y));
	} else {
		col*=mix(vec3(.91,.85,.68),vec3(1.09,1.07,1.),variation);

		col*=mix(vec3(.565,.561,.625),vec3(.686,.537,.265),yellow);
		col*=1.+.055*flutter;
		float close=1.-smoothstep(1.2,6.5,d);
		if (close>.0 && yellow+seed>.0) {
			vec3 p=local*vec3(340.,320.,240.);
			float fleck=sin(p.x+p.z)*sin(p.y-p.z);
			col+=vec3(.12,.064,.017)*seed*close*(1.+fleck);
			col*=1.+yellow*close*.093*sin(p.x*.5+p.y*.3+p.z);
		}
		NORMAL=normalize(NORMAL*(FRONT_FACING?1.:-1.)+(VIEW_MATRIX*vec4(0.,.32,0.,0.)).xyz);
		BACKLIGHT=col*vec3(.21,.14,.08);
	}
	float haze=(1.-exp(-.0029*max(0.,d-28.)))*interior;
	vec3 mist=mix(vec3(.048,.105,.195),vec3(.42,.58,.62),day);
	mist=mix(mist,vec3(.65,.52,.43),genso_dusk*.72);
	vec3 fill=ambient+mix(vec3(.093,.126,.186),vec3(.23,.221,.19),day);
	ALBEDO=sky_shade(col,cloud_penumbra)*(1.-haze*.76);
	EMISSION=mix(col*(fill+yellow*vec3(.205,.17,.064)*day),mist,haze*.8);
	ROUGHNESS=.86;
}
