shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://shaders/hemisphere.gdshaderinc"
#include "res://shaders/pbr_common.gdshaderinc"
global uniform float genso_daylight;
global uniform float genso_night;
global uniform float genso_dusk;
global uniform float genso_cloud_cover;
uniform sampler2D brush : repeat_enable,filter_linear_mipmap;
uniform sampler2D timber : repeat_enable,filter_linear_mipmap;
uniform sampler2D granite : repeat_enable,filter_linear_mipmap;
uniform sampler2D glaze : repeat_enable,filter_linear_mipmap;
uniform sampler2D banks : repeat_disable,filter_linear_mipmap;
#include "res://shaders/street_transport.gdshaderinc"
#include "res://shaders/weather_light.gdshaderinc"
varying vec3 town;
varying vec3 norm;
varying vec3 fill;
varying vec3 eye;
varying flat int finish_id;

void vertex(){
	town=VERTEX;
	cloud_penumbra=sky_occlusion(MODEL_MATRIX[3].xyz+town);
	norm=NORMAL;
	eye=CAMERA_POSITION_WORLD-MODEL_MATRIX[3].xyz-town;
	finish_id=int(round(COLOR.a*32.));
	fill=hemisphere_fill(NORMAL,(MODEL_MATRIX*vec4(VERTEX,1.)).xyz,genso_daylight,vec3(1.));
}

// Reflected ray intersects the appropriate bank elevation. Two projections
// share one texture; ripples move the samples without a second 3D viewport.
vec3 canal_water(vec3 v, float lamp, vec2 p) {
	vec2 f=texture(brush,p*.114+vec2(TIME*.018,.022*TIME)).rg-.5;
	vec2 b=texture(brush,p*vec2(.28,.61)+vec2(-TIME*.049,.023*TIME)+f*.08).br-.5;
	float wave=sin(p.x*2.1+p.y*12.+TIME*2.2+f.x*5.);
	vec2 n=.58*f+.45*b+vec2(0.,wave*.14);
	vec3 ray=reflect(-v,normalize(vec3(n.x*.15,1.,n.y*.23)));
	float side=step(0.,ray.z);
	float t=(mix(.8,28.8,side)-p.y)/((side*2.-1.)*max(.18,abs(ray.z)));
	vec2 hit=vec2(p.x,0.)+ray.xy*t;
	vec2 tex=vec2(.5+hit.x/154.,(side+clamp(1.-hit.y/13.,.004,.996))*.5);
	vec3 refl=texture(banks,tex).rgb;
	float day=genso_daylight;
	float bank=(1.-smoothstep(7.,13.,hit.y))*(1.-smoothstep(65.,78.,abs(hit.x)));
	vec3 sky=mix(vec3(.048,.114,.21),vec3(.58,.767,.865),day);
	sky=mix(sky,vec3(.913,.517,.272),.63*genso_dusk);
	vec3 mirror=mix(sky,refl*mix(.32,1.13,day),bank);
	float window=bank*smoothstep(.47,.94,refl.r)*lamp;
	vec3 pigment=mix(vec3(.042,.177,.222),vec3(.135,.429,.403),.46+.85*n.x+.33*b.y);
	float edge=1.-smoothstep(4.14,5.79,abs(p.y-14.08));
	float bridge=min(abs(p.x-3.84),min(abs(p.x+28.16),abs(p.x-40.96)));
	float shade=mix(.50,1.,edge)*mix(.44,1.,smoothstep(1.48,3.54,bridge));
	float fres=pow(1.-clamp(v.y,0.,1.),2.);
	vec3 color=mix(pigment*(.16+.84*day),mirror,.24+fres*.58)*shade;
	color+=window*vec3(.88,.425,.118)*(.57+.34*wave);
	color+=smoothstep(.28,.50,n.y+n.x*.28)*vec3(.43,.66,.66)*(.20+.68*day);
	float glint=pow(max(dot(ray,genso_sun_direction),0.),164.)*day;
	return color+vec3(1.22,.91,.56)*glint*shade;
}

