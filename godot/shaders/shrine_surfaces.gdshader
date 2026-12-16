shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/hemisphere.gdshaderinc"
#include "res://shaders/rider_contact.gdshaderinc"
global uniform float genso_daylight;
global uniform float genso_visual_quality;
global uniform float genso_night;
varying vec3 paint_world;
global uniform float genso_dusk;
uniform int surface = 0;
uniform sampler2D patina : filter_linear_mipmap_anisotropic, repeat_enable;
uniform mat4 world_to_shrine;
varying vec3 shrine_p;
varying vec3 local_p;
varying vec3 part_size;
varying vec3 face;
varying vec3 root_normal;
varying vec3 center;
varying vec4 tint;

void vertex() {
	paint_world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	mat4 part = world_to_shrine * MODEL_MATRIX;
	shrine_p = (part * vec4(VERTEX,1.)).xyz;
	local_p = VERTEX;
	part_size = vec3(length(part[0].xyz),length(part[1].xyz),length(part[2].xyz));
	face = NORMAL;
	root_normal = normalize(mat3(part[0].xyz/part_size.x,part[1].xyz/part_size.y,part[2].xyz/part_size.z)*NORMAL);
	center = part[3].xyz;
	tint = COLOR;
}

vec2 planar(vec3 p,vec3 n) {
	vec3 w = abs(n);
	if(w.y>=w.x && w.y>=w.z) { return p.xz; }
	return w.z>=w.x ? p.xy : p.zy;
}

vec2 timber_uv() {
	vec3 uvw=local_p*part_size;
	vec3 n=abs(face);
	vec2 uv;
	if(part_size.y>max(part_size.x,part_size.z)) {
		uv=vec2(uvw.y,n.x>n.z?uvw.z:uvw.x);
	}else if(part_size.x>part_size.z) {
		uv=vec2(uvw.x,n.y>n.z?uvw.z:uvw.y);
	}else{
		uv=vec2(uvw.z,n.x>n.y?uvw.y:uvw.x);
	}
	if(max(abs(part_size.x-1.),max(abs(part_size.z-1.),abs(part_size.y-1.))) < .001) {
		uv = planar(shrine_p,root_normal);
	}
	return uv*vec2(.35,1.22) + fract(center.xy*.371+center.zx*.247);
}

