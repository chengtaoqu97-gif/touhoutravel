shader_type canvas_item;
render_mode unshaded;

// Morning above the Magic Forest. Every coordinate below is in screen heights.
// One full-screen quad: no scene/screen texture, lights, particles or post effects.
uniform float aspect_ratio : hint_range(0.25, 4.0, 0.01) = 1.777778;
uniform float motion : hint_range(0.0, 1.0, 0.01) = 1.0;

float seed1(float x) {
	float n = fract(x * 0.1031);
	n *= n + 33.33;
	return fract(n * (n + n));
}

float seed2(vec2 p) {
	vec3 n = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	n += dot(n, n.yzx + 33.33);
	return fract((n.x + n.y) * n.z);
}

float ridge(float x) {
	float a = floor(x);
	float u = fract(x);
	return mix(seed1(a), seed1(a + 1.0), u * u * (3.0 - 2.0 * u));
}

float wash(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f *= f * (3.0 - 2.0 * f);
	return mix(mix(seed2(cell), seed2(cell + vec2(1.0, 0.0)), f.x),
		       mix(seed2(cell + vec2(0.0, 1.0)), seed2(cell + vec2(1.0)), f.x), f.y);
}

// Offset, nested V strokes. Small flocks glide past the sun, never across the menu.
float wing_pair(vec2 p, float phase, float px) {
	float x = abs(p.x);
	float spread = 0.64 + 0.28 * sin(phase);
	float arch = x * (0.91 - 0.55 * x) * spread;
	float d = abs(p.y + arch) - 0.071 * (1.0 - x);
	return (1.0 - smoothstep(-px, px, d)) * (1.0 - smoothstep(0.80, 1.0, x));
}

// A jagged cedar skyline. Evaluate branch edges only in the narrow band
// that contains the tree silhouettes; dense lower foliage is opaque.
vec3 grove(vec3 under, vec2 p, float base_y, float span, float drift, float salt,
		   vec3 tint, vec3 edge, float px) {
	float x = p.x + drift;
	float bank = base_y + span * (0.57 * ridge(x * 4.3 + salt) +
					0.20 * ridge(x * 13.0 - salt) + 0.08 * ridge(x * 37.0 + salt) - 0.48);
	float rel = (p.y - bank) / span;
	vec3 out_col = under;
	if (rel > -1.36) {
		float tree_x = x * (2.82 / span) + salt;
		float cell = floor(tree_x);
		float h = seed1(cell + 6.0 * salt);
		float flank = fract(tree_x) - 0.5;
		float frac_y = rel / (0.42 + 0.79 * h) + 1.0;
		float taper = clamp(frac_y, 0.0, 1.0);
		float branch = fract(frac_y * (5.0 + h * 2.5) + 0.35 * cos(flank * 4.0) + h);
		float radius = (0.57 + 0.08 * h) * taper * (0.62 + 0.48 * branch);
		float aa = min(0.40, 1.55 * px / span);
		float canopy = smoothstep(-aa, aa, radius - abs(flank)) * smoothstep(-aa, aa, frac_y);
		canopy = max(canopy, smoothstep(-0.18 - aa, 0.075 + aa, rel));
		float sunward = smoothstep(-0.18, 0.26, flank * sign(-p.x));
		float rim = (0.18 + 0.82 * sunward) * (0.5 + 0.5 * h);
		rim *= (1.0 - smoothstep(0.10, 0.98, frac_y)) * (0.47 + 0.53 * branch);
		vec3 tree = mix(tint * (1.0 + 0.08 * h * (1.0 - smoothstep(-0.2, 0.0, rel))), edge, rim);
		out_col = mix(under, tree, canopy);
	}
	return out_col;
}

