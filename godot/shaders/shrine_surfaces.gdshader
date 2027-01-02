shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;

#include "res://shaders/hemisphere.gdshaderinc"
#include "res://shaders/hakurei_lamps.gdshaderinc"
#include "res://shaders/rider_contact.gdshaderinc"
#include "res://shaders/pbr_common.gdshaderinc"
global uniform float genso_daylight;
global uniform float genso_visual_quality;
global uniform float genso_night;
global uniform vec3 genso_sun_direction;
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

#include "res://shaders/weather_light.gdshaderinc"

void vertex() {
	paint_world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	cloud_penumbra=sky_occlusion(paint_world);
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
	float night=smoothstep(.15,.91,genso_night+.46*genso_dusk);
	float daylight=1.-night;
	float close=1.-smoothstep(14.,46.,-VERTEX.z);
	vec3 warmth=vec3(0.);
	float enclosure=(1.-smoothstep(4.35,5.65,abs(p.x)))*(1.-smoothstep(3.97,5.16,abs(p.z+3.58)));
	float porch=(1.-smoothstep(1.85,2.64,abs(p.x)))*(1.-smoothstep(1.07,1.72,abs(p.z-1.1)));
	float overhead=max(enclosure,porch)*(1.-smoothstep(3.64,4.22,p.y));
	float occlusion=1.;
	float relief=0.;
	float rough=.92;
	if(surface==0 || surface==1) {
		vec2 grain_uv=timber_uv();
		vec3 detail=texture(patina,grain_uv).rgb;
		// Long fibers follow the piece's axis. Edges reveal the lighter substrate.
		// Exclude the face normal from the edge test. A box face always
		// has one coordinate at +/-0.5, which used to bleach the whole side.
		vec3 edges=(.5-abs(local_p))*part_size + step(vec3(.72),abs(face));
		float trim=1.-smoothstep(.002,.019,min(edges.x,min(edges.y,edges.z)));
		float fibers=0.;
		if(genso_visual_quality>.38) {
			float band=grain_uv.y*18.+detail.g*1.4+detail.b*.57;
			float keep=1.-smoothstep(.14,.50,fwidth(band));
			fibers=(sin(band*TAU)+.32*sin(band*TAU*.48))*keep*close;
		}
		float timber=clamp(.54+detail.r*.87+.115*fibers,.57,1.28);
		if(surface==0) {
			base*=timber;
			float pores=smoothstep(.29,.66,detail.g);
			base=mix(base,base*vec3(.79,.70,.61),pores*.32);
			base*=1.+(detail.b-.50)*.42;
			base+=vec3(.078,.052,.026)*smoothstep(.58,.89,detail.r)*(1.-pores*.6);
			relief=(detail.r+.42*detail.b-.25*pores+.12*fibers)*.0048;
			rough=.66+.22*pores;
			base*=mix(vec3(.71,.73,.77),vec3(.95,.89,.84),detail.g);
			base+=vec3(.029,.020,.009)*trim*detail.r*close;
		} else {
			float peeled=smoothstep(.54,.81,detail.g+.05*sin(p.y*3.8+p.x*.47));
			vec3 worn=mix(vec3(.385,.235,.157),base,.43);
			base=mix(base,worn,peeled*.76);
			base*=.76+.44*detail.r+.045*fibers;
			base*=1.-.15*(1.-smoothstep(.25,.94,p.y));
			base+=vec3(.052,.028,.011)*smoothstep(.50,.81,detail.b)*(1.-peeled);
			relief=(detail.r*.67+.35*detail.b-.33*peeled)*.0027;
			rough=mix(.32,.73,peeled);
			base*=vec3(.94,.88,.85);
			base+=vec3(.11,.057,.019)*trim*close*(1.-peeled);
			// Sun-faded pigment gives way to the dark heartwood at the base.
			base*=.76+.24*smoothstep(.35,1.17,p.y+.16*detail.b);
		}
	} else if(surface==2) {
		vec2 uv=planar(p,root_normal)*.80;
		vec3 stone=texture(patina,uv).rgb;
		float mineral=(stone.b-.48)*.21;
		base*=.73+stone.r*.44+mineral;
		// Foot traffic polishes the crown; dirt settles along chips and
		// moisture remains longest in lateral joints and beside the moss wall.
		float stairs=smoothstep(28.7,30.2,p.z);
		float joint=max(abs(local_p.x),abs(local_p.z));
		float chip=smoothstep(.373,.501,joint+.044*(stone.b-.5));
		float verge=smoothstep(1.29,2.51,abs(p.x)+.4*(stone.r-.45));
		float lichen=smoothstep(.55,.81,stone.g+.11*(chip+verge));
		float porous=clamp(.38*chip+.75*verge+.16*stairs,.0,1.);
		base=mix(base,vec3(dot(base,vec3(.28,.59,.13))),.44);
		base*=mix(vec3(.78,.76,.77),vec3(.63,.63,.67),stairs);
		base*=1.-chip*.14-porous*.11;
		vec3 stone_tone=mix(vec3(.88,.91,.94),vec3(1.045,1.02,.96),
			fract(dot(center.xz,vec2(.716,.379))));
		base*=stone_tone;
		base=mix(base,base*vec3(.65,.82,.49),lichen*porous*.72);
		base+=vec3(.022,.024,.028)*(1.-chip)*(1.-verge);
		float flecks=smoothstep(.58,.86,stone.b);
		base+=vec3(.065,.071,.057)*flecks;
		occlusion*=mix(.81,1.,smoothstep(-.51,.12,local_p.y));
		relief=(stone.r+.44*stone.b-.12*stone.g)*.0080;
		rough=mix(.88,.63,flecks)*(1.-.18*(1.-porous));
		relief-=.0033*chip;
	} else if(surface==3) {
		vec3 clay=texture(patina,planar(p,root_normal)*.94).rgb;
		base*=.80+clay.r*.31;
		float salt=smoothstep(.49,.83,clay.g);
		base=mix(base,base*vec3(.76,.88,.98)+vec3(.039,.052,.065),salt*.52);
		base+=vec3(.031,.024,.017)*smoothstep(.58,.89,clay.b);
		relief=(clay.r+.39*clay.b-.18*salt)*.0023;
		base=mix(base,vec3(.94,.985,1.09)*dot(base,vec3(.27,.55,.18)),.56)*.86;
		// Kiln glaze along the rounded, sky-facing lips of the pan tiles.
		float crown=smoothstep(.41,.95,root_normal.y);
		float glaze=crown*(.61+.39*clay.b)*(1.-.58*salt);
		base*=mix(vec3(.72,.77,.89),vec3(1.15,1.17,1.21),crown);
		warmth+=vec3(.035,.053,.086)*glaze*(.54+.46*daylight);
		rough=.57+.18*salt-.29*glaze;
	} else if(surface==6) {
		vec3 cast=texture(patina,planar(p,root_normal)*2.54).rgb;
		base=mix(base,base*vec3(.57,.69,.62),smoothstep(.47,.73,cast.g)*.39);
		relief=cast.b*.00055;
		rough=.34+.18*cast.r;
	} else if(surface==7 || surface==8) {
		vec3 linen=texture(patina,planar(p,root_normal)*2.35).rgb;
		base*=.72+linen.r*.41;
		// Lime plaster has mineral flecks and a cool wash just under the eave.
		if (surface==7) {
			float streak=smoothstep(.37,.73,linen.g*.7+linen.b*.3);
			float reveal=smoothstep(.22,.51,local_p.y+.058*streak)*smoothstep(1.,1.9,part_size.y);
			base*=mix(vec3(.87,.85,.82),vec3(1.02,1.,.96),streak);
			base*=mix(vec3(1.),vec3(.61,.68,.81),reveal);
		}
		// Light shines through the paper only inside the original lattice.
		if(surface==7 && abs(p.x)<4.36 && abs(p.z)<.084 && p.y>1.91 && p.y<3.11) {
			float glow=.80+.20*sin(p.x*1.91+p.y*1.4);
			warmth+=vec3(.73,.424,.069)*(.041+max(night,genso_dusk*.75)*.51)*glow;
		}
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
	// Shadowed windows face blue skylight; the hanging lamps return a
	// warmer, local bounce to the joinery. No per-lamp light pass.
	base*=mix(vec3(.98,.98,1.),vec3(.71,.76,.86),night);
	if (surface==2) {
		// Soft sky in shadow keeps the sides of the stepped balustrade readable.
		warmth+=vec3(.072,.077,.088)*(base+.09)*smoothstep(26.,34.,p.z);
		float landing=smoothstep(28.,32.,p.z)*(1.-smoothstep(1.84,3.4,abs(p.x)));
		warmth+=vec3(.061,.073,.089)*night*landing*(.45+base.r+max(0.,root_normal.y)*.31);
	}
	if (surface<3 || surface==6 || surface==7) {
		base+=vec3(.036,.039,.045)*overhead*daylight;
		warmth+=vec3(.063,.058,.085)*(base+.08)*overhead*max(genso_dusk,night);
		if (night>.001) {
			float halo=hakurei_footlight(p);
			// The stone slabs reflect the nearest pair of lanterns. Evaluate
			// in world space, so the highlights follow the eye along the road.
			if (surface==2 && halo>.001 && root_normal.y>.6) {
				float zi=hakurei_nearest_lamp(p.z);
				vec3 light_dir=normalize(vec3(sign(p.x)*2.97,1.43,zi)-p);
				vec3 reflected=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
				float gleam=smoothstep(.60,.995,dot(light_dir,reflected));
				warmth+=vec3(.69,.30,.075)*night*halo*gleam*(1.-rough);
			}
			vec3 d=vec3(abs(p.x)-3.53,p.y-2.68,p.z-1.12);
			float eaves=max(0.,1.-dot(d,d)*.123);
			float cap=1.-smoothstep(1.45,1.78,p.y);
			warmth+=vec3(1.36,.63,.153)*(base+.19)*night*(halo*cap+eaves*eaves*1.37);
		}
	}
	ALBEDO=max(base*.965*occlusion,vec3(.003));
	ALBEDO=sky_shade(ALBEDO,cloud_penumbra);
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
		// HDR linear radiance (> 1.15) triggers soft multi-mip Bloom post-processing cleanly.
		warmth+=vec3(1.55,.82,.28)*(.08+2.15*night);
	}
	float metal = (surface==6) ? 0.82 : 0.0;
	METALLIC = metal;
	ROUGHNESS = pbr_spec_aa(NORMAL, rough);
	vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 wv=normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	ALBEDO*=1.-rider_contact(paint_world)*smoothstep(.5,.88,n.y);
	// Analytical Sky/Ground PBR IBL reflections on glazed clay roof, lacquer, stone steps & bronze bell.
	vec3 ibl = pbr_ibl_specular(n, wv, genso_sun_direction, ALBEDO, ROUGHNESS, metal, (surface==3 ? 0.055 : 0.04), daylight, genso_dusk, occlusion);
	// The shaded underside still receives diffuse bounce from the court.
	warmth+=vec3(.088,.105,.12)*ALBEDO*(.48+.52*daylight);
	EMISSION=warmth+hemisphere_fill(n,paint_world,genso_daylight,ALBEDO)*(1.-metal*.45)+ibl;

}

void light() {
	float fill=surface==2 ? .24 : .10;
	float eff_atten = mix(fill, 1.0, ATTENUATION);
	vec3 diff_brdf;
	vec3 spec_brdf;
	float f0_d = (surface == 3) ? 0.056 : ((surface == 1) ? 0.052 : 0.04);
	pbr_direct_brdf(NORMAL, VIEW, LIGHT, ALBEDO, ROUGHNESS, METALLIC, f0_d, diff_brdf, spec_brdf);
	DIFFUSE_LIGHT += LIGHT_COLOR * eff_atten * diff_brdf;
	if (LIGHT_IS_DIRECTIONAL && (1.0 - ATTENUATION) > 0.01) {
		DIFFUSE_LIGHT += (1.0 - ATTENUATION) * vec3(0.075, 0.138, 0.258) * (0.45 + 0.55 * genso_daylight) * 0.34;
	}
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * spec_brdf * (surface == 2 ? 0.72 : 1.0);
}
