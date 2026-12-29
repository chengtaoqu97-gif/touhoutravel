shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, ambient_light_disabled;
#include "res://shaders/hemisphere.gdshaderinc"
#include "res://shaders/weather_light.gdshaderinc"
#include "res://shaders/moon_sites.gdshaderinc"
global uniform float genso_daylight;
global uniform float genso_dusk;
global uniform vec3 genso_sun_direction;
uniform sampler2D brush:repeat_enable,filter_linear_mipmap;
uniform sampler2D timber:repeat_enable,filter_linear_mipmap;
uniform sampler2D granite:repeat_enable,filter_linear_mipmap;
uniform sampler2D glaze:repeat_enable,filter_linear_mipmap;
uniform bool temple=false;
uniform bool planted=false;
varying vec3 local_pos;
varying vec3 scene_pos;
varying vec3 nrm;
varying vec3 fill;
varying float tint;
varying flat int kind;
void vertex(){
	kind=int(round(COLOR.a*32.));
	vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	nrm=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	local_pos=VERTEX;
	scene_pos=world;
	tint=1.;
	if(planted){
		vec3 origin=MODEL_MATRIX[3].xyz;
		tint=.83+.23*fract(sin(dot(origin.xz,vec2(.67,.92)))*112.5);
		float wind=sin(world.x*.33+world.z*.24+TIME*1.84)+.39*sin(world.z*.75+TIME*2.7);
		float lever=clamp(VERTEX.y/15.,0.,1.);
		VERTEX.x+=(.26*lever*lever+(kind==9?.033:0.))*wind;
		VERTEX.z+=.075*lever*sin(TIME*2.1+world.x);
	}else if(kind==9){
		VERTEX.x+=sin(TIME*1.7+world.z*1.65+world.x)*.037;
	}
	cloud_penumbra=sky_occlusion(world);
	fill=hemisphere_fill(nrm,world,genso_daylight,vec3(1.));
}

void fragment(){
	vec3 p=local_pos;
	vec3 w=scene_pos;
	vec3 face=normalize(nrm);
	vec3 axis=abs(face);
	vec2 uv=axis.y>.71?p.xz:vec2(axis.x>axis.z?p.z:p.x,p.y);
	vec3 col=COLOR.rgb*tint;
	float day=genso_daylight;
	float lamp=1.-smoothstep(.06,.84,day);
	float range_m=distance(w,CAMERA_POSITION_WORLD);
	float close=1.-smoothstep(17.,56.,range_m);
	float spec=.17;
	float rough=.76;
	vec3 glow=vec3(0.);
	int k=kind;
	if(k==0){
		vec2 tiles=(abs(face.x)>abs(face.z)?p.zx:p.xz)*vec2(3.87,3.32);
		float curve=cos(tiles.x*TAU);
		float seam=1.-smoothstep(.015,.126,fract(tiles.y));
		float variation=sin(dot(floor(tiles),vec2(74.731,8.92)))*.078;
		col*=.69+.16*texture(glaze,uv*.58).r+close*(curve*.135-.21*seam+variation);
		glow+=vec3(.024,.038,.065)*day*max(.1,face.y);
		spec=.115;rough=.78;
	}else if(k==1 || k==4){
		vec2 grain=uv*(axis.y>.7?vec2(.28,1.5):vec2(2.2,.26));
		col*=.66+.63*texture(timber,grain).r;
		rough=k==4?.53:.69;
	}else if(k==3){
		vec3 g=texture(granite,uv*.93).rgb;
		col*=.68+.54*g.r;
		float moss=smoothstep(.45,.71,g.g)*(1.-smoothstep(.08,.45,p.y));
		col=mix(col,col*vec3(.67,.84,.69),moss*.41);
		if(temple && p.y<.07 && abs(p.x)<2.93 && p.z>6.8){
			vec2 joints=abs(fract(p.xz/vec2(.90,.51))-.5);
			float bevel=smoothstep(.452,.492,max(joints.x,joints.y));
			col*=.83-.275*bevel*close+.06*sin(dot(floor(p.xz/vec2(.90,.51)),vec2(3.42,1.13)));
		}
	}else if(k==5){
		rough=.35;spec=.51;glow=col*.075;
	}else if(k==6 || k==7){
		float flicker=.955+.045*sin(TIME*2.7+w.x);
		float light=k==6?.11+.54*lamp:.42+.76*lamp;
		glow=vec3(1.,.592,.314)*light*flicker;
		col*=.54;
	}else if(k==9){
		float sun=abs(dot(face,genso_sun_direction));
		glow=col*(.135+.21*day+.13*sun*sun*day);
		col*=.68;
		spec=.025;
	}else if(k==11){
		vec3 noise=texture(brush,p.xz*.17).rgb;
		float path=(1.-smoothstep(.94,1.87,abs(p.x-bamboo_path(p.z))+noise.x*.3))*smoothstep(23.,28.,p.z);
		float court=1.-smoothstep(22.,28.,max(abs(p.x),abs(p.z)));
		vec3 moss=vec3(.195,.284,.117)*(.66+.73*noise.g);
		col=mix(moss,vec3(.44,.414,.308),court*.60);
		col=mix(col,vec3(.58,.469,.31),path);
		col*=.56+texture(granite,p.xz*.74).r*.88;
		float spots=texture(brush,p.xz*.052+TIME*.002).b;
		col*=.70+.44*smoothstep(.24,.69,spots);
	}else if(k==13){
		float node=abs(fract(p.y*2.17)-.5);
		float band=1.-smoothstep(.012,.062,node);
		float silk=sin((p.x+p.z)*385.+p.y)*.056;
		col*=.81+silk+.24*smoothstep(.0,9.,p.y)-.29*band+.23*(1.-smoothstep(.002,.023,abs(node-.052)));
		col+=vec3(.038,.057,.018)*smoothstep(.04,.92,p.y);
		glow=col*vec3(.09,.135,.067)*day;
		rough=.44;spec=.31;
	}
	if(!planted){
		float edge=temple?abs(abs(p.x)-5.6):min(abs(p.z),abs(p.x-11.));
		float pools=1.-smoothstep(.3,3.4,edge);
		glow+=col*lamp*vec3(.74,.305,.104)*pools*(1.-smoothstep(2.8,5.2,p.y));
	}
	vec3 light=fill+mix(vec3(.159,.194,.27),vec3(.304,.284,.257),day);
	if(planted){
		float dapple=.74+.26*sin(w.x*1.75+w.z*.51+sin(w.y*.66+TIME*.23));
		col*=mix(vec3(.71,.81,.83),vec3(.96,.98,.9),dapple);
		if(!temple) {
			float shelter=1.-smoothstep(1.,15.,p.y);
			col*=mix(.62,1.,dapple*(1.-shelter*.75));
			glow*=.52;
		}
	}else if(k!=7 && k!=6){
		glow+=col*lamp*vec3(.094,.068,.057);
	}
	float mist=1.-exp(-max(range_m-9.,0.)*(temple?.0031:.0094));
	vec3 haze=mix(vec3(.045,.11,.205),vec3(.42,.59,.614),day);
	haze=mix(haze,vec3(.645,.53,.445),genso_dusk*.72);
	glow=mix(glow,haze,mist*.71);
	col*=1.-mist*.82;
	ALBEDO=sky_shade(col,cloud_penumbra);
	EMISSION=glow+light*col;
	ROUGHNESS=rough;
	SPECULAR=spec;
}
