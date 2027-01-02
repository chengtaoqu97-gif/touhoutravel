shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;

#include "res://shaders/foliage_lighting.gdshaderinc"
#include "res://shaders/pbr_common.gdshaderinc"
global uniform float genso_daylight;
global uniform float genso_visual_quality;
global uniform vec3 genso_sun_direction;
uniform sampler2D sprigs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D needles : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bark : source_color, repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 wp;
varying vec3 local;
varying vec3 n;
varying float kind;
varying float wash;

void vertex() {
	kind = UV2.x;
	vec3 base = MODEL_MATRIX[3].xyz;
	local = VERTEX;
	wp = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	n = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	wash = fract(dot(base.xz,vec2(.0311,.233)));
	if (kind>4.5 && genso_visual_quality<.4 && distance(base,CAMERA_POSITION_WORLD)>16.) {
		VERTEX=vec3(0.);
	}
	if (kind>=.5 && kind<3.5) {
		float sway = sin(TIME*1.09+wp.x*.52+wp.z*.46);
		VERTEX.x+=sway*(kind>1.5 && kind<2.5 ? .035 : .013)*smoothstep(.3,3.8,local.y);
	}
}

void fragment() {
	vec3 normal=normalize(n);
	NORMAL=mat3(VIEW_MATRIX)*normal;
	vec3 paint=COLOR.rgb;
	float facing=clamp(normal.y,0.,1.);
	ALPHA = 1.0;
	ALPHA_SCISSOR_THRESHOLD = 0.34;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	if(kind<.5) {
		vec2 uv=vec2(wp.x*.53+wp.z*.75,wp.y*.24);
		vec3 wood=texture(bark,uv+vec2(.026*sin(wp.y*3.6+local.z),0.)).rgb;
		float height=dot(wood,vec3(.31,.60,.09));
		if (genso_visual_quality>.36) {
			NORMAL=bark_normal(NORMAL,VERTEX,height*.038*(1.-smoothstep(10.,34.,-VERTEX.z)));
		}
		paint*=.27+wood*1.91;
		paint*=mix(vec3(.52,.69,.51),vec3(1.),smoothstep(.11,1.77,local.y));
	} else if(kind<1.5) {
		vec4 leaf=texture(sprigs,UV);
		ALPHA = leaf.a;
		paint*=mix(vec3(.55,.69,.64),vec3(1.17,1.10,1.),leaf.g);
		paint=woodland_leaf(paint,leaf.g,smoothstep(1.,6.,local.y),genso_daylight);
	} else if(kind<2.5) {
		float coverage=texture(needles,UV).r;
		ALPHA = coverage;
		ALPHA_SCISSOR_THRESHOLD = 0.287;
		float high=smoothstep(3.,15.,local.y);
		paint*=mix(vec3(.84,.89,.85),vec3(1.07,1.04,.98),high);
		paint*=.52+.89*coverage;
		paint*=mix(vec3(.81,.96,1.12),vec3(1.11,1.09,.88),high);
		paint+=vec3(.052,.061,.025)*smoothstep(.54,.86,coverage)*facing;
	} else if(kind>3.5 && kind<4.5) {
		vec2 uv=wp.xz*.62+wp.y*vec2(-.52,.79);
		vec3 stone=texture(grain,uv).rgb;
		float moss=smoothstep(.59,1.03,stone.g*.76+facing*.55+local.y*.24);
		paint*=.67+.66*stone.r;
		paint=mix(paint,vec3(.175,.228,.133)*(.53+stone.b),moss);
		paint*=mix(.42,1.,smoothstep(-.04,.38,local.y));
	} else if(kind>4.5) {
		paint*=.63+.52*smoothstep(.07,.58,local.y);
	}
	paint*=mix(vec3(.84,.93,1.),vec3(1.04,1.01,.86),wash);
	ALBEDO=paint;
	float base_r = (kind>.5 && kind<2.5) ? .46 : ((kind>3.5 && kind<4.5) ? .68 : .86);
	ROUGHNESS=pbr_spec_aa(NORMAL, base_r);
	METALLIC=0.0;
	vec3 wv_sg = normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 ibl_sg = pbr_ibl_specular(normal, wv_sg, genso_sun_direction, ALBEDO, ROUGHNESS, 0.0, 0.04, genso_daylight, 0.0, .82) * .65;
	EMISSION=paint*(.121+.175*facing)*mix(vec3(.48,.61,.86),vec3(.73,.89,1.),genso_daylight)+ibl_sg;
}

void light() {
	float facing=dot(NORMAL,LIGHT);
	float wrap=kind>.5 && (kind<3.5 || kind>4.5) ? .35 : .14;
	float amount=max(0.,(facing+wrap)/(1.+wrap));
	vec3 diffuse=vec3(amount);
	if(kind>.5 && kind<2.5) {
		diffuse+=woodland_transmission(facing,dot(-LIGHT,VIEW),1.-abs(dot(NORMAL,VIEW)))*.52;
	}
	DIFFUSE_LIGHT+=LIGHT_COLOR*mix(.21,1.,ATTENUATION)*(diffuse/PI);
	if (facing > 0.02 && genso_visual_quality > 0.36) {
		vec3 diff_unused;
		vec3 spec_brdf;
		pbr_direct_brdf(NORMAL, VIEW, LIGHT, ALBEDO, ROUGHNESS, 0.0, 0.042, diff_unused, spec_brdf);
		SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * spec_brdf * ((kind>.5 && kind<2.5) ? .82 : .55);
	}
}