// Serene courtyard koi-pond surface for Hieda Mansion garden (泉水).
vec3 garden_pond(vec3 v, float lamp, vec2 p) {
	vec2 f=texture(brush,p*.24+vec2(TIME*.010,-TIME*.012)).rg-.5;
	vec2 b=texture(brush,p*.51+vec2(-TIME*.016,TIME*.014)+f*.06).br-.5;
	float ripple=sin(length(p-vec2(23.5,-29.2))*4.2-TIME*1.45+f.x*3.5);
	vec2 n=.5*f+.5*b+vec2(ripple*.06,ripple*.06);
	float day=genso_daylight;
	vec3 sky=mix(vec3(.045,.108,.205),vec3(.56,.75,.85),day);
	sky=mix(sky,vec3(.92,.53,.28),.62*genso_dusk);
	vec3 jade=mix(vec3(.036,.155,.162),vec3(.125,.355,.295),.48+.7*n.x+.3*b.y);
	float rim=1.-smoothstep(2.4,4.4,length(p-vec2(23.5,-29.2)));
	// Intersect the reflected view with the courtyard height field. The
	// lantern channel at that hit drives the streaks on the water surface.
	vec3 ray=reflect(-v,normalize(vec3(n.x*.25,1.,n.y*.23)));
	float mask=0.;
	if(genso_visual_quality>.2 && ray.y<.82){
		for(int i=0;i<7;i++){
			float t=1.7+float(i)*1.68;
			vec4 q=textureLod(street_light,(p+ray.xz*t)/256.+.5,.52);
			float hit=smoothstep(.07,.65,q.a*15.9375-.11-ray.y*t);
			vec3 facade=mix(vec3(.116,.211,.194),vec3(.39,.262,.156),q.b)*(.25+.73*day);
			facade+=q.g*vec3(1.35,.692,.195)*lamp;
			sky=mix(sky,facade,hit*(1.-mask));
			mask+=hit*(1.-mask);
			if(mask>.975)break;
		}
	}
	float fres=pow(1.-clamp(v.y,0.,1.),2.2);
	vec3 col=mix(jade*(.20+.80*day),sky,.32+fres*.53)*mix(.62,1.,rim);
	// Warm lantern shimmer from surrounding Hieda garden stone lanterns at dusk/night
	col+=vec3(.92,.50,.18)*lamp*(.14+.22*smoothstep(.12,.48,n.x+n.y));
	col+=smoothstep(.30,.52,n.y+n.x*.3)*vec3(.42,.64,.60)*(.18+.62*day);
	return col;
}
#include "res://shaders/filtered_joint.gdshaderinc"