void fragment() {
	vec3 p=shrine_p;
	vec3 base=tint.rgb;
	float enclosure=(1.-smoothstep(4.35,5.65,abs(p.x)))*(1.-smoothstep(3.97,5.16,abs(p.z+3.58)));
	float porch=(1.-smoothstep(1.85,2.64,abs(p.x)))*(1.-smoothstep(1.07,1.72,abs(p.z-1.1)));
	float overhead=max(enclosure,porch)*(1.-smoothstep(3.64,4.22,p.y));
	float occlusion=1.;
	float relief=0.;
	float rough=.92;
	if(surface==0 || surface==1) {
		vec3 detail=texture(patina,timber_uv()).rgb;
		float timber=clamp(.69+detail.r*.53,.69,1.2);
		if(surface==0) {
			base*=timber;
			float pores=smoothstep(.29,.66,detail.g);
			base=mix(base,base*vec3(.79,.70,.61),pores*.32);
			base*=1.+(detail.b-.50)*.42;
			base+=vec3(.078,.052,.026)*smoothstep(.58,.89,detail.r)*(1.-pores*.6);
			relief=(detail.r+.42*detail.b-.25*pores)*.0035;
			rough=.76+.17*pores;
		} else {
			float peeled=smoothstep(.54,.81,detail.g+.05*sin(p.y*3.8+p.x*.47));
			vec3 worn=mix(vec3(.385,.235,.157),base,.43);
			base=mix(base,worn,peeled*.76);
			base*=.83+.32*detail.r;
			base*=1.-.15*(1.-smoothstep(.25,.94,p.y));
			base+=vec3(.052,.028,.011)*smoothstep(.50,.81,detail.b)*(1.-peeled);
			relief=(detail.r*.67+.35*detail.b-.33*peeled)*.0027;
			rough=mix(.36,.77,peeled);
		}
	} else if(surface==2) {
		vec2 uv=planar(p,root_normal)*.80;
		vec3 stone=texture(patina,uv).rgb;
		float mineral=(stone.b-.48)*.21;
		base*=.73+stone.r*.44+mineral;
		base=mix(base,base*vec3(.70,.84,.54),smoothstep(.51,.72,stone.g)*.64);
		float flecks=smoothstep(.58,.86,stone.b);
		base+=vec3(.065,.071,.057)*flecks;
		occlusion*=mix(.81,1.,smoothstep(-.51,.12,local_p.y));
		relief=(stone.r+.44*stone.b-.12*stone.g)*.0080;
		rough=mix(.96,.67,flecks);
	} else if(surface==3) {
		vec3 clay=texture(patina,planar(p,root_normal)*.94).rgb;
		base*=.80+clay.r*.31;
		float salt=smoothstep(.49,.83,clay.g);
		base=mix(base,base*vec3(.76,.88,.98)+vec3(.039,.052,.065),salt*.52);
		base+=vec3(.031,.024,.017)*smoothstep(.58,.89,clay.b);
		relief=(clay.r+.39*clay.b-.18*salt)*.0023;
		rough=.49+.30*salt;
	} else if(surface==6) {
		vec3 cast=texture(patina,planar(p,root_normal)*2.54).rgb;
		base=mix(base,base*vec3(.57,.69,.62),smoothstep(.47,.73,cast.g)*.39);
		relief=cast.b*.00055;
		rough=.34+.18*cast.r;
	} else if(surface==7 || surface==8) {
		vec3 linen=texture(patina,planar(p,root_normal)*2.35).rgb;
		base*=.86+linen.r*.23;
	} else if(surface==5) {
		base*=mix(.64,1.08,clamp(local_p.y*1.3,0.,1.));
	}
	// Soft cavity shade remains attached to the eaves when the building moves.
	float shelter=overhead*mix(.14,.26,smoothstep(.82,3.7,p.y));
	base*=vec3(1.-shelter,1.-shelter*.88,1.-shelter*.59);
	// Soft wear follows the physical eaves, column feet and exposed grain;
	// it cannot slide with the camera or change player collision.
	float weather=1.-smoothstep(.03,.82,p.y);
	if (surface==0 || surface==1) {
		base*=mix(vec3(1.),vec3(.74,.80,.83),weather);
		base*=mix(vec3(1.),vec3(.88,.93,1.05),shelter*2.1);
	} else if (surface==3) {
		base*=mix(vec3(.72,.81,.93),vec3(1.05,1.01,.93),max(0.,root_normal.y));
	} else if (surface==2) {
		base*=mix(vec3(.90,.91,.88),vec3(1.),1.-weather);
	}
	ALBEDO=max(base*.96*occlusion,vec3(.003));
	// Height derivatives come from the same mip-filtered material lookup as the colour.
	if (genso_visual_quality>.43 && -VERTEX.z<65. && (surface<4 || surface==6)) {
		vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
		vec3 right=cross(dy,NORMAL),up=cross(NORMAL,dx);
		float det=dot(dx,right);
		vec3 slope=(right*dFdx(relief)+up*dFdy(relief))*sign(det)/max(abs(det),1e-8);
		float detail_weight=1.-smoothstep(31.,65.,-VERTEX.z);
		NORMAL=normalize(NORMAL-slope*(1.23*detail_weight)/(1.+length(slope)*1.5));
	}
	if (surface==8) {
		EMISSION=vec3(.97,.54,.25)*(.12+.63*genso_night+.31*genso_dusk);
	}
	ROUGHNESS=rough;
	vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	ALBEDO*=1.-rider_contact(paint_world)*smoothstep(.5,.88,n.y);
	EMISSION+=hemisphere_fill(n,paint_world,genso_daylight,ALBEDO);

}

void light() {
	float ndl=clamp(dot(NORMAL,LIGHT),0.,1.);
	float painted=.72*smoothstep(.015,.53,ndl)+.24*smoothstep(.62,.95,ndl);
	float diffuse=mix(ndl,painted,.31);
	DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*(diffuse/PI);
	if(surface==1 || surface==3 || surface==6) {
		float gloss=clamp(1.-ROUGHNESS,0.,1.);
		float h=max(dot(NORMAL,normalize(VIEW+LIGHT)),0.);
		float shine=pow(h,mix(12.,78.,gloss))*ndl*gloss;
		vec3 glint=surface==6 ? vec3(1.,.75,.37)*.49 : vec3(.145,.17,.19);
		SPECULAR_LIGHT+=LIGHT_COLOR*ATTENUATION*shine*glint;
	}
}
