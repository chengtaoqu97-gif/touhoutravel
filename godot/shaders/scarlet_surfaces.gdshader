shader_type spatial;
render_mode cull_back, ambient_light_disabled;
#include "res://shaders/rider_contact.gdshaderinc"

// Existing, consolidated courtyard and facade surfaces only. No new geometry
// layer, screen copy, shadow caster or per-window light. Distances in metres.
uniform sampler2D pigment : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform sampler2D grit : repeat_enable, filter_linear_mipmap;
uniform int finish = 0;
uniform float ground_y = 22.75;
global uniform float genso_visual_quality;
global uniform float genso_daylight;
global uniform float genso_dusk;
global uniform vec3 genso_sun_direction;
uniform vec2 estate_origin;
varying vec3 point;

#include "res://shaders/weather_light.gdshaderinc"

void vertex() {
	point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	cloud_penumbra=sky_occlusion(point);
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
	// Keep vertical weathering on the masonry even along the side wings.
	vec2 side_uv=vec2(point.z-estate_origin.y,y);
	vec2 front_uv=vec2(point.x-estate_origin.x,y);
	vec2 grain_uv=projected*vec2(.085,.060);
	if (finish<3 || finish==6 || finish==8) {
		grain_uv=(abs(face.z)>abs(face.x) ? front_uv : side_uv)*vec2(.155,.048);
	}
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
		// Break up the kiln tint at a wider scale than the brick courses.
		float fired=smoothstep(.27,.72,tone.g*.82+.18*tone.b);
		vec3 glaze=finish==1 ? vec3(.58,.72,.92) : vec3(.86,.82,.78);
		paint*=glaze*(1.-.14*foot-.104*pockets*detail);
		paint=mix(paint,paint*vec3(.73,.90,.79),foot*(.32+.54*tone.b));
		paint*=1.+(mortar-.36)*.19;
		if (finish==1) {
			float high=clamp(face.y,0.,1.);
			paint*=mix(vec3(.71,.81,.93),vec3(1.04,1.06,1.15),high);
			paint+=vec3(.018,.029,.061)*high*(.52+.48*fired);
		}
		float value=dot(paint,vec3(.27,.57,.16));
		paint=mix(paint,vec3(value),finish==1 ? .26 : .14);
		if(finish==6 || finish==0) {
			float dirt=1.-smoothstep(.02,.93,y+.28*tone.b);
			float wash=smoothstep(.31,.75,tone.b*.65+tone.r*.35);
			float wall_shade=1.-smoothstep(.73,1.7,y);
			paint*=mix(vec3(.82,.87,.93),vec3(1.01,1.01,.98),wash);
			paint=mix(paint,paint*vec3(.33,.55,.34),dirt*.56);
			paint*=mix(vec3(.72,.79,.92),vec3(1.09,1.03,.91),fired);
			paint+=vec3(.011,.014,.019)*(1.-wall_shade);
			paint=mix(paint,paint*vec3(.92,1.07,1.08)+vec3(.058,.049,.037),mortar*.63*proximity);
		} else if(finish==2) {
			// Cool stone retains a readable silhouette in the eaves' shade.
			paint+=vec3(.09,.105,.119)*(.58+clay*.7);
		}
		rough=finish==1 ? .49+.24*mortar : .72+.18*mortar;
		EMISSION=(paint+.108)*vec3(.159,.185,.242)*(.46+.54*sun);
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
		vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		float sky_band=smoothstep(-.16,.28,ray.y);
		vec3 glass_sky=mix(vec3(.041,.068,.081),vec3(.16,.29,.435),sky_band);
		float sun_glint=smoothstep(.95,.999,dot(ray,genso_sun_direction));
		// A sharp solar return inside the broad sky reflection, held back by
		// the lead lines. Below the horizon the glass sees the rose gardens.
		float solar=dot(ray,genso_sun_direction);
		float disc=smoothstep(.992,.9999,solar)*smoothstep(.0,.12,genso_sun_direction.y);
		glass_sky=mix(vec3(.029,.054,.048),glass_sky*1.27,sky_band);
		glass_sky=mix(glass_sky,glass_sky*vec3(1.5,.86,.68),genso_dusk);
		vec3 reflection=glass_sky*sun*(.51+rim)*(.35+.65*glint);
		reflection+=vec3(1.,.72,.38)*sun*glint*(.45*sun_glint+1.47*disc);
		paint*=vec3(.78,.74,.92);
		vec3 stained=mix(tex,vec3(dot(tex,vec3(.54,.33,.13)))*vec3(1.,.55,.21),.28);
		EMISSION=stained*(vec3(.24,.25,.34)+dusk_lamp*1.44)+reflection;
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
		if (genso_visual_quality>.28) {
			vec3 marks=texture(grit,point.xz*.217+tone.rg*.053).rgb;
			float relief_value=finish==3 ? marks.r-.46 : marks.g-.5;
			float falloff=1.-smoothstep(14.,52.,-VERTEX.z);
			paint*=1.+relief_value*(finish==3 ? .76 : 1.24)*falloff;
			paint*=1.+min(marks.b-.5,0.)*.74*falloff;
			paint=mix(paint,vec3(.47,.219,.105),max(marks.b-.50,0.)*1.5*falloff);
		}
	}
	if (finish==3 || finish==4 || finish==8) {
		paint*=1.-rider_contact(point)*smoothstep(.5,.88,face.y);
	}
	// The two honey-glass sconces sit beside the entrance arch.
	// Return warm light to the door surround and steps without OmniLights.
	if (finish!=5 && (sun<.96 || genso_dusk>.0) && y<12.) {
		vec2 q=point.xz-estate_origin;
		vec3 to_lamp=vec3(abs(q.x)-7.9,y-4.81,q.y-22.46);
		float pool=max(0.,1.-dot(to_lamp,to_lamp)*.017);
		float dusk=max(1.-sun,genso_dusk*.78);
		EMISSION+=vec3(1.,.50,.155)*(.26+paint)*pool*pool*.97*dusk;
	}
	ALBEDO=max(paint,vec3(.002));
	ALBEDO=sky_shade(ALBEDO,cloud_penumbra);
	ROUGHNESS=rough;
}

