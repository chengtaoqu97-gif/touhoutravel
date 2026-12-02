// A projected cloud deck is continuous in view direction, including ±longitude
// and the zenith. Both the sky and water use three reads of the same noise tile.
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

// X is opacity, Y is light on the billows, Z is thin high cloud.
vec3 cloud_deck(vec3 ray, float seconds, vec3 light_dir) {
	float height = max(0.0, ray.y);
	vec2 drift = vec2(1.0, -1.0) * (seconds / 3600.0);
	vec2 dome = ray.xz / (.40 + height * .82);
	vec2 uv = dome * .276 + vec2(.283,.619) + drift;
	vec3 bank = textureLod(cloud_noise, uv, 0.0).rgb;
	vec3 small = textureLod(cloud_noise, uv * 3.0 - drift + vec2(.27,.41), .45).rgb;
	vec2 lighting_offset = light_dir.xz * (.011 + .013 * (1.0 - height));
	vec3 adjacent = textureLod(cloud_noise, uv + lighting_offset, .8).rgb;
	float mass = bank.r * .70 + bank.g * .30 + (small.g-.46)*.072 + (small.b-.5)*.085;
	float edge = smoothstep(.425,.558,mass);
	float shoulder = (bank.r-adjacent.r)*3.25 + (bank.g-adjacent.g)*.74;
	float volume = .44 + shoulder + (bank.g-.46)*.23 + (small.g-.43)*.13;
	float crown = smoothstep(.42,.57,mass)*(1.0-smoothstep(.54,.76,mass));
	volume = clamp(volume + crown*.14, 0.0, 1.0);
	float horizon_mask = smoothstep(-.026,.105,ray.y);
	float wisps = smoothstep(.52,.75,bank.b) * smoothstep(.32,.62,small.r);
	return vec3(edge * horizon_mask, volume, wisps * horizon_mask);
}

// Analytic single-scatter phases. The forward lobe is normalized at its peak.
float mie_phase(float mu) {
	const float g=.73;
	float k=1.+g*g-2.*g*mu;
	return .019683/(k*sqrt(k));
}

vec3 painted_summer_sky(vec3 ray, float seconds, out float clouds) {
	float height = max(0.0,ray.y);
	float horizon = exp(-4.15*height);
	float sun_dot = clamp(dot(ray,genso_sun_direction),0.0,1.0);
	float moon_dot = clamp(dot(ray,genso_moon_direction),0.0,1.0);
	float sunward = smoothstep(-.32,.91,dot(ray.xz,genso_sun_direction.xz));
	vec3 day = mix(vec3(.220,.407,.578), vec3(.734,.783,.808), horizon);
	vec3 night = mix(vec3(.101,.132,.213),vec3(.308,.339,.423),horizon);
	vec3 predawn = mix(vec3(.324,.414,.523),mix(vec3(.652,.674,.705),vec3(.866,.761,.646),sunward),horizon);
	vec3 evening = mix(vec3(.235,.248,.364),mix(vec3(.545,.517,.604),vec3(.886,.625,.455),sunward),horizon);
	vec3 air = mix(night,day,genso_daylight);
	air = mix(air,predawn,genso_dawn*.90);
	air = mix(air,evening,genso_dusk*.94);
	vec3 sun_color = mix(vec3(1.0,.938,.805),vec3(1.0,.679,.435),genso_dusk*.78+genso_dawn*.22);
	float mu=dot(ray,genso_sun_direction);
	float air_mass=1.-exp(-.17/(height+.11));
	float rayleigh=.75*(1.+mu*mu);
	air += genso_daylight*genso_sun_visibility*(vec3(.035,.071,.116)*rayleigh*(1.-air_mass)
		+ sun_color*mie_phase(mu)*(.13+.15*air_mass));
	float sun_halo = .11*pow(sun_dot,12.0)+.25*pow(sun_dot,100.0)+.28*pow(sun_dot,990.0);
	float moon_halo = .075*pow(moon_dot,19.0)+.164*pow(moon_dot,154.0)+.17*pow(moon_dot,1000.0);
	air += sun_color*sun_halo*genso_sun_visibility + vec3(.69,.77,.96)*moon_halo*genso_moon_visibility;

	vec3 source = mix(genso_moon_direction,genso_sun_direction,genso_daylight);
	vec3 profile = cloud_deck(ray,seconds,source);
	vec3 cloud_shadow = mix(vec3(.156,.184,.267),vec3(.473,.527,.588),genso_daylight);
	vec3 cloud_light = mix(vec3(.415,.468,.557),vec3(.973,.947,.882),genso_daylight);
	cloud_shadow = mix(cloud_shadow,vec3(.455,.441,.509),genso_dusk*.89);
	cloud_light = mix(cloud_light,mix(vec3(.818,.690,.664),vec3(1.0,.762,.552),sunward),genso_dusk*.90);
	cloud_light = mix(cloud_light,vec3(.934,.846,.752),genso_dawn*.73);
	vec3 cloud_color = mix(cloud_shadow,cloud_light,smoothstep(-.1,1.04,profile.y));
	cloud_color += sun_color * pow(sun_dot,36.0) * (.052 + .15*profile.y) * genso_sun_visibility;
	cloud_color += vec3(.19,.23,.31)*pow(moon_dot,33.0)*genso_moon_visibility;
	float thin_edge = 4.*profile.x*(1.-profile.x);
	float light_rim = thin_edge*(.24+.76*profile.y);
	cloud_color += light_rim*(sun_color*(.12+1.58*mie_phase(mu))*genso_sun_visibility
		+ vec3(.37,.50,.75)*(.06+.42*mie_phase(dot(ray,genso_moon_direction)))*genso_moon_visibility);
	cloud_color = mix(cloud_color,air,horizon*.51);
	clouds = profile.x;
	air = mix(air,cloud_light,profile.z*(.11+.10*genso_daylight));
	vec3 disc_sky = mix(air, sun_color*2.65, sky_disc(sun_dot,GENSO_SUN_RADIUS)*genso_sun_visibility);
	disc_sky = mix(disc_sky,vec3(1.48,1.57,1.69),sky_disc(moon_dot,GENSO_MOON_RADIUS)*genso_moon_visibility);
	return mix(disc_sky,cloud_color,clouds*.988);
}

vec3 water_sky(vec3 ray, float seconds) {
	float cloud;
	return painted_summer_sky(ray,seconds,cloud);
}
