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
	if (role==0) {
		// Soft upper highlights and aged joints in the metal frame.
		float h=1.-smoothstep(.55,3.9,abs(local.y-.57));
		ALBEDO=tint*(vec3(.36,.28,.33)+metal*(.31*h+.5*crown+.37*edge));
	} else if (role==1) {
		// Heated wax; the tip is cooler than the core.
		ALBEDO=mix(vec3(1.,.96,.80),vec3(1.,.55,.22),edge*edge)+tint*.06;
	} else if (role==2) {
		float tip=smoothstep(-1.2,-.42,local.y);
		vec3 glint=mix(vec3(.45,.39,.53),vec3(.94,.73,.46),tip);
		ALBEDO=glint*(.74+.24*edge)+tint*(.14+.37*crown);
	} else {
		// A scalloped aperture, deeper bevel around real iron mullions and
		// small ripples in the original stained panes, not luminous wallpaper.
		vec3 glass=texture(pigment,UV).rgb;
		vec3 impurity=texture(quarry,UV*vec2(1.15,2.43)+place.zy*.09).rgb;
		float aperture=1.-smoothstep(.39,.51,abs(UV.x-.5));
		float high=1.-smoothstep(.1,.95,UV.y);
		float beam=aperture*(.45+.55*high);
		float haze=.85+.42*impurity.r+.26*(impurity.g-.5);
		float amber=smoothstep(.28,.63,glass.g);
		vec3 dull=mix(vec3(.41,.48,.77),vec3(.85,.73,.95),daylight);
		vec3 sun=mix(vec3(.59,.68,.87),vec3(1.05,.92,.87),daylight);
		vec3 depth=mix(dull,sun,amber);
		vec3 glow=glass*haze*depth*(.64+.53*beam);
		glow+=vec3(.077,.085,.18)*beam*(.7+daylight);
		ALBEDO=glow+vec3(.12,.10,.08)*(crown+.34)*edge;
	}
}
