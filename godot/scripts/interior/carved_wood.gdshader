shader_type spatial;
render_mode cull_back;
#include "res://scripts/interior/scarlet_irradiance.gdshaderinc"
#include "res://shaders/pbr_common.gdshaderinc"
uniform sampler2D pigment : repeat_enable, filter_linear_mipmap;
varying vec2 grain_uv;
varying vec3 normal_ws;

void vertex() {
	place=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	normal_ws=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	grain_uv=abs(normal_ws.x)>.5 ? place.zy : place.xy;
	if (abs(normal_ws.y)>.7) grain_uv=place.xz;
}

void fragment() {
	vec3 tint=trim_tone(COLOR.rgb);
	vec3 pools=texture(field,map_at(place.xz)).rgb;
	float above=place.y;
	float tea=0.;
	if (room==0) {
		// Ascending and descending stairs, with one overlap where the
		// right-hand bedroom is directly over the ground-floor tea parlour.
		float stairs=clamp((-place.z-13.)/12.,0.,1.);
		if (place.x>10.64 || (place.x>7.71 && place.y>=4.47 && place.z< -25.)) above-=4.5*stairs;
		if (place.x< -10.04) above+=4.5*stairs;
		vec2 table=vec2(place.x-6.12,abs(place.z+28.09)-2.35);
		tea=(1.-smoothstep(3.72,5.15,dot(table,table)))*(1.-smoothstep(1.14,1.58,abs(place.y)));
	}
	float shoulder=1.-smoothstep(.1,4.,abs(above-2.62));
	float foot=smoothstep(.015,1.1,above);
	float low=1.-smoothstep(3.8,9.5,above);
	vec3 flame=lamp(pools);
	vec3 variation=texture(quarry,grain_uv*vec2(.32,.77)).rgb;
	float fresnel=1.-max(.0,dot(NORMAL,VIEW));
	vec3 paint=tint;
	float rough=.76;
	float metal=.0;
	if (role==0) {
		vec3 walnut=texture(pigment,UV*vec2(1.05,1.8)).rgb;
		// Bookmatched panels: growth rings wander across the grain.
		float burl=variation.g;
		if (genso_visual_quality>.25) burl=texture(quarry,grain_uv*vec2(.43,2.7)).r;
		float pores=grain_uv.y*103.+burl*5.+variation.r*11.;
		float ridges=sin(pores)*.5+sin(pores*1.91)*.25;
		float fade=1.-smoothstep(4.,12.,-VERTEX.z);
		walnut*=.86+.22*burl+fade*.19*ridges;
		paint*=walnut*vec3(.91,1.,.97)+vec3(.042,.039,.037);
		rough=.54-.08*fresnel;
	} else if (role==1) {
		float pattern=texture(pigment,UV*1.43).r;
		// Shallow mounting shadow above the walnut dado and beneath cornice.
		paint*=1.-.31*(1.-smoothstep(0.,.17,abs(above-2.02)));
		vec3 silk=mix(vec3(.30,.13,.156),vec3(.85,.54,.40),pattern*.47);
		// Tea table skirting and padded seats share the wall brocade slot.
		silk=mix(silk,vec3(.73,.33,.40),.75*tea);
		paint*=silk;
		rough=.91;
	} else if (role==2) {
		vec3 deeper=mix(vec3(.68,.61,.63),vec3(.96,.91,.84),tint.r);
		paint*=deeper;
		rough=.67;
	} else if (role==4) {
		vec3 cloth=texture(pigment,UV).rgb;
		paint*=cloth*vec3(1.22,1.11,1.01)*(1.+.31*fresnel);
		rough=.82;
	} else {
		paint*=vec3(.98,.87,.69);
		rough=.36;
		metal=.34;
	}
	// Soft pockets below the slat rails and a broad glow centred on sconces.
	vec3 light=mix(vec3(.43,.48,.59),vec3(.58,.65,.69),daylight)+
		flame*(.20+.61*shoulder)*(.33+.67*low);
	float base=(.63+.37*foot)*(.84+.16*variation.r+.22*(variation.g-.5));
	float bevel=1.+normal_ws.y*.12;
	paint*=light*base*bevel;
	// The small carved tea chairs are below the height of the wall lamps.
	paint+=tint*flame*(.064+.10*foot)*tea;
	if (role==0 && normal_ws.y>.94) {
		// Timber on both upper galleries and the right-hand bedchamber.
		paint*=foot_shadow(place);
		if (room==0 && abs(above)<.08) paint*=.37+.63*pools.r;
	}
	// Feather the metal inlays into the same floor exposure as the carpet.
	if (role==2 && room==1 && place.y<.045 && normal_ws.y>.95) {
		float scale=smoothstep(11.84,14.29,length(place.xz));
		paint=mix(vec3(.36,.18,.19),tint,scale);
		paint*=mix(vec3(.56,.63,.74),vec3(.99,1.14,1.38),pools.b);
		paint*=(.81+.29*variation.r)*foot_shadow(place);
		metal=.12;
	}
	if (role==2 && room==2 && above<1.38) {
		float cone=1.-smoothstep(.6,2.52,abs(abs(place.x)-10.));
		paint*=vec3(.84,.79,.72)+vec3(.54,.44,.27)*cone;
		paint*=.66+.34*smoothstep(.02,.57,above);
	}
	ALBEDO=max(vec3(.005),paint);
	ROUGHNESS=pbr_spec_aa(NORMAL, clamp(rough+.24*(variation.g-.5),.20,.98));
	METALLIC=metal;
	SPECULAR=.46;
	vec3 wv_cw=normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 ibl_cw=pbr_indoor_ibl(normalize(normal_ws), wv_cw, ALBEDO, ROUGHNESS, metal, 0.044, 0.85);
	EMISSION=paint*(.07+.26*flame*shoulder+.06*fresnel)+ibl_cw;
}

void light() {
	vec3 diff_brdf;
	vec3 spec_brdf;
	pbr_direct_brdf(NORMAL, VIEW, LIGHT, ALBEDO, ROUGHNESS, METALLIC, 0.044, diff_brdf, spec_brdf);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * diff_brdf;
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * spec_brdf;
}
