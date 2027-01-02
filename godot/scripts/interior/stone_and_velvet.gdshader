shader_type spatial;
render_mode cull_back;
#include "res://scripts/interior/scarlet_irradiance.gdshaderinc"
#include "res://shaders/pbr_common.gdshaderinc"

uniform sampler2D pigment : repeat_enable, filter_linear_mipmap_anisotropic;
varying float vertical;

void vertex() {
	place=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vertical = NORMAL.y;
}

void fragment() {
	vec3 tint=trim_tone(COLOR.rgb);
	vec3 radiance=texture(field,map_at(place.xz)).rgb;
	float grain=.0;
	float polish=.78;
	vec3 mineral=vec3(.5);
	vec3 bounce=vec3(0.);
	vec3 tex=vec3(1.);
	if (role!=3) tex=texture(pigment,UV).rgb;
	vec3 paint=tex*tint;
	bool walks=vertical>.91;
	float precision_factor=smoothstep(.1,.98,genso_visual_quality);
	float near_weight=1.-smoothstep(8.,26.,-VERTEX.z);
	if (walks) {
		float occlusion=radiance.r*foot_shadow(place);
		vec3 pool=lamp(radiance);
		vec3 ambience=mix(vec3(.42,.48,.62),vec3(.59,.61,.68),daylight);
		if (room==1) {
			// The floor is beneath two timber galleries. Retain a blue penumbra.
			ambience=vec3(.54,.62,.72);
		}
		if (role==3) {
			vec2 pattern=UV;
			if (room==1) {
				// Sixfold silk tracery around the oculus. One continuous
				// circumferential border; the inner carpet remains quiet in battle.
				float r=length(place.xz);
				if (r<11.94) {
					vec2 dir=place.xz/max(.01,r);
					vec2 triple=dir*(4.*dir*dir-3.);
					float petal=-2.*triple.x*triple.y;
					pattern=vec2(.5+.304*petal,r*.085);
				} else {
					float a=atan(place.z,place.x+.00001)/6.2831853;
					pattern=vec2(clamp((15.58-r)*.128,0.,.49),a*12.);
				}
			}
			float thread=texture(pigment,pattern).r;
			vec3 pile=texture(quarry,place.xz*vec2(.35,.19)).rgb;
			float fibril=.0;
			if (genso_visual_quality>.25) {
				fibril=(texture(quarry,place.xz*vec2(1.76,1.05)).g-.5)*.40;
			}
			vec3 velvet=room==1 ? vec3(.235,.103,.143) : vec3(.392,.098,.126);
			vec3 gilt=room==2 ? vec3(.94,.66,.38) : vec3(.92,.68,.44);
			float embroidery=clamp((thread-.20)*1.12,0.,1.);
			if (room==1) {
				float border=smoothstep(11.6,12.6,length(place.xz));
				embroidery*=mix(.063,.68,border);
				thread=mix(.19,thread,.19+.81*border);
			}
			// Slightly lighter nap where footsteps run along the centre.
			float wear=room==1 ? 0. : 1.-smoothstep(.02,.29,abs(UV.x-.5));
			vec3 field_tone=velvet*(.77+thread*1.15)+vec3(.034,.014,.012)*wear;
			paint=mix(field_tone,gilt,embroidery)*(.84+.32*pile.r+fibril);
			paint*=ambience+pool*(room==1 ? .95 : .54);
			bounce=paint*(.070+pool*.086)+pool*vec3(.035,.030,.025);
			polish=.91-.28*embroidery;
		} else {
			// Honed stone has a broad slow colour shift across slabs and
			// a much smaller mineral/roughness scale within each slab.
			mineral=texture(quarry,place.xz*vec2(.193,.267)).rgb;
			grain=mineral.g-.5;
			vec3 accent=vec3(.87,.81,.71);
			if (role==2) {
				vec2 grid=place.xz/1.20;
				vec2 f=abs(fract(grid)-.5);
				float distance_to_joint=.5-max(f.x,f.y);
				float aa=clamp(length(fwidth(grid)),.002,.08);
				float joint=1.-smoothstep(.002,.005+aa,distance_to_joint);
				float cabochon=smoothstep(.875-aa,.875+aa,f.x+f.y);
				float brass=1.-smoothstep(.0,.009+aa,abs(f.x+f.y-.867));
				float alternation=mod(floor(grid.x)+floor(grid.y),2.);
				vec3 light=room==1 ? vec3(.43,.43,.46) : vec3(.66,.59,.54);
				vec3 dark=room==1 ? vec3(.38,.372,.42) : vec3(.53,.47,.46);
				paint=mix(light,dark,alternation);
				paint*=.79+tex.r*.52;
				paint=mix(paint,vec3(.16,.145,.16),cabochon);
				paint=mix(paint,vec3(.77,.56,.31),brass*(1.-aa*10.));
				paint*=1.-joint*(.50-aa*5.);
				polish=.45+cabochon*.18;
			} else if (role==1) {
				paint*=accent*vec3(1.,1.09,1.23);
				// 59 cm x 162.8 cm original marble tesserae. Darken the
				// physical seams so bright base courses do not sparkle through.
				vec2 slabs=abs(fract((vec2(abs(place.x),place.z)-vec2(2.25,4.07))/vec2(.59,1.628)+.5)-.5);
				float lip=1.-smoothstep(.47,.5,max(slabs.x,slabs.y));
				paint*=.76+.24*lip;
				polish=.42;
			} else {
				paint*=vec3(.95,.95,.95);
				if (room==0 && abs(place.x)>2.0 && abs(place.x)<6.81 && place.z>-14.64 && place.z<4.88) {
					paint*=.55;
				}
				polish=.66;
			}
			vec3 micro=vec3(.5,.5,.09);
			if (genso_visual_quality>.25) {
				micro=texture(quarry,place.xz*vec2(.61,.48)).rgb;
				polish+=.17*(micro.g-.5);
			}
			paint*=.68+.36*mineral.r+.22*micro.r+.16*grain;
			paint+=accent*(mineral.b*.16+micro.b*.076);
			paint*=ambience+pool*.70;
			// Wide, rough lamp reflections projected onto a local proxy plane.
			// One filtered field tap, not screen-space reflections / another view.
			bounce=paint*(.076+pool*.12);
			if (genso_visual_quality>.25) {
				vec3 ray=place-CAMERA_POSITION_WORLD;
				float h=max(.47,-ray.y);
				vec2 ceiling=place.xz+ray.xz*((room==0?3.9:7.2)/h);
				vec2 uv=map_at(ceiling);
				vec3 cast=textureLod(field,uv,3.75+grain).rgb;
				vec2 bound=abs(uv-.5);
				float glint=1.-smoothstep(.44,.56,max(bound.x,bound.y));
				float rim=1.-max(.0,dot(NORMAL,VIEW));
				bounce+=lamp(cast)*glint*(.069+.33*rim*rim)*(.9+.34*grain)*precision_factor;
				// Floors near a side window catch a cold upright glint.
				float gleam=smoothstep(.45,.96,radiance.b);
				bounce+=gleam*vec3(.09,.10,.12)*rim*precision_factor;
				vec3 bump=mat3(VIEW_MATRIX)*vec3(grain,0.,micro.g-.5);
				NORMAL=normalize(NORMAL+bump*.065*near_weight);
			}
			polish+=grain*.26;
		}
		paint*=occlusion;
		bounce*=occlusion;
	} else {
		mineral=texture(quarry,UV*.53).rgb;
		paint*=.63+.53*mineral.r;
		if (role==1 && place.y<.02) paint*=.44;
		bounce=paint*(.06+.24*lamp(radiance));
	}
	ALBEDO=max(vec3(.005),paint);
	float metal = (role==2 && walks) ? 0.14 : 0.0;
	METALLIC=metal;
	ROUGHNESS=pbr_spec_aa(NORMAL, clamp(polish,.18,.98));
	SPECULAR=walks ? .50 : .32;
	vec3 wn_sv=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 wv_sv=normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 ibl_sv=pbr_indoor_ibl(wn_sv, wv_sv, ALBEDO, ROUGHNESS, metal, (role==3 ? 0.025 : 0.05), 0.85);
	EMISSION=bounce+ibl_sv;
}

void light() {
	vec3 diff_brdf;
	vec3 spec_brdf;
	pbr_direct_brdf(NORMAL, VIEW, LIGHT, ALBEDO, ROUGHNESS, METALLIC, (role==3 ? 0.025 : 0.048), diff_brdf, spec_brdf);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * diff_brdf;
	if (role == 3) {
		float velvet_sheen = pbr_charlie_sheen(NORMAL, VIEW, LIGHT, 0.58);
		SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * (spec_brdf * 0.35 + vec3(0.95, 0.45, 0.48) * velvet_sheen * 0.45);
	} else {
		SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * spec_brdf;
	}
}
