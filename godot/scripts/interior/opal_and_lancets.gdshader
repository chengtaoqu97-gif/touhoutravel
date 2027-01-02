shader_type spatial;
render_mode unshaded, cull_back;
// Tiny batched fixtures: facets reflect the surrounding lamplight and the
// upper cool fill. Opaque glass; no frame copy, transparency or extra lights.
#include "res://scripts/interior/scarlet_irradiance.gdshaderinc"
uniform sampler2D pigment : source_color, repeat_disable, filter_linear_mipmap;
varying vec3 local;

void vertex() {
	place=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	local=VERTEX;
}

void fragment() {
	vec3 tint=trim_tone(COLOR.rgb);
	float edge=1.-clamp(dot(VIEW,NORMAL),0.,1.);
	vec3 reflected=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float crown=1.-smoothstep(.01,.23,abs(reflected.y-.14));
	vec3 metal=vec3(.97,.68,.36);
	float fres = 0.04 + 0.96 * pow(edge, 4.0);
	if (role==0) {
		// Soft upper highlights and aged brass joints in the chandelier frame.
		float h=1.-smoothstep(.55,3.9,abs(local.y-.57));
		ALBEDO=tint*(vec3(.34,.26,.31)+metal*(.36*h+.58*crown+.44*fres));
	} else if (role==1) {
		// Heated wax flame & candle core: true linear HDR radiance (>1.0) for organic Bloom.
		vec3 flame_core = mix(vec3(1.65, 1.48, 1.06), vec3(1.38, 0.72, 0.28), edge * edge);
		ALBEDO = flame_core + tint * 0.08;
	} else if (role==2) {
		float tip=smoothstep(-1.2,-.42,local.y);
		vec3 glint=mix(vec3(.45,.39,.53),vec3(1.18,.92,.58),tip);
		ALBEDO=glint*(.74+.32*fres)+tint*(.14+.42*crown);
	} else {
		// A scalloped aperture, deeper bevel around real iron mullions and
		// small ripples in the original stained panes, radiating HDR daylight/moonlight for Bloom.
		vec3 glass=texture(pigment,UV).rgb;
		vec3 impurity=texture(quarry,UV*vec2(1.15,2.43)+place.zy*.09).rgb;
		float aperture=1.-smoothstep(.39,.51,abs(UV.x-.5));
		float high=1.-smoothstep(.1,.95,UV.y);
		float beam=aperture*(.45+.55*high);
		float haze=.85+.42*impurity.r+.26*(impurity.g-.5);
		float amber=smoothstep(.28,.63,glass.g);
		vec3 dull=mix(vec3(.46,.55,.88),vec3(.96,.82,1.08),daylight);
		vec3 sun=mix(vec3(.68,.78,1.02),vec3(1.34,1.16,1.04),daylight);
		vec3 depth=mix(dull,sun,amber);
		vec3 glow=glass*haze*depth*(.74+.64*beam);
		glow+=vec3(.11,.13,.26)*beam*(.75+daylight);
		ALBEDO=glow+vec3(.16,.14,.11)*(crown+.40)*fres;
	}
}