void fragment() {
	float t = TIME * motion;
	float asp = max(0.25, aspect_ratio);
	vec2 p = vec2((UV.x - 0.68) * asp, UV.y);
	float px = max(0.00015, fwidth(p.y));
	float a = abs(p.x);
	vec2 s = p - vec2(0.0, 0.287);
	float r = length(s);
	float gold = exp(-2.65 * a);
	float roll = sin(t * 0.146);
	float breathe = sin(t * 0.274);

	// Clear blue overhead, a band of apricot and warm cream about the horizon.
	vec3 col = mix(vec3(0.187, 0.485, 0.652), vec3(0.66, 0.826, 0.845),
				   smoothstep(-0.12, 0.269, p.y));
	col = mix(col, vec3(1.0, 0.726, 0.49), smoothstep(0.15, 0.46, p.y));
	col = mix(col, vec3(1.0, 0.898, 0.630), exp(-r * 4.40) * 0.88);
	if (p.y < 0.53) {
		// Drifting banks of cirrus, with gold along their lower edge.
		vec2 cloud_p = vec2(p.x * 4.8 + t * 0.037, p.y * 20.0);
		float envelope = wash(cloud_p + 9.36);
		float silk = 0.26 * wash(cloud_p * 2.7 + vec2(0.0, t * 0.073));
		silk += 0.074 * wash(cloud_p * 7.8);
		float cloud = smoothstep(0.68, 0.88, envelope + silk);
		col = mix(col, mix(vec3(1.0, 0.973, 0.854), vec3(1.0, 0.816, 0.660), envelope),
				  cloud * (0.34 + 0.52 * p.y));
		float veil = 1.0 - smoothstep(0.0, 0.36, r);
		col = mix(col, vec3(1.0, 0.921, 0.674), 0.93 * veil);
		col += vec3(0.105, 0.090, 0.058) * exp(-abs(s.y) * 110.0 - a * 4.0);
		vec3 disk = mix(vec3(1.0, 0.974, 0.827), vec3(1.0, 1.0, 0.988),
					    smoothstep(-0.056, 0.046, -s.y));
		col = mix(col, disk, 1.0 - smoothstep(0.057 - px, 0.057 + px, r));
		vec2 flock = p - vec2(0.229 + 0.087 * sin(t * 0.18), 0.222 + 0.023 * sin(t * 0.37));
		if (abs(flock.x) < 0.10 && abs(flock.y) < 0.064) {
			float birds = wing_pair(flock / 0.020, t * 3.55, px / 0.020);
			birds += wing_pair((flock - vec2(0.046, -0.036)) / 0.013, 0.9 + t * 3.20, px / 0.013);
			birds += wing_pair((flock - vec2(0.076, 0.013)) / 0.010, 1.1 + t * 4.0, px / 0.010);
			col = mix(col, vec3(0.16, 0.264, 0.346), 0.79 * min(birds, 1.0));
		}
	}

	// Aerial perspective: cooler mountain backs in the two side valleys.
	float valley = smoothstep(0.0, 0.87, a);
	if (p.y > 0.205) {
		float x = p.x + 0.005 * roll;
		float far_y = 0.411 - 0.107 * valley + 0.092 * (ridge(x * 8.1 + 13.1) - 0.56)
					 + 0.042 * (ridge(x * 21.8 + 9.9) - 0.5) + 0.012 * (ridge(x * 76.0) - 0.5);
		vec3 distant = mix(vec3(0.44, 0.560, 0.663), vec3(0.98, 0.764, 0.568), gold);
		distant += vec3(0.19, 0.151, 0.095) * smoothstep(0.0, 0.115, p.y - far_y);
		col = mix(col, distant, smoothstep(far_y - px, far_y + px, p.y));
		float middle = 0.482 - 0.117 * valley +
			0.065 * (ridge(x * 7.40 + 3.2) - 0.51) +
			0.019 * (ridge(x * 23.2 - 1.4) - 0.51);
		vec3 mountain = mix(vec3(0.23, 0.395, 0.489), vec3(0.89, 0.677, 0.484), gold);
		col = grove(col, p, middle, 0.019, 0.008 * roll, 50.7, mountain, vec3(1.0, 0.844, 0.566), px);
	}
	if (p.y > 0.31) {
		float drift = 0.020 * roll;
		float curl = 0.036 * sin(6.15 * p.x + 0.8 + 0.20 * breathe);
		float upper = 0.581 - 0.11 * valley - curl;
		vec3 forest = mix(vec3(0.118, 0.327, 0.364), vec3(0.626, 0.596, 0.366), gold);
		col = grove(col, p, upper, 0.050, drift, 7.12, forest, vec3(0.998, 0.844, 0.446), px);
		vec2 fog_uv = vec2(p.x * 4.29 - t * 0.05, p.y * 18.5 + 0.28 * roll);
		float fog = wash(fog_uv) + 0.30 * wash(fog_uv * 2.52);
		float haze = smoothstep(0.25, 1.12, fog + 0.17) * (1.0 - smoothstep(0.025, 0.20, abs(p.y - 0.57 + curl)));
		col = mix(col, mix(vec3(0.699, 0.842, 0.788), vec3(1.0, 0.879, 0.635), gold), haze * 0.68);
		float lower = 0.744 - 0.161 * valley + 0.026 * sin(8.20 * p.x + 1.17);
		col = grove(col, p, lower, 0.115, drift * 2.10, 35.44, vec3(0.090, 0.296, 0.291),
					vec3(0.79, 0.842, 0.39), px);
		col = mix(col, vec3(0.427, 0.706, 0.557), haze * 0.22);
		col = grove(col, p, 0.905 - 0.155 * valley - 0.052 * sin(p.x * 8.52),
					0.179, drift * 3.3, 12.2, vec3(0.048, 0.223, 0.235), vec3(0.48, 0.699, 0.289), px);
	}

	// Shafts fan away from the same solar disc; thin veils catch the light.
	if (s.y > 0.0) {
		float direction = s.x / max(r, 0.0001);
		float wind = 0.096 * sin(0.26 * t);
		float ray = ridge(19.2 * direction - wind + 16.6) +
			0.285 * ridge(39.5 * direction + 0.25 * breathe);
		float shafts = smoothstep(0.16, 1.24, ray) * smoothstep(0.03, 0.26, s.y);
		vec3 sunlit = vec3(1.0, 0.808, 0.445);
		col = mix(col, sunlit, (0.22 + shafts * 0.54) * exp(-r * 2.75));
		col += sunlit * gold * exp(-abs(s.y - 0.15) * 6.6) * 0.13;
	}
	if (p.y > 0.395) {
		// Close branches slide past more quickly, framing the distant sun.
		col = grove(col, p, 1.176 - 0.265 * smoothstep(0.04, 0.77, a),
				0.298, 0.101 * roll, 70.22, vec3(0.028, 0.137, 0.18), vec3(0.306, 0.569, 0.286), px);
		vec2 m = vec2(p.x + t * 0.018, p.y + t * 0.027) * vec2(6.0, 5.0);
		float grain = seed2(floor(m));
		vec2 offset = vec2(sin(6.283 * grain + 0.88 * t), cos(18.0 * grain + 0.73 * t)) * 0.25;
		float sparkle = 1.0 - smoothstep(0.0, 0.037, length(fract(m) - 0.5 - offset));
		sparkle *= (0.5 + 0.5 * sin(t * 1.55 + 51.0 * grain)) * smoothstep(0.57, 0.8, p.y);
		col += vec3(1.0, 0.899, 0.450) * sparkle;
	}
	// A touch of complementary blue shade where the title and controls sit.
	float shade = 0.42 * (1.0 - smoothstep(0.0, 0.52, UV.x));
	shade += 0.06 * length(UV - 0.5);
	col = mix(col, vec3(0.023, 0.080, 0.135), shade);
	COLOR = vec4(col, 1.0);
}
