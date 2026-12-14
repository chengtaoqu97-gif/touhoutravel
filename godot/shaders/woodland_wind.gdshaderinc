// One flow, in metres. The phase of the gust advances downwind, across tile borders.
global uniform vec3 genso_rider_position;
global uniform float spark_wind_strength;
global uniform vec3 spark_wind_dir;
global uniform vec3 genso_takeoff_position;
global uniform float genso_takeoff_impulse;
global uniform float genso_takeoff_radius;
global uniform vec3 genso_wake_elbow;
global uniform vec4 genso_wake_tail;

vec3 summer_breeze(vec3 p, float t) {
	float drift = sin(t*.29 - dot(p.xz,vec2(.027,-.039)));
	float front = dot(p.xz,vec2(.157,.091)) - t*1.47 - p.y*.12 + drift*.83;
	float bank = .5 + .5*sin(front);
	float ripple = sin(front*2.16 + p.z*.21 - t*.7);
	return vec3(vec2(.86-.17*drift,.43+.36*drift) * (.24+.72*bank+.14*ripple),bank);
}

// The wake follows two damped samples of the actual flight path, including
// climbs, turns and braking. w is the pressure, xyz is a world-space offset.
vec4 broom_wind(vec3 p) {
	vec3 from = p-genso_rider_position;
	vec4 flow = vec4(0.);
	if (genso_wake_tail.w > .001 && dot(from,from)<1600.) {
		vec3 e = genso_wake_elbow - genso_rider_position;
		vec3 b = genso_wake_tail.xyz - genso_wake_elbow;
		float s = clamp(dot(from,e)/max(dot(e,e),.0001),0.,1.);
		float t = clamp(dot(from-e,b)/max(dot(b,b),.0001),0.,1.);
		vec3 a = from-e*s;
		vec3 c = from-e-b*t;
		bool late = dot(c,c)<dot(a,a);
		vec3 off = late ? c : a;
		float age = late ? .38+.62*t : .38*s;
		float r2 = dot(off,off);
		float power = genso_wake_tail.w*(1.-smoothstep(.35,22.,r2))*(1.-smoothstep(.16,1.,age));
		vec3 forward = late ? -b : -e;
		forward = forward*inversesqrt(max(dot(forward,forward),.04));
		vec3 spread = off*inversesqrt(max(r2,.4));
		flow = vec4((spread*.48+forward*.32)*power,power);
	}
	if(genso_takeoff_impulse>.001) {
		vec3 r=p-genso_takeoff_position;
		float d=length(r);
		float pulse=genso_takeoff_impulse*(1.-smoothstep(.18,3.2,abs(d-genso_takeoff_radius)));
		flow += vec4(r*(pulse*.52/max(.2,d)),pulse);
	}
	return flow;
}

vec3 to_branch_space(mat4 model, vec3 flow) {
	return vec3(dot(model[0].xyz,flow),dot(model[1].xyz,flow),dot(model[2].xyz,flow))
		/max(vec3(dot(model[0].xyz,model[0].xyz),dot(model[1].xyz,model[1].xyz),dot(model[2].xyz,model[2].xyz)),vec3(.0001));
}

vec3 bough_motion(vec3 p, vec3 base, float height, float tip, float t, float lod) {
	float leverage = smoothstep(.14,.94,height);
	float trunk = sin(dot(base.xz,vec2(.157,.091))-t*1.47);
	if (lod>1.5) return vec3(.13,0.,.064)*trunk*leverage;
	vec3 wind=summer_breeze(p,t);
	float wave = sin(dot(p,vec3(1.64,.96,-.89))-t*3.42);
	float gust = (.095+.26*leverage);
	vec2 bend = wind.xy*gust + vec2(.079,.045)*trunk*leverage;
	vec3 shift = vec3(bend.x, -.044*wind.z, bend.y);
	if (lod<.5) {
		vec4 wake = broom_wind(p);
		float flutter=sin(dot(p,vec3(2.4,1.8,2.1))-t*6.1);
		shift += wake.xyz*(.76+.38*tip);
		shift += vec3(.019,.039,.033)*flutter*(wind.z+.32+2.1*wake.w)*tip;
	}
	if(spark_wind_strength>.001){
		vec3 r=p-genso_rider_position;
		float pressure=spark_wind_strength*(1.-smoothstep(6.,32.,length(r)))*leverage;
		float flurry=sin(t*19.+dot(p,vec3(1.9,2.3,.9)));
		vec3 flow=normalize(r+vec3(.01,0.,0.))*.46+spark_wind_dir*.82;
		shift+=pressure*(flow*(.68+.19*wave)+vec3(.21,.32,.13)*flurry*tip);
	}
	return shift+vec3(-.04,.041,.06)*wave*(.3+.7*tip);
}

// Clear an opening through foliage between the chase camera and the rider.
float leaf_visibility(vec3 p, vec3 camera) {
	vec3 to_eye=camera-genso_rider_position-vec3(0.,.82,0.);
	vec3 v=p-camera;
	float d2=dot(to_eye,to_eye);
	if(dot(v,v)>220.) return 1.;
	float near_fade=smoothstep(.52,2.18,length(v));
	if(d2>180.) return near_fade;
	float t=clamp(-dot(v,to_eye)/max(d2,.001),0.,1.);
	vec3 offset=v+to_eye*t;
	return near_fade*smoothstep(.22,1.63,dot(offset,offset));
}
