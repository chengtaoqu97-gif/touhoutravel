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
uniform bool shaft=false;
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
	vec3 axis=shaft ? light_axis : vec3(0.,1.,0.);
	vec3 right=normalize(cross(axis,eye)+vec3(.0001));
	float taper=shaft ? mix(1.18,.78,UV.y) : 1.;
	vec3 world=origin+right*((UV.x-.5)*span.x*taper)+axis*((UV.y-.5)*span.y);
	float range=length(eye_delta);
	distance_fade=(shaft ? smoothstep(1.,9.,range)*(1.-smoothstep(76.,161.,range))
		: smoothstep(7.,32.,range)*(1.-smoothstep(80.,380.,abs(eye_delta.y))));
	float forward=max(0.,dot(-eye,light_axis));
	scattering=shaft ? .39+1.16*pow(forward,2.5) : .48+.52*pow(forward,2.5);
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(world,1.);
}

void fragment() {
	vec2 p=UV*2.-1.;
	float movement=sin(UV.x*6.3+seed+TIME*.24)*.13
		+sin(UV.x*13.4-seed+TIME*.30)*.074;
	float longitudinal=pow(max(0.,1.-p.x*p.x),2.8);
	float feather=longitudinal*exp(-6.8*pow(p.y-movement,2.));
	float tendril=sin(UV.x*19.2+seed+TIME*.43+UV.y*3.8);
	feather*=.72+.28*smoothstep(-.1,.66,tendril);
	float opacity=.285;
	if (shaft) {
		float dappling=.73+.27*sin(seed+UV.y*6.7+TIME*.31+sin(UV.x*13.));
		float ribbon=sin(UV.x*26.+seed+UV.y*.64+TIME*.16);
		float strands=.31+.69*smoothstep(-.55,.84,sin(UV.x*15.+seed+TIME*.24)+.49*ribbon);
		feather=longitudinal*pow(max(0.,1.-p.y*p.y),1.9)*strands*dappling;
		opacity=(.39*genso_sun_visibility*genso_daylight
			+.073*genso_moon_visibility*genso_night)*(1.+.3*genso_dusk);
	} else {
		opacity*=.36+.64*max(genso_dawn,max(.50*genso_dusk,.50*genso_night));
	}
	vec3 lit=shaft ? vec3(1.,.88,.63) : vec3(.81,.85,.87);
	vec3 blue=shaft ? vec3(.63,.69,.82) : vec3(.44,.49,.62);
	vec3 color=mix(blue,lit,genso_daylight);
	color=mix(color,vec3(.80,.85,.90),genso_dawn*.63);
	color=mix(color,shaft?vec3(.89,.70,.57):vec3(.67,.63,.72),genso_dusk*.83);
	ALBEDO=color;
	ALPHA=feather*opacity*density*distance_fade*scattering*(1.+low_angle*.36);
}
