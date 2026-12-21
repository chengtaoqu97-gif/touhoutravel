shader_type sky;
#include "res://shaders/summer_sky.gdshaderinc"
global uniform float genso_visual_quality;
global uniform float genso_cloud_cover;

// Cirrus drifts on an optically thin high plane, distinct from near 3D banks.
// Use the existing RGB noise tile; no extra sky texture or ray-march.
float cirrus(vec3 ray, float seconds) {
	vec2 flow=ray.xz/(max(ray.y,0.0)+.27);
	vec2 uv=mat2(vec2(.83,-.55),vec2(.55,.83))*flow;
	uv*=vec2(.49,.74);
	vec2 wind=seconds*vec2(.0019,.00045);
	vec3 lowband=textureLod(cloud_noise,uv*.63+wind,2.0).rgb;
	float filaments=textureLod(cloud_noise,uv*vec2(1.2,1.9)-wind*.39+lowband.rg*.16,1.15).b;
	float density=.76*lowband.r+.24*filaments;
	float breakup=smoothstep(.30,.66,lowband.g);
	return smoothstep(.525-.135*genso_cloud_cover,.655,density)*(.55+.45*breakup)
		*smoothstep(.025,.21,ray.y);
}

float night_hash(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * .1031);
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

vec3 night_stars(vec3 ray, float cloud, float moon_facing, float seconds) {
	vec2 field = ray.xz / (1.0 + max(ray.y, 0.0)) * 207.0;
	vec2 group = floor(field);
	float id = night_hash(group);
	vec2 location = vec2(night_hash(group + 17.0), night_hash(group + 73.0)) * .52 + .24;
	float radius = mix(.054, .122, smoothstep(.987, 1.0, id));
	float star_distance = length(fract(field) - location);
	float core = 1.0 - smoothstep(radius * .45, radius * 1.42, star_distance);
	float fringe = (1.0 - smoothstep(radius, radius * 2.7, star_distance)) * .13;
	float light = (core + fringe) * step(.984, id) * smoothstep(.045, .235, ray.y);
	light *= genso_night * smoothstep(.015, .065, genso_night) * (1.0 - genso_dawn*.86) * (1.0 - genso_dusk*.80) * pow(1.0 - cloud, 2.5);
	light *= 1.0 - smoothstep(.953, .9999, moon_facing) * genso_moon_visibility;
	float scintillation=.85+.15*sin(seconds*(.68+id)+id*191.);
	light*=scintillation;
	return mix(vec3(.58,.716,1.00),vec3(.93,.87,.74),night_hash(group + 110.0)) * light * .57;
}

vec3 lunar_surface(vec3 ray) {
	vec3 lunar_right = normalize(cross(vec3(0.0, 1.0, 0.0), genso_moon_direction) + vec3(.00001));
	vec3 lunar_up = cross(genso_moon_direction, lunar_right);
	vec2 p = vec2(dot(ray,lunar_right),dot(ray,lunar_up)) / GENSO_MOON_RADIUS;
	float basin_a = 1.0 - smoothstep(.19, .50, length((p + vec2(.29,-.19)) * vec2(1.29,.88)));
	float basin_b = 1.0 - smoothstep(.17, .40, length((p - vec2(.23,.11)) * vec2(1.18,1.39)));
	float basin_c = 1.0 - smoothstep(.05, .19, length((p - vec2(.49,-.11)) * vec2(1.29,.77)));
	float ridges = sin(p.x * 39.0 + sin(p.y * 23.0) * 2.0) * sin(p.y * 42.0 - p.x * 12.0);
	float relief = .11 * basin_a + .134 * basin_b + .081 * basin_c + .026 * ridges;
	float limb = smoothstep(.61, 1.08, dot(p,p)) * .12;
	return vec3(.961,.977,1.000) - vec3(relief + limb, relief*.82 + limb, relief*.48 + limb*.70);
}

void sky() {
	vec3 ray = EYEDIR;
	float cloud;
	vec3 color = painted_summer_sky(ray, TIME, cloud);
	float moon_facing = max(0.0, dot(ray, genso_moon_direction));
	if (!AT_CUBEMAP_PASS && genso_visual_quality > .25 && genso_cloud_cover > .06 && ray.y > .025) {
		cloud=cirrus(ray,TIME)*(genso_visual_quality*.56+.29)*smoothstep(.03,.55,genso_cloud_cover);
		float solar=clamp(dot(ray,genso_sun_direction),0.0,1.0);
		float rim=pow(solar,7.0)*genso_sun_visibility;
		float lining=smoothstep(.02,.23,cloud)*(1.-smoothstep(.26,.52,cloud));
		color+=vec3(.38,.29,.19)*lining*rim;
		vec3 cool=mix(vec3(.142,.179,.270),vec3(.60,.708,.785),genso_daylight);
		vec3 glow=mix(vec3(.99,.98,.921),vec3(1.05,.60,.39),max(genso_dawn*.67,genso_dusk*.87));
		vec3 scattering=mix(cool,glow,.26*genso_daylight+rim*.70)+.17*moon_facing*genso_moon_visibility;
		color=mix(color,scattering,cloud);
	}
	float moon_coverage = sky_disc(moon_facing, GENSO_MOON_RADIUS) * genso_moon_visibility * (1.0-cloud);
	if (moon_coverage > 0.0) {
		color = mix(color, lunar_surface(ray) * 1.56, moon_coverage);
	}
	if (genso_night > .015) {
		float latitude=dot(ray, normalize(vec3(.36,.45,.816)));
		float haze=textureLod(cloud_noise,ray.xz*.63+ray.y*vec2(.39,.27),2.5).b;
		float galaxy=exp(-latitude*latitude*87.)*smoothstep(.24,.77,haze);
		color += vec3(.033,.031,.054)*galaxy*genso_night*(1.-cloud)*smoothstep(.05,.35,ray.y);
		color += night_stars(ray, cloud, moon_facing, TIME);
	}
	COLOR = color;
}
