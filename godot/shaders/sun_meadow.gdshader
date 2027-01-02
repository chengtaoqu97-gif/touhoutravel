shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://shaders/hemisphere.gdshaderinc"
#include "res://shaders/weather_light.gdshaderinc"
#include "res://shaders/ridge_light.gdshaderinc"
#include "res://shaders/sun_trace.gdshaderinc"
#include "res://shaders/pbr_common.gdshaderinc"
global uniform float genso_daylight;
global uniform float genso_dusk;
global uniform vec3 genso_sun_direction;
global uniform vec3 genso_rider_position;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D trail : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sward : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D floret : filter_linear_mipmap, repeat_disable;
uniform sampler2D clusters : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool ground=false;
uniform bool textured=false;
uniform float reach=64.;
varying vec3 pos;
varying vec3 ambient;
varying float flutter;
varying float variation;
varying vec2 ridge;
varying float direct;
varying float head;
varying float stalk_height;
varying float leaf_shadow;

void vertex() {
	pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	stalk_height=smoothstep(.04,1.77,VERTEX.y);
	vec3 origin=MODEL_MATRIX[3].xyz;
	variation=fract(origin.x*17.754+origin.z*29.312);
	float wave=sin(dot(pos.xz,vec2(.32,.22))-TIME*1.76);
	flutter=wave+.4*sin(pos.z*.76-TIME*2.53+wave);
	vec3 n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	leaf_shadow=0.;
	ridge=ridge_visibility(pos.xz);
	if (!ground) {
		float h=clamp(VERTEX.y*.56,0.,1.);
		float lean=h*h*.104*flutter;
		VERTEX.xz+=vec2(lean,.42*lean);
		VERTEX.y-=lean*lean;
		// Sink the last row into its matching canopy before the 8 m tile unloads.
		if (textured) VERTEX.y*=1.-smoothstep(reach-15.,reach-3.,distance(origin,CAMERA_POSITION_WORLD));
		n=normalize(mix(n,vec3(0,1,0),.39));
		vec3 ray=pos-FIELD_MIN+.69*genso_sun_direction;
		leaf_shadow=garden_hit(ray+vec3(0.,.14,0.),.39,.35);
	}
	ambient=hemisphere_fill(n,pos,genso_daylight,vec3(1.));
	cloud_penumbra=sky_occlusion(pos);
}

