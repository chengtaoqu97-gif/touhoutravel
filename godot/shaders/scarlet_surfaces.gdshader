shader_type spatial;
render_mode cull_back;

// Existing, consolidated courtyard and facade surfaces only. No new geometry
// layer, screen copy, shadow caster or per-window light. Distances in metres.
uniform sampler2D pigment : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform int finish = 0;
uniform float ground_y = 22.75;
global uniform float genso_visual_quality;
global uniform float genso_daylight;
global uniform float genso_dusk;
varying vec3 point;

void vertex() {
	point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec3 tex=texture(pigment,UV).rgb;
	vec3 paint=tex*COLOR.rgb;
	float y=point.y-ground_y;
	float proximity=1.-smoothstep(48.,112.,-VERTEX.z);
	float detail=smoothstep(.15,.94,genso_visual_quality)*proximity;
	float sky=clamp(dot(normalize(NORMAL),VIEW),0.,1.);
	vec3 tone=vec3(.5);
	vec2 projected=point.xz+vec2(.27,-1.)*y;
	vec2 grain_uv=projected*vec2(.085,.060);
	if (finish!=5 && genso_visual_quality>.28) {
		tone=texture(patina,grain_uv).rgb;
	}
	float pockets=clamp((.5-tone.r)*2.4,-.60,.60);
	float sun=genso_daylight;
	vec3 dusk_lamp=vec3(1.,.72,.41)*(1.-sun+.45*genso_dusk);
	float rough=.86;
	if (finish<=2) {
		// The facade's original tangent-space brick, tile and ashlar normals.
		NORMAL_MAP=texture(relief,UV).rgb;
		NORMAL_MAP_DEPTH=mix(.75,1.36,proximity);
		float foot=1.-smoothstep(.06,3.5,y+tone.g*.6);
		float clay=dot(tex,vec3(.40,.46,.14));
		float mortar=smoothstep(.33,.60,clay);
		vec3 glaze=finish==1 ? vec3(.73,.72,.86) : vec3(.86,.83,.82);
		paint*=glaze*(1.-.19*foot-.14*pockets*detail);
		paint=mix(paint,paint*vec3(.73,.90,.79),foot*(.32+.54*tone.b));
		paint*=1.+(mortar-.36)*.10;
		rough=finish==1 ? .49+.24*mortar : .72+.18*mortar;
		EMISSION=paint*vec3(.047,.076,.12)*(.41+.59*sun);
	} else if (finish==5) {
		// Leaded glass takes a grazing cool reflection in daylight and turns
		// warm at night. Keep every mullion from the authored window atlas.
		float rim=(1.-sky)*(1.-sky);
		float glint=smoothstep(.06,.48,tex.r);
		vec3 reflection=vec3(.068,.129,.230)*sun*(.3+rim)*glint;
		paint*=vec3(.78,.74,.92);
		EMISSION=tex*(vec3(.32,.26,.31)+dusk_lamp*1.18)+reflection;
		METALLIC=.09;
		rough=.24+.16*(1.-glint);
	} else {
		float variation=smoothstep(.16,.77,tone.g*.68+tone.b*.32);
		if (finish==3) {
			paint*=mix(vec3(.49,.63,.53),vec3(.84,.91,.66),variation);
			rough=.95;
		} else {
			paint*=mix(vec3(.77,.74,.71),vec3(.94,.91,.86),variation);
			rough=.87+.07*pockets;
		}
		float grain=dot(tex,vec3(.23,.60,.17));
		paint*=1.+detail*(grain-.6)*.27;
	}
	ALBEDO=max(paint,vec3(.002));
	ROUGHNESS=rough;
}
