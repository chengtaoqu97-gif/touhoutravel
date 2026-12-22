// Shared cel shading for wild yokai. Meshes come from scripts/wild/wild_models.gd:
// COLOR.r region/15, COLOR.g sway weight, COLOR.b lift weight, COLOR.a outline width.
// INSTANCE_CUSTOM: x variant + hit flash (fract), y seed, z fade, w sway or lift.
global uniform vec3 genso_sun_direction;
global uniform vec3 genso_moon_direction;
global uniform float genso_daylight;
global uniform float genso_dusk;
global uniform float genso_dawn;

vec3 npr_albedo(float region_code, float variant_code) {
	int r = int(round(region_code * 15.0));
	int v = int(floor(variant_code + 0.001));
	if (r == 0) return vec3(.97, .86, .79);
	if (r == 1) {
		if (v == 1) return vec3(.84, .60, .49);
		if (v == 2) return vec3(.62, .76, .58);
		if (v == 3) return vec3(.95, .83, .55);
		return vec3(.58, .68, .85);
	}
	if (r == 2) {
		if (v == 1) return vec3(.78, .44, .45);
		if (v == 2) return vec3(.45, .67, .52);
		if (v == 3) return vec3(.97, .87, .58);
		return vec3(.44, .57, .80);
	}
	if (r == 3) return vec3(.95, .94, .91);
	if (r == 4) {
		if (v == 1) return vec3(.70, .34, .38);
		if (v == 2) return vec3(.36, .58, .42);
		if (v == 3) return vec3(.43, .65, .37);
		return vec3(.36, .47, .75);
	}
	if (r == 5) {
		if (v == 1) return vec3(.50, .21, .24);
		if (v == 2) return vec3(.19, .41, .30);
		if (v == 3) return vec3(.55, .36, .17);
		return vec3(.21, .32, .56);
	}
	if (r == 6) return vec3(1.0);
	if (r == 7) return vec3(.37, .28, .25);
	if (r == 8) return vec3(.31, .20, .12);
	if (r == 9) return vec3(1.0, .80, .26);
	if (r == 10) return vec3(.38, .60, .31);
	if (r == 11) return vec3(.92, .62, .60);
	if (r == 12) return vec3(.93, .66, .19);
	return vec3(.8);
}

// Hair and hem trail behind the motion; the sunflower lifts on the same channel.
vec3 npr_deform(vec3 v, vec4 col, vec4 inst, float time, bool lift_mode) {
	float seed = inst.y * 6.2832;
	float w = col.g;
	// One shared deformation for colour and ink. Tilt the entire head
	// around the collar so mouth, highlights, fringe and bow stay together.
	float cycle = time * (lift_mode ? 1.1 : 1.8) + seed;
	float tilt = .104 * sin(cycle) * smoothstep(.14,.21,v.y);
	int part = int(round(col.r * 15.));
	if (part < 8 || part == 11) {
		v.xy += vec2(.17-v.y,v.x) * tilt;
		v.y += .006 * sin(cycle * 1.62) * smoothstep(.01,.15,v.y);
	}
	v.x += .013 * w * sin(cycle * 1.66 - w * 2.);
	if (!lift_mode && part == 0 && abs(v.x) > .09 && v.y < .13) {
		float arm = 1. - smoothstep(-.06,.12,v.y);
		v.x += sign(v.x) * .024 * arm * (.6 + sin(cycle - v.y*4.));
		v.z += .018 * arm * sin(cycle*1.55 + sign(v.x));
	}
	if (part == 7 || (part == 0 && v.y < -.11)) {
		v.z += sign(v.x) * .034 * smoothstep(.11,.34,-v.y) * sin(cycle*1.51);
	}
	if (lift_mode) {
		float lift = clamp(inst.w, 0.0, 1.0);
		v.y += col.b * lift * 0.17;
		v.z -= col.b * lift * 0.06;
		v.x += w * 0.010 * sin(time * 1.3 + seed + v.y * 3.0);
		v.z += w * 0.012 * sin(time * 1.1 + seed);
	} else {
		v.z += w * 0.075 * clamp(inst.w, -1.0, 1.0);
		v.x += w * 0.016 * sin(time * 2.1 + seed + v.y * 4.0);
		v.z += w * 0.010 * sin(time * 2.7 + seed * 1.7);
	}
	return v;
}

float npr_ign(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(.06711056, .00583715))));
}

vec3 npr_key_dir() {
	float day = clamp(genso_daylight, 0.0, 1.0);
	return normalize(mix(genso_moon_direction, genso_sun_direction, smoothstep(.02, .30, day)) + vec3(0.0, .001, 0.0));
}

vec3 npr_key_color() {
	float day = clamp(genso_daylight, 0.0, 1.0);
	vec3 sun = mix(vec3(1.0, .95, .87), vec3(1.0, .73, .54), clamp(genso_dusk + genso_dawn * .6, 0.0, 1.0));
	return mix(vec3(.47, .55, .77), sun, day);
}

float npr_exposure() {
	return mix(.46, 1.0, smoothstep(0.0, .6, clamp(genso_daylight, 0.0, 1.0)));
}

// Soft two-tone cel, a warm terminator band and a backlit Fresnel rim.
vec3 npr_shade(vec3 albedo, vec3 n, vec3 to_eye, float rim_scale) {
	float day = clamp(genso_daylight, 0.0, 1.0);
	vec3 l = npr_key_dir();
	vec3 key = npr_key_color();
	float ndl = dot(n, l);
	float lit = smoothstep(-.07, .09, ndl);
	float second = .84 + .16 * smoothstep(.52, .66, ndl);
	vec3 shadow = albedo * mix(vec3(.50, .49, .66), vec3(.68, .63, .73), day);
	vec3 col = mix(shadow, albedo * second, lit) * key;
	float terminator = 1.0 - smoothstep(0.0, .17, abs(ndl - .01));
	col += albedo * vec3(.30, .12, .07) * terminator * (.5 + .5 * day);
	float fresnel = pow(1.0 - clamp(dot(n, to_eye), 0.0, 1.0), 3.0);
	float backlit = .35 + .65 * clamp(dot(-to_eye, l) * .5 + .5, 0.0, 1.0);
	col += key * fresnel * backlit * smoothstep(-.4, .5, ndl + .3) * .40 * rim_scale;
	col += albedo * mix(vec3(.05, .06, .11), vec3(.10, .11, .12), day) * (.55 + .45 * n.y);
	col *= npr_exposure();
	float luma = dot(col, vec3(.30, .59, .11));
	return mix(vec3(luma), col, .90);
}