void fragment() {
	float d=distance(pos,CAMERA_POSITION_WORLD);
	float interior=1.;
	vec3 col=COLOR.rgb;
	float day=genso_daylight;
	vec3 shelter=vec3(1.,1.,0.);
	head=0.;
	float rough=.78;
	if (ground) {
		vec3 mottling=texture(brush,pos.xz*.071).rgb;
		vec3 dust=texture(brush,pos.xz*.71).rgb;
		vec3 gravel=texture(trail,pos.xz*.34+.032*mottling.rg).rgb;
		vec3 roots=texture(sward,pos.xz*.49+.04*dust.rg).rgb;
		float furrow=smoothstep(.15,.76,col.g+.38*(dust.r-.5)+.33*(roots.g-.5));
		vec3 earth=mix(vec3(.41,.30,.19),vec3(.84,.69,.47),.58*gravel.r+.42*mottling.r);
		earth*=.67+.59*gravel.g;
		vec3 bank=mix(vec3(.19,.30,.14),vec3(.60,.66,.34),.53*mottling.g+.31*dust.r+.16*col.b);
		bank*=.47+1.08*roots.g;
		float full=smoothstep(.11,.83,col.r);
		vec3 gold=mix(vec3(.42,.34,.094),vec3(.96,.77,.235),.21*col.b+.54*mottling.r+.26*dust.g+.09*flutter);
		// Blend into distant flower colour as individual heads become subpixel.
		float canopy=smoothstep(18.,52.,d);
		bank=mix(bank,bank*vec3(.71,.82,.64),full);
		vec2 field_uv=pos.xz*.115+.027*(mottling.rg-.5)+.012*flutter;
		vec3 tops=texture(clusters,field_uv).rgb;
		vec3 leaf=mix(vec3(.12,.22,.084),vec3(.32,.45,.143),tops.b);
		vec3 blooms=mix(leaf,gold,tops.r);
		blooms=mix(blooms,vec3(.243,.125,.053),tops.g);
		bank=mix(bank,blooms,full*canopy);
		float rim=max(abs(pos.x+1590.)-204.,abs(pos.z-3668.)-168.);
		interior=1.-smoothstep(-60.,-4.,rim);
		col=mix(bank,earth,furrow);
		col=mix(col,mix(vec3(.118,.171,.097),vec3(.221,.285,.163),mottling.g),smoothstep(-49.,-3.,rim+7.*dust.r));
		rough=mix(.84,.62+.18*gravel.r,furrow);
		if (d<56.) {
			shelter=mix(trace_garden(pos,genso_sun_direction),shelter,canopy);
			vec3 foot=pos-genso_rider_position;
			float contact=(1.-smoothstep(.0,.51,length(foot.xz)))*(1.-smoothstep(.04,.54,abs(foot.y)));
			col*=1.-.42*contact;
		}
	} else {
		head=1.-step(.018,abs(COLOR.a-.5));
		if (textured) {
			if (COLOR.a>.39) {
				vec4 pattern=texture(floret,UV);
				if (pattern.a<.46) discard;
				col=pattern.rgb*mix(vec3(1.03,.89,.84),vec3(1.,1.,1.),head);
				col+=vec3(.025,.033,.06)*(1.-head);
			} else {
				col=vec3(.34,.47,.157);
			}
		} else {
			float heart=1.-step(.012,abs(COLOR.a-.53125));
			head+=heart;
			vec3 green=mix(vec3(.182,.31,.126),vec3(.46,.62,.235),col.g);
			col=mix(green,col,head);
		}
		col*=mix(.81,1.,stalk_height);
		col*=mix(vec3(.86,.76,.68),vec3(1.04,1.035,1.),variation);
		shelter.x=1.-.49*leaf_shadow;
		shelter.y=1.-.19*leaf_shadow;
		col*=1.+.032*flutter;
		NORMAL=normalize(NORMAL+(VIEW_MATRIX*vec4(0.,.24,0.,0.)).xyz);
		// Waxy botanical sunflower leaves vs soft velvety sunlit petals.
		rough=mix(.48,.60,clamp(head,0.,1.));
	}
	float haze=(1.-exp(-.0037*max(0.,d-19.)))*interior;
	vec3 mist=mix(vec3(.048,.105,.195),vec3(.42,.58,.62),day);
	mist=mix(mist,vec3(.65,.52,.43),genso_dusk*.72);
	vec3 fill=ambient*.72+mix(vec3(.084,.104,.156),vec3(.129,.124,.094),day);
	fill*=shelter.y*(1.-ridge.y*.31);
	fill+=vec3(.077,.039,.006)*shelter.z*day;
	direct=mix(1.,shelter.x,day)*(1.-.67*ridge.x);
	ALBEDO=sky_shade(col,cloud_penumbra)*(1.-haze*.76);
	ROUGHNESS=pbr_spec_aa(NORMAL,rough);
	METALLIC=0.0;
	vec3 wn=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 wv=normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 ibl=pbr_ibl_specular(wn,wv,genso_sun_direction,ALBEDO,ROUGHNESS,0.0,0.04,day,genso_dusk,shelter.y)*(1.-haze*.85);
	EMISSION=mix(col*fill+ibl,mist,haze*.8);
}

void light() {
	float ndl=dot(NORMAL,LIGHT);
	vec3 irradiance=ATTENUATION*LIGHT_COLOR*direct;
	vec3 diff_brdf;
	vec3 spec_brdf;
	pbr_direct_brdf(NORMAL,VIEW,LIGHT,ALBEDO,ROUGHNESS,0.0,0.04,diff_brdf,spec_brdf);
	if (ground) {
		float wrap=.14+.73*max(0.,ndl);
		DIFFUSE_LIGHT+=(irradiance/PI)*mix(wrap,diff_brdf.r*PI,.55);
		SPECULAR_LIGHT+=irradiance*spec_brdf*.72;
	} else {
		// Botanical PBR: translucent golden petal backlighting + waxy leaf GGX + velvety Charlie sheen.
		float lit=mix(.16,.305,head)+.32*max(0.,ndl)+.185*max(0.,-ndl);
		DIFFUSE_LIGHT+=(irradiance/PI)*lit;
		float sheen=pbr_charlie_sheen(NORMAL,VIEW,LIGHT,ROUGHNESS);
		vec3 petal_tint=mix(vec3(.96,1.,.84),vec3(1.06,.94,.54),clamp(head,0.,1.));
		SPECULAR_LIGHT+=irradiance*(spec_brdf*.55+petal_tint*sheen*.42);
	}
}
