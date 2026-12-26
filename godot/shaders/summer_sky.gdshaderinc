// Clear atmosphere shared by sky and reflective water. Clouds are scene geometry.
global uniform vec3 genso_sun_direction;
global uniform vec3 genso_moon_direction;
global uniform float genso_daylight;
global uniform float genso_dawn;
global uniform float genso_dusk;
global uniform float genso_night;
global uniform float genso_sun_visibility;
global uniform float genso_moon_visibility;
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;

const float GENSO_SUN_RADIUS = .0145;
const float GENSO_MOON_RADIUS = .0192;

float sky_disc(float facing, float angular_extent) {
	float cutoff = angular_extent * angular_extent * .5;
	return smoothstep(1.0 - cutoff * 1.18, 1.0 - cutoff * .76, facing);
}

// Analytic single-scatter phases. The forward lobe is normalized at its peak.
float mie_phase(float mu) {
	const float g=.73;
	float k=1.+g*g-2.*g*mu;
	return .019683/(k*sqrt(k));
}

vec3 painted_summer_sky(vec3 ray, float seconds, out float clouds) {
	float height = max(0.0,ray.y);
	float horizon = exp(-4.82*height);
	float sun_dot = clamp(dot(ray,genso_sun_direction),0.0,1.0);
	float moon_dot = clamp(dot(ray,genso_moon_direction),0.0,1.0);
	float sunward = smoothstep(-.32,.91,dot(ray.xz,genso_sun_direction.xz));
	vec3 day = mix(vec3(.078,.242,.498), vec3(.565,.715,.815), horizon);
	vec3 night = mix(vec3(.101,.132,.213),vec3(.308,.339,.423),horizon);
	vec3 predawn = mix(vec3(.324,.414,.523),mix(vec3(.652,.674,.705),vec3(.866,.761,.646),sunward),horizon);
	vec3 evening = mix(vec3(.235,.248,.364),mix(vec3(.545,.517,.604),vec3(.886,.625,.455),sunward),horizon);
	vec3 air = mix(night,day,genso_daylight);
	air = mix(air,predawn,genso_dawn*.90);
	air = mix(air,evening,genso_dusk*.94);
	vec3 sun_color = mix(vec3(1.0,.925,.765),vec3(1.0,.665,.410),genso_dusk*.78+genso_dawn*.22);
	float mu=dot(ray,genso_sun_direction);
	float air_mass=1.-exp(-.17/(height+.11));
	float rayleigh=.75*(1.+mu*mu);
	air += genso_daylight*genso_sun_visibility*(vec3(.032,.072,.132)*rayleigh*(1.-air_mass)
		+ sun_color*mie_phase(mu)*(.18+.22*air_mass));
	float sun_halo = .14*pow(sun_dot,12.0)+.30*pow(sun_dot,100.0)+.34*pow(sun_dot,990.0);
	float moon_halo = .075*pow(moon_dot,19.0)+.164*pow(moon_dot,154.0)+.17*pow(moon_dot,1000.0);
	air += sun_color*sun_halo*genso_sun_visibility + vec3(.69,.77,.96)*moon_halo*genso_moon_visibility;

	// A broad aerosol band catches the light across both the sky and its
	// reflection. Thin at noon, amber on the sun-facing horizon at dusk.
	float limb=exp(-height*10.)*(.16+.84*sunward);
	air+=limb*(genso_dusk+.68*genso_dawn)*vec3(.17,.071,.018);
	clouds = 0.0;
	vec3 disc_sky = mix(air, sun_color*2.65, sky_disc(sun_dot,GENSO_SUN_RADIUS)*genso_sun_visibility);
	disc_sky = mix(disc_sky,vec3(1.48,1.57,1.69),sky_disc(moon_dot,GENSO_MOON_RADIUS)*genso_moon_visibility);
	return disc_sky;
}

vec3 water_sky(vec3 ray, float seconds) {
	float cloud;
	return painted_summer_sky(ray,seconds,cloud);
}
