shader_type spatial;
render_mode cull_back;
#include "res://scripts/interior/scarlet_irradiance.gdshaderinc"
#include "res://shaders/pbr_common.gdshaderinc"
uniform sampler2D pigment : source_color, repeat_disable, filter_linear_mipmap;

varying vec3 local;
varying float seed;
varying float side;

void vertex() {
	local=VERTEX;
	place=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	seed=fract(dot(MODEL_MATRIX[3].xyz,vec3(.714,.389,.157)));
	side=NORMAL.z;
}

void fragment() {
	vec3 varnish=texture(quarry,local.xy*vec2(.48,1.3)+seed).rgb;
	vec3 pool=texture(field,map_at(place.xz)).rgb;
	float row=(local.y-.197)/.586;
	float h=fract(row);
	float lintel=1.-smoothstep(.72,.98,h);
	float recess=smoothstep(.0,.21,h)*.46+.54;
	float taper=smoothstep(.0,.9,local.y)*(1.-.5*smoothstep(3.65,4.54,local.y));
	float brassy=.0;
	vec3 paint=trim_tone(COLOR.rgb);
	if (role==0) {
		vec2 uv=UV;
		// The UVs match the actual near bindings, including each top edge.
		paint=texture(pigment,uv).rgb;
		paint*=1.24*recess*(.71+.29*lintel);
	} else if (role==1) {
		// Real close bindings. Side folds and gilt bands catch the light.
		float edge=step(.83,side);
		vec2 uv=vec2(local.x/3.26+.5,1.-(local.y-.086)/4.29);
		vec3 cover=texture(pigment,uv).rgb;
		float leaf=smoothstep(.56,.70,paint.r)*smoothstep(.37,.54,paint.g);
		brassy=max(leaf,smoothstep(.48,.74,cover.r));
		vec3 tooling=cover*(.89+paint*.76);
		vec3 gold=mix(vec3(.47,.27,.14),vec3(.91,.67,.36),varnish.r);
		paint=mix(paint*.62,mix(tooling,gold,leaf),edge);
		paint*=recess*(.82+.18*lintel);
	} else {
		brassy=smoothstep(.69,.82,paint.r);
		paint*=.76+.12*side;
		// Wear on the side cheeks. A slightly rubbed band down each
		// vertical edge, matt in the middle, warm below the top moulding.
		float band=smoothstep(1.45,1.62,abs(local.x));
		float shear=1.-smoothstep(.05,.77,abs(local.y-4.1));
		paint*=.97+band*(.19+.48*shear+.25*varnish.g);
		paint+=vec3(.047,.032,.022)*band;
	}
	vec3 tone=mix(vec3(1.09,.89,.83),vec3(.80,.91,1.09),seed);
	// Different cabinets read like collections rather than cloned rows.
	float volume=fract(seed*21.2+floor(row)*.617);
	if (role!=2) {
		paint=mix(paint,paint.brg,smoothstep(.54,.86,volume)*.37);
		tone*=.88+.25*volume;
	}
	float bark=(.81+.34*varnish.r+.17*(varnish.g-.5));
	float n=1.-smoothstep(.45,2.21,abs(local.y-2.64));
	vec3 spill=vec3(1.,.72,.43)*pool.g*n;
	vec3 light=vec3(.71,.72,.80)+.76*spill+.18*daylight;
	ALBEDO=paint*tone*bark*light*(.65+.35*taper);
	ROUGHNESS=pbr_spec_aa(NORMAL, clamp(.75-.42*brassy+.18*(varnish.g-.5),.20,.96));
	METALLIC=clamp(.68*brassy,0.0,0.85);
	SPECULAR=.46;
	vec3 wn_rr=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 wv_rr=normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 ibl_rr=pbr_indoor_ibl(wn_rr, wv_rr, ALBEDO, ROUGHNESS, METALLIC, 0.044, 0.82);
	EMISSION=paint*(.079+.30*spill)+ibl_rr;
}

void light() {
	vec3 diff_brdf;
	vec3 spec_brdf;
	pbr_direct_brdf(NORMAL, VIEW, LIGHT, ALBEDO, ROUGHNESS, METALLIC, 0.044, diff_brdf, spec_brdf);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * diff_brdf;
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * spec_brdf;
}
