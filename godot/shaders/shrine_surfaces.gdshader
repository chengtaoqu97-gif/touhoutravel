shader_type spatial;
render_mode cull_disabled;

#include "res://shaders/hemisphere.gdshaderinc"
#include "res://shaders/rider_contact.gdshaderinc"
global uniform float genso_daylight;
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
			base=mix(base,base*.69+vec3(.10,.087,.064),smoothstep(.53,.77,detail.g)*.32);
			base*=1.+(detail.b-.53)*.27;
			relief=(detail.r+.28*detail.b)*.0027;
			rough=.82;
		} else {
			vec3 worn=mix(vec3(.37,.205,.127),base,.40);
			base=mix(base,worn,smoothstep(.55,.81,detail.g)*.68);
			base*=.82+.30*detail.r;
			base*=1.-.13*(1.-smoothstep(.25,.94,p.y));
			relief=detail.r*.0017;
			rough=mix(.41,.71,smoothstep(.47,.72,detail.g));
		}
	} else if(surface==2) {
		vec2 uv=planar(p,root_normal)*.80;
		vec3 stone=texture(patina,uv).rgb;
		float mineral=(stone.b-.48)*.21;
		base*=.73+stone.r*.44+mineral;
		base=mix(base,base*vec3(.70,.84,.54),smoothstep(.51,.72,stone.g)*.64);
		base+=vec3(.044,.044,.028)*smoothstep(.64,.84,stone.b);
		occlusion*=mix(.87,1.,smoothstep(-.51,.12,local_p.y));
		relief=(stone.r+.35*stone.b)*.0075;
	} else if(surface==3) {
		vec3 clay=texture(patina,planar(p,root_normal)*.94).rgb;
		base*=.80+clay.r*.31;
		base=mix(base,base*vec3(.82,.91,.93)+vec3(.027,.044,.047),smoothstep(.48,.80,clay.g)*.57);
		relief=(clay.r+.21*clay.b)*.0016;
		rough=.51+.22*clay.g;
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
	ALBEDO=max(base*.96*occlusion,vec3(.003));
	// Height derivatives come from the same mip-filtered material lookup as the colour.
	vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
	vec3 right=cross(dy,NORMAL),up=cross(NORMAL,dx);
	float det=dot(dx,right);
	vec3 slope=(right*dFdx(relief)+up*dFdy(relief))*sign(det)/max(abs(det),1e-8);
	NORMAL=normalize(NORMAL-slope/(1.+length(slope)*1.4));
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
	float diffuse=mix(ndl,painted,.52);
	DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*(diffuse/PI);
	if(surface==1 || surface==3 || surface==6) {
		float gloss=clamp(1.-ROUGHNESS,0.,1.);
		float h=max(dot(NORMAL,normalize(VIEW+LIGHT)),0.);
		float shine=pow(h,mix(12.,78.,gloss))*ndl*gloss;
		vec3 glint=surface==6 ? vec3(1.,.75,.37)*.49 : vec3(.105,.14,.16);
		SPECULAR_LIGHT+=LIGHT_COLOR*ATTENUATION*shine*glint;
	}
}
