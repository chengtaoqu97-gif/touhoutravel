shader_type spatial;
render_mode cull_back;
#include "res://shaders/rider_contact.gdshaderinc"

// Existing, consolidated courtyard and facade surfaces only. No new geometry
// layer, screen copy, shadow caster or per-window light. Distances in metres.
uniform sampler2D pigment : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform sampler2D grit : source_color, repeat_enable, filter_linear_mipmap;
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
	float y=point.y-ground_y;
	vec3 face=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec2 tile_uv=UV;
	// At 1.55x site scale the original course covers 5.95 m per 8 bricks.
	// Match the gate's .82 vertical transform to the facade's 1.55.
	if (finish==0) { tile_uv*=vec2(2.41,2.50); }
	if (finish==6) { tile_uv*=vec2(2.41,1.323); }
	if (finish==1 || finish==2) { tile_uv*=1.63; }
	if (finish==7 || finish==4) { tile_uv*=1.62; }
	if (finish==8) {
		// The mouldings have solid vertex colour but no authored UV atlas.
		// Stone flecks follow a stable local projection along each face.
		vec3 a=abs(face);
		tile_uv=a.y>max(a.x,a.z) ? point.xz : vec2(a.x>a.z ? point.z : point.x,y);
		tile_uv*=.98;
	}
	vec3 tex=texture(pigment,tile_uv).rgb;
	vec3 paint=tex*COLOR.rgb;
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
	if (finish<=2 || finish==6) {
		// The facade's original tangent-space brick, tile and ashlar normals.
		if (finish<=2) {
			NORMAL_MAP=texture(relief,tile_uv).rgb;
			NORMAL_MAP_DEPTH=mix(.61,1.15,proximity);
		}
		float foot=1.-smoothstep(.06,3.5,y+tone.g*.6);
		float clay=dot(tex,vec3(.40,.46,.14));
		float mortar=smoothstep(.33,.60,clay);
		vec3 glaze=finish==1 ? vec3(.57,.62,.78) : vec3(.78,.83,.87);
		paint*=glaze*(1.-.14*foot-.104*pockets*detail);
		paint=mix(paint,paint*vec3(.73,.90,.79),foot*(.32+.54*tone.b));
		paint*=1.+(mortar-.36)*.11;
		float value=dot(paint,vec3(.27,.57,.16));
		paint=mix(paint,vec3(value),finish==1 ? .26 : .14);
		if(finish==6 || finish==0) {
			float dirt=1.-smoothstep(.02,.93,y+.28*tone.b);
			float wash=smoothstep(.31,.75,tone.b*.65+tone.r*.35);
			float wall_shade=1.-smoothstep(.73,1.7,y);
			paint*=mix(vec3(.82,.87,.93),vec3(1.01,1.01,.98),wash);
			paint=mix(paint,paint*vec3(.33,.55,.34),dirt*.56);
			paint+=vec3(.016,.018,.022)*(1.-wall_shade);
		} else if(finish==2) {
			// Cool stone retains a readable silhouette in the eaves' shade.
			paint+=vec3(.09,.105,.119)*(.58+clay*.7);
		}
		rough=finish==1 ? .49+.24*mortar : .72+.18*mortar;
		EMISSION=(paint+.108)*vec3(.133,.137,.166)*(.4+.60*sun);
	} else if (finish==7) {
		// Darker hedge roots under irregular, green-gold tips.
		float canopy=smoothstep(.02,.63,face.y+.24*tone.r);
		float hedge=dot(paint,vec3(.22,.63,.15));
		paint=mix(paint,vec3(hedge)*vec3(.76,.88,.67),.39);
		paint*=mix(vec3(.52,.53,.62),vec3(.92,.86,.75),canopy);
		paint*=.80+.46*tone.b;
		rough=.91;
		EMISSION=vec3(.011,.018,.012)*sun;
	} else if (finish==8) {
		float grain=dot(tex,vec3(.22,.63,.15));
		float luma=dot(COLOR.rgb,vec3(.27,.57,.16));
		float crest=smoothstep(.27,.56,luma);
		vec3 limestone=mix(COLOR.rgb,vec3(luma),.22+.21*crest);
		float up=clamp(face.y,0.,1.);
		float staining=(1.-smoothstep(.05,1.69,y))*(.58+.51*tone.r);
		float exposed=mix(.94,1.1,up);
		paint=limestone*mix(.73,1.01,grain)*exposed;
		paint*=1.-.24*staining-.19*pockets;
		paint+=vec3(.031,.029,.030)*(.5+grain);
		EMISSION=(paint+.041)*vec3(.127,.147,.177)*(.4+.60*sun);
		rough=.84-.14*up;
	} else if (finish==5) {
		// Leaded glass takes a grazing cool reflection in daylight and turns
		// warm at night. Keep every mullion from the authored window atlas.
		float rim=(1.-sky)*(1.-sky);
		float glint=smoothstep(.06,.48,tex.r);
		vec3 reflection=vec3(.085,.143,.22)*sun*(.6+rim)*(.65+.35*glint);
		paint*=vec3(.78,.74,.92);
		EMISSION=tex*(vec3(.32,.26,.31)+dusk_lamp*1.18)+reflection;
		METALLIC=.09;
		rough=.24+.16*(1.-glint);
	} else {
		float variation=smoothstep(.16,.77,tone.g*.68+tone.b*.32);
		if (finish==3) {
			paint*=mix(vec3(.38,.45,.49),vec3(.74,.71,.59),variation);
			rough=.95;
		} else {
			paint*=mix(vec3(.59,.61,.67),vec3(.86,.84,.81),variation);
			rough=.87+.07*pockets;
		}
		float grain=dot(tex,vec3(.23,.60,.17));
		paint*=1.+detail*(grain-.6)*.39;
		float damp=smoothstep(.32,.67,tone.b)*(.80-.45*tone.g);
		paint*=mix(vec3(1.),vec3(.72,.83,.87),damp);
		rough-=.08*damp;
		// Retain the original garden texture and its large-scale beds.
		// One shared near-field grain lookup on the two horizontal mats only.
		if (genso_visual_quality>.46) {
			float grit_value=dot(texture(grit,point.xz*.41).rgb,vec3(.23,.61,.16));
			paint*=1.+clamp((grit_value-.46)*.71,-.19,.19)*detail;
		}
	}
	if (finish==3 || finish==4 || finish==8) {
		paint*=1.-rider_contact(point)*smoothstep(.5,.88,face.y);
	}
	ALBEDO=max(paint,vec3(.002));
	ROUGHNESS=rough;
}