void fragment(){
	int k=finish_id;
	vec3 a=abs(norm);
	vec2 uv=a.y>max(a.x,a.z)?town.xz:vec2(a.x>a.z?town.z:town.x,town.y);
	vec2 g=texture(brush,uv*.41).rg;
	float fade=1.-smoothstep(.016,.14,max(length(dFdx(uv)),length(dFdy(uv))));
	float lamp=clamp(genso_night+.86*genso_dusk,0.,1.);
	float day=genso_daylight;
	vec3 light_color=vec3(0.);
	vec3 wash=COLOR.rgb*(.93+.15*g.r);
	float relief=0.;
	float polish=.81;
	float spec=.20;
	vec3 contact=texture(street_light,town.xz/256.+.5).rgb;
	float local_light=lamp*contact.g;
	float y=town.y;
	if(k==0){
		// Follow the steepest descent of each roof, including turned end gables.
		vec2 coord=abs(norm.x)>abs(norm.z)?town.zx:town.xz;
		vec2 tiles=coord*vec2(3.68,3.19);
		float arc=cos(tiles.x*TAU)*(1.-smoothstep(.22,.65,fwidth(tiles.x)));
		float seam=filtered_joint(tiles.y-.068,.034);
		float dirt=texture(glaze,coord*.72).r;
		float lap=(.17*arc+.09*arc*arc-.215*seam)*fade;
		float glaze_variation=.5+.5*sin(dot(floor(tiles),vec2(.746,2.817)));
		// Small, individually lapped tiles stay matte at a distance.
		wash*=vec3(.66,.688,.70)*(.84+.15*dirt+lap+.091*glaze_variation*fade);
		light_color=vec3(.021,.039,.068)*day*(.61+max(0.,norm.y)*.51+lap);
		relief=(.006*arc-.004*seam)*fade;
		polish=.635;spec=.286;
	}else if(k==1 || k==14 || k==16){
		vec2 wood_uv=uv*(k==16?vec2(1.8,.21):vec2(.23,1.64));
		vec3 grain=texture(timber,wood_uv+vec2(g.r*.032,g.r*.041)).rgb;
		// These maps contain independent noise octaves, not RGB albedo.
		float fiber=dot(grain,vec3(.48,.34,.18));
		wash*=.76+fiber*.43;
		relief=(fiber-.5)*.009*fade;
		if(k==16){
			wash*=1.-.40*filtered_joint(uv.x*5.-.03,.015)*fade;
		}
		if(k==14){
			float s=abs(uv.x-3.84);
			float wear=1.-smoothstep(.3,1.88,s);
			wash*=.85+.27*wear+.16*g.r;
		}
		polish=.70;
	}else if(k==2 || k==3 || k==15 || k==18){
		vec3 stone=texture(granite,uv*.72).rgb;
		float mineral=dot(stone,vec3(.39,.42,.19));
		wash*=.81+.37*mineral;
		relief=(mineral-.5)*.013*fade;
		if(k==2){
			wash*=.87+.13*smoothstep(.29,1.74,y);
		}else if(k==15 || k==18){
			float moss=smoothstep(.52,.74,g.y)*(.08+contact.r*.76);
			wash*=vec3(.956,.978,1.04);
			wash*=mix(vec3(1.),vec3(.51,.74,.42),moss);
			wash*=1.-.53*contact.r-.12*contact.b;
			polish=.67;
		}
	}else if(k==4 || k==11){
		float lacquer=texture(timber,uv*vec2(.32,1.28)).r;
		wash*=k==4 ? vec3(.831,.93,.96)*(.91+.22*lacquer):vec3(.97,.98,.94);
		polish=k==4?.45:.84;
		spec=k==4?.43:.11;
	}else if(k==5 || k==19){
		float rim=pow(1.-abs(dot(VIEW,NORMAL)),2.);
		wash=mix(wash,vec3(.16,.38,.314),.42*smoothstep(.52,.85,g.g));
		light_color=wash*rim*(.16+.38*day);
		polish=.36;spec=.76;
	}else if(k==6){
		vec2 p=abs(fract(uv*vec2(3.2,2.6))-.5);
		float pane=mix(.78,1.-smoothstep(.407,.475,max(p.x,p.y)),fade);
		float cloud=.86+.14*sin(uv.x*1.9+g.r);
		float interior=.68+.32*smoothstep(.24,.72,g.r*.42+.29+.2*cos(uv.x*1.33));
		wash*=mix(.186,.665,pane)*cloud*interior;
		// Linear HDR glowing shoji windows at dusk/night for Bloom.
		light_color=vec3(1.18,.64,.28)*(.175+lamp*1.28)*pane*cloud*interior;
	}else if(k==7){
		float rib=1.-filtered_joint(y*24.,.08);
		wash*=.74;
		float paper=.73+.19*mix(.66,rib,fade)+.09*g.x;
		// Paper lanterns radiate clean HDR warm amber (>1.2) at dusk/night for Bloom.
		light_color=COLOR.rgb*mix(vec3(.43,.335,.21),vec3(1.78,1.22,.66),lamp)*paper;
	}else if(k==9){
		wash=mix(wash,vec3(.20,.37,.201),.19);
	}else if(k==10){
		light_color=wash*(.58+.22*day);
	}else if(k==12){
		polish=.37;
		spec=.43;
	}else if(k==20){
		// Weathered rural kayabuki straw thatch roof (足洗邸・河童旧仓库)
		vec2 straw_uv=vec2(uv.x*3.6,uv.y*0.9);
		float strands=texture(timber,straw_uv+vec2(0.,g.r*.08)).r;
		float moss_edge=smoothstep(.48,.78,g.y)*(1.-smoothstep(3.2,5.6,y));
		wash*=.72+.44*strands;
		wash=mix(wash,vec3(.26,.34,.21),moss_edge*.48);
		polish=.92;spec=.08;
	}else if(k==22){
		// Canon Dragon Statue weather-reactive eyes (clear pearl -> cloudy sapphire -> dusk/storm crimson)
		vec3 clear_eye=vec3(.96,.92,.72);
		vec3 cloud_eye=vec3(.38,.74,.98);
		vec3 dusk_eye=vec3(.98,.46,.24);
		vec3 eye_col=mix(clear_eye,cloud_eye,smoothstep(.25,.75,genso_cloud_cover));
		eye_col=mix(eye_col,dusk_eye,clamp(genso_dusk*.85+genso_night*.45,0.,1.));
		wash=eye_col*.45;
		light_color=eye_col*(.92+.72*lamp+.14*sin(TIME*1.8));
		polish=.18;spec=.90;
	}else if(k==23){
		// Stone lantern firebox (石灯籠) flickering warm amber at dusk and night (HDR Bloom-ready)
		float flicker=.93+.07*sin(TIME*4.3+town.x*1.7+town.z*2.1);
		wash=mix(vec3(.48,.46,.42),vec3(.95,.72,.38),lamp);
		light_color=vec3(1.85,1.02,.38)*lamp*flicker;
		polish=.72;
	}
	// Warm local fill beneath awnings and at street level, even without real-time shadows.
	float ao=mix(.82,1.,smoothstep(.0,1.18,y));
	float eave=contact.b*(1.-abs(norm.y))*(1.-smoothstep(2.5,3.8,y));
	ao*=1.-eave*(.035+.16*smoothstep(1.1,2.8,y));
	wash*=ao;
	// A small cool response from the overcast vault reveals dark grain.
	float wood_weight=(k==16 || k==1 || k==14) ? 1. : .43;
	vec3 vault=mix(vec3(.084,.094,.145),vec3(.175,.203,.236),day);
	light_color+=vault*sqrt(max(wash,vec3(0.)))*wood_weight;
	// Derivatives must be evaluated before the per-pixel relief cutoff.
	vec3 rx=dFdx(VERTEX), ry=dFdy(VERTEX);
	vec3 right=cross(ry,NORMAL), up=cross(NORMAL,rx);
	float area=dot(rx,right);
	vec2 slope=vec2(dFdx(relief),dFdy(relief));
	if(genso_visual_quality>.4 && fade>.01 && abs(area)>1.e-7){
		vec3 grad=(right*slope.x+up*slope.y)/area;
		NORMAL=normalize(NORMAL-grad*inversesqrt(1.+dot(grad,grad)*4.));
	}
	light_color+=wash*(fill*1.18+vec3(.196,.189,.176)*day+.085);
	light_color+=wash*vec3(.96,.50,.23)*local_light*(1.-smoothstep(1.8,5.2,y));
	float metal = (k==5 || k==19) ? 0.82 : (k==12 ? 0.25 : 0.0);
	float rough_pbr = pbr_spec_aa(NORMAL, clamp(polish, 0.14, 0.96));
	if(k==8){
		light_color=canal_water(normalize(eye),lamp,town.xz);
		wash=vec3(.0);spec=.0;metal=0.0;
	}else if(k==21){
		light_color=garden_pond(normalize(eye),lamp,town.xz);
		wash=vec3(.0);spec=.0;metal=0.0;
	}else{
		vec3 wn_c=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
		vec3 wv_c=normalize(mat3(INV_VIEW_MATRIX)*VIEW);
		light_color+=pbr_ibl_specular(wn_c, wv_c, genso_sun_direction, wash, rough_pbr, metal, 0.04, day, genso_dusk, ao);
	}
	vec3 face=FRONT_FACING ? norm : -norm;
	float sun=roof_transmission(town,face,length(eye));
	vec3 indirect=mix(vec3(.068,.143,.199),vec3(.243,.129,.058),genso_dusk);
	light_color+=wash*indirect*day*(1.-sun);
	ALBEDO=sky_shade(wash,cloud_penumbra)*sun;
	EMISSION=light_color;
	METALLIC=metal;
	ROUGHNESS=rough_pbr;
	SPECULAR=spec;
}

void light(){
	vec3 diff_brdf;
	vec3 spec_brdf;
	pbr_direct_brdf(NORMAL, VIEW, LIGHT, ALBEDO, ROUGHNESS, METALLIC, 0.04, diff_brdf, spec_brdf);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * diff_brdf;
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * spec_brdf;
}
