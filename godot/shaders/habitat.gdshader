shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/hemisphere.gdshaderinc"
#include "res://shaders/weather_light.gdshaderinc"
#include "res://shaders/pbr_common.gdshaderinc"
global uniform float genso_daylight;
global uniform float genso_dusk;
global uniform vec3 genso_sun_direction;
uniform sampler2D bark : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D stone : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 sea_state = vec4(0.,.7,0.,0.);
uniform bool floating = false;
uniform vec2 detail_range = vec2(24.,32.);
#include "res://shaders/surface_waves.gdshaderinc"
varying vec3 world_p;
varying vec3 fill;
varying flat float kind;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	kind = UV2.x;
	float dist = distance(at,CAMERA_POSITION_WORLD);
	float reach = 1.-smoothstep(detail_range.x,detail_range.y,dist);
	if (floating) {
		vec2 p = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
		float wave = wind_wave(p,INSTANCE_CUSTOM.y*2.,1.-smoothstep(29.,47.,dist)).z;
		VERTEX.y += wave/max(.1,length(MODEL_MATRIX[1].xyz));
	} else if (UV2.y>.001) {
		float wind = dot(at.xz,vec2(.43,.17))-TIME*1.83;
		vec3 shift = vec3(.046,0.,.031)*(sin(wind)+.42*sin(wind*1.72+VERTEX.y));
		VERTEX += shift*mat3(MODEL_MATRIX)*UV2.y*max(VERTEX.y,0.);
	}
	VERTEX *= reach;
	if (!floating) VERTEX.y -= .32*(1.-reach);
	world_p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	cloud_penumbra = sky_occlusion(world_p);
	fill = hemisphere_fill(normalize(MODEL_NORMAL_MATRIX*NORMAL),world_p,genso_daylight,vec3(1.));
	COLOR.rgb *= mix(vec3(.78,.83,.90),vec3(1.04,.96,.79),INSTANCE_CUSTOM.x);
	if (kind>3.5 && !floating && COLOR.b>COLOR.r && INSTANCE_CUSTOM.x>.74) {
		COLOR.rgb = mix(COLOR.rgb,vec3(.99,.83,.57),.73);
	}
}
void fragment() {
	vec3 col = COLOR.rgb;
	float rough = .52;
	if (kind>.5 && kind<1.5) {
		vec2 plane = world_p.xz*.83+world_p.y*vec2(.39,.85);
		vec3 fleck = texture(stone,plane).rgb;
		col *= .60+.86*fleck;
		float moss = smoothstep(.55,.82,texture(stone,plane*.38).r)*smoothstep(.0,.31,col.g-col.r+.12);
		col = mix(col,vec3(.39,.48,.19),moss*.76);
		float wet_rim = 1.-smoothstep(.0,.44,world_p.y);
		col *= mix(vec3(1.),vec3(.59,.71,.76),wet_rim);
		rough = mix(.72 - .14*fleck.b, .24, wet_rim * .85);
	} else if (kind>1.5 && kind<2.5) {
		vec3 fibre = texture(bark,UV).rgb;
		col *= .53+1.22*fibre;
		float lichen = smoothstep(.49,.74,texture(stone,world_p.xz*1.3).g);
		col = mix(col,vec3(.44,.52,.187),lichen*.72);
		rough = .82;
	} else if (kind>2.5 && kind<3.5) {
		float r = length(UV+vec2(.08,.04))+.024*sin(UV.x*12.+UV.y*9.);
		float ring = .5+.5*cos(r*69.);
		col *= .77+.23*ring;
		col = mix(col,vec3(.31,.19,.12),smoothstep(.83,.94,length(UV)));
		rough = .76;
	} else {
		// Floating water lilies & shoreline reeds: waxy wet cuticle.
		rough = floating ? .34 : .46;
	}
	ALBEDO = sky_shade(col,cloud_penumbra);
	ROUGHNESS = pbr_spec_aa(NORMAL, rough);
	METALLIC = 0.0;
	vec3 wn_h = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 wv_h = normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 ibl_h = pbr_ibl_specular(wn_h, wv_h, genso_sun_direction, ALBEDO, ROUGHNESS, 0.0, 0.045, genso_daylight, genso_dusk, .85);
	EMISSION = ALBEDO*(fill+(kind>3.5?.094:.026)*genso_daylight) + ibl_h;
}
void light(){
	float diffuse = dot(NORMAL,LIGHT);
	// Translucent leaves receive light through the back of the blade.
	if (kind<.5 || kind>3.5) diffuse = mix(diffuse,abs(diffuse),.57);
	float wrap = (kind<.5 || kind>3.5) ? .30 : .12;
	float sun = clamp((diffuse+wrap)/(1.+wrap),0.,1.);
	vec3 diff_brdf;
	vec3 spec_brdf;
	pbr_direct_brdf(NORMAL, VIEW, LIGHT, ALBEDO, ROUGHNESS, 0.0, 0.045, diff_brdf, spec_brdf);
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*mix(diff_brdf, vec3(sun/PI), (kind<.5 || kind>3.5) ? .68 : .22);
	SPECULAR_LIGHT += LIGHT_COLOR*ATTENUATION*spec_brdf * .85;
}