void light() {
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	float painted = 0.68 * smoothstep(0.02, 0.52, ndl) + 0.30 * smoothstep(0.58, 0.94, ndl);
	float diff = mix(ndl, painted, 0.28);
	// Crisp cool cobalt-indigo sky bounce inside shadowed eaves and arches (3.5:1 contrast).
	float fill = (finish == 5) ? 0.24 : (finish == 1 ? 0.14 : 0.11);
	DIFFUSE_LIGHT += LIGHT_COLOR * mix(fill, 1.0, ATTENUATION) * (diff / PI);
	if (LIGHT_IS_DIRECTIONAL && (1.0 - ATTENUATION) > 0.01) {
		DIFFUSE_LIGHT += (1.0 - ATTENUATION) * vec3(0.085, 0.148, 0.275) * (0.45 + 0.55 * genso_daylight) * 0.46;
	}
	// GGX microfacet specular & Schlick Fresnel on slate roof tiles, stained glass, ashlar & courtyard pavers.
	if (ndl > 0.002 && (finish == 1 || finish == 2 || finish == 4 || finish == 5 || finish == 8)) {
		vec3 h = normalize(VIEW + LIGHT);
		float ndh = max(0.0, dot(NORMAL, h));
		float r = clamp(ROUGHNESS, 0.18, 0.90);
		float a2 = r * r;
		a2 = a2 * a2;
		float denom = ndh * ndh * (a2 - 1.0) + 1.0;
		float d_ggx = a2 / max(0.001, PI * denom * denom);
		float f0 = (finish == 5) ? 0.09 : (finish == 1 ? 0.06 : 0.042);
		float f = f0 + (1.0 - f0) * pow(1.0 - max(0.0, dot(h, VIEW)), 5.0);
		vec3 tint = (finish == 5) ? vec3(1.18, 0.86, 0.72) : (finish == 1 ? vec3(0.76, 0.90, 1.12) : vec3(0.98, 0.95, 0.90));
		SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * tint * min(d_ggx * f * 0.65, 1.25) * ndl;
	}
}
