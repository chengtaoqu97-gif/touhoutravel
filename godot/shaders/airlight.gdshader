shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
global uniform float genso_dawn;
global uniform float genso_dusk;
global uniform float genso_night;
global uniform float genso_daylight;
global uniform vec3 genso_sun_direction;
global uniform vec3 genso_moon_direction;
global uniform float genso_sun_visibility;
global uniform float genso_moon_visibility;
#include "res://shaders/canopy_raytrace.gdshaderinc"
uniform bool shaft=false;
uniform bool canopy_gated=false;
uniform vec2 span=vec2(160.,6.);
uniform float density=1.;
varying float seed;
varying float distance_fade;
varying float scattering;
varying float low_angle;

void vertex() {
	vec3 origin=MODEL_MATRIX[3].xyz;
	seed=origin.x*.091+origin.z*.041;
	vec3 eye_delta=CAMERA_POSITION_WORLD-origin;
	vec3 eye=normalize(eye_delta);
	vec3 light_axis=normalize(mix(genso_moon_direction,genso_sun_direction,smoothstep(.32,.64,genso_daylight)) + vec3(.0001));
	low_angle=1.-smoothstep(.13,.62,abs(light_axis.y));
	float gate = 1.0;
	if (canopy_gated) {
		vec4 cg = canopy_gi_local(origin.xz);
		float edge_sun = step(1.2, canopy_gi_local(origin.xz + light_axis.xz * 6.0).x);
		gate = max(smoothstep(2.2,5.2,cg.x),(1.-smoothstep(2.2,7.5,cg.w))*edge_sun);
		// Admit scattered light through holes in the canopy, not solid roofs.
		float sun=crown_transmission(vec3(origin.x,.48*cg.x,origin.z),light_axis);
		float crown=mix(.24,1.,smoothstep(.27,.70,cg.z));
		gate*=crown*(.72+.39*sun)*(.8+.20*cg.y);
		origin.y += clamp(cg.x * 0.65, 4.5, 15.0);
		eye_delta = CAMERA_POSITION_WORLD - origin;
		eye = normalize(eye_delta);
	}
	vec3 axis=shaft ? light_axis : vec3(0.,1.,0.);
	vec3 right=normalize(cross(axis,eye)+vec3(.0001));
	float taper=shaft ? mix(1.24,.76,UV.y) : 1.;
	vec3 world=origin+right*((UV.x-.5)*span.x*taper)+axis*((UV.y-.5)*span.y);
	float range=length(eye_delta);
	distance_fade=(shaft ? smoothstep(1.5,9.5,range)*(1.-smoothstep(82.,172.,range))
		: smoothstep(7.,32.,range)*(1.-smoothstep(80.,380.,abs(eye_delta.y)))) * gate;
	if (distance_fade <= 0.001) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		float forward=max(0.,dot(-eye,light_axis));
		scattering=shaft ? .64+1.48*pow(forward,1.75) : .48+.52*pow(forward,2.5);
		POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(world,1.);
	}
}

void fragment() {
	vec2 p=UV*2.-1.;
	float movement=sin(UV.x*6.3+seed+TIME*.24)*.13
		+sin(UV.x*13.4-seed+TIME*.30)*.074;
	float longitudinal=pow(max(0.,1.-p.x*p.x),2.4);
	float feather=longitudinal*exp(-6.8*pow(p.y-movement,2.));
	float tendril=sin(UV.x*19.2+seed+TIME*.43+UV.y*3.8);
	feather*=.72+.28*smoothstep(-.1,.66,tendril);
	float opacity=.285;
	if (shaft) {
		float dappling=.72+.28*sin(seed+UV.y*6.7+TIME*.31+sin(UV.x*13.));
		float ribbon=sin(UV.x*26.+seed+UV.y*.64+TIME*.16);
		float fine_ray=sin(UV.x*44.-seed*1.7+UV.y*1.2-TIME*.22);
		float strands=.32+.68*smoothstep(-.52,.82,sin(UV.x*15.+seed+TIME*.24)+.49*ribbon+.28*fine_ray);
		// Soft ground-level fade so god-rays dissolve gently into meadow grass.
		float ground_fade=smoothstep(0.0,0.22,UV.y)*(1.0-smoothstep(0.84,1.0,UV.y));
		feather=longitudinal*pow(max(0.,1.-p.y*p.y),1.38)*strands*dappling*ground_fade;
		opacity=(.513*genso_sun_visibility*genso_daylight
			+.105*genso_moon_visibility*genso_night)*(1.+.38*genso_dusk+.26*genso_dawn);
	} else {
		opacity*=.36+.64*max(genso_dawn,max(.50*genso_dusk,.50*genso_night));
	}
	vec3 lit=shaft ? vec3(1.16,.94,.60) : vec3(.81,.85,.87);
	vec3 blue=shaft ? vec3(.58,.70,.92) : vec3(.44,.49,.62);
	vec3 color=mix(blue,lit,genso_daylight);
	color=mix(color,vec3(.95,.84,.72),genso_dawn*.68);
	color=mix(color,shaft?vec3(1.08,.72,.46):vec3(.67,.63,.72),genso_dusk*.86);
	ALBEDO=color;
	ALPHA=clamp(feather*opacity*density*distance_fade*scattering*(1.+low_angle*.44),0.0,0.92);
}
