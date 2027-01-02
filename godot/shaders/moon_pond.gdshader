shader_type spatial;
render_mode unshaded, cull_disabled;
global uniform float genso_daylight;
global uniform float genso_dusk;
global uniform vec3 genso_sun_direction;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform sampler2D court : repeat_disable, filter_linear_mipmap;

varying vec3 pos;
varying vec3 eye;

void vertex() {
	pos = VERTEX + vec3(-2.1, -0.16, 11.6);
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX;
}

void fragment() {
	// Multi-octave organic wind ripples + concentric shishi-odoshi / spring rings.
	vec2 a = texture(brush, pos.xz * 0.17 + vec2(TIME * 0.007, -TIME * 0.013)).rg - 0.5;
	vec2 b = texture(brush, pos.xz * 0.46 + vec2(TIME * 0.020, TIME * 0.031)).rg - 0.5;
	vec2 c = texture(brush, pos.xz * 1.18 + vec2(-TIME * 0.032, TIME * 0.019)).rg - 0.5;
	vec2 wave = (a * 0.62 + b * 0.34 + c * 0.14) * vec2(0.055, 0.088);
	// Gentle circular water rings near the bamboo shishi-odoshi spout (east bank) & NW spring.
	float d_spout = length(pos.xz - vec2(4.4, 7.6));
	wave += normalize(pos.xz - vec2(4.4, 7.6) + vec2(0.001)) * sin(d_spout * 11.0 - TIME * 2.8) * exp(-d_spout * 0.42) * 0.024;
	float d_nw = length(pos.xz - vec2(-8.2, 8.4));
	wave += normalize(pos.xz - vec2(-8.2, 8.4) + vec2(0.001)) * sin(d_nw * 8.5 - TIME * 1.9) * exp(-d_nw * 0.35) * 0.014;

	vec3 n = normalize(vec3(wave.x, 1.0, wave.y));
	vec3 v = normalize(eye);
	vec3 ray = reflect(-v, n);
	ray.y = max(ray.y, 0.005);

	// Intersect Eientei courtyard walls to map baked reflection panorama smoothly.
	vec2 edge = mix(vec2(-14.0, 0.0), vec2(11.0, 22.0), step(vec2(0.0), ray.xz));
	vec2 t = (edge - pos.xz) / (sign(ray.xz) * max(abs(ray.xz), vec2(0.0001)) + vec2(0.000001));
	vec3 hit = pos + ray * min(t.x, t.y);
	bool lateral = t.x < t.y;
	float band = lateral ? (ray.x > 0.0 ? 2.0 : 3.0) : (ray.z > 0.0 ? 1.0 : 0.0);
	vec2 base_uv = vec2(((lateral ? hit.z - 11.0 : hit.x + 1.5) / 32.0) + 0.5, (band + clamp(1.0 - hit.y / 13.0, 0.01, 0.99)) * 0.25);

	// Soft 3-tap ripple-filtered sample eliminates hard aliased reflection silhouettes!
	vec2 blur_off = vec2(0.0022, 0.0038) * (0.7 + 1.4 * length(wave) * 14.0);
	vec4 r0 = texture(court, base_uv);
	vec4 r1 = texture(court, vec2(base_uv.x + blur_off.x, clamp(base_uv.y + blur_off.y, band * 0.25 + 0.004, (band + 1.0) * 0.25 - 0.004)));
	vec4 r2 = texture(court, vec2(base_uv.x - blur_off.x, clamp(base_uv.y - blur_off.y, band * 0.25 + 0.004, (band + 1.0) * 0.25 - 0.004)));
	vec4 reflection = r0 * 0.52 + (r1 + r2) * 0.24;

	float day = genso_daylight;
	vec3 sky_zenith = mix(vec3(0.055, 0.105, 0.225), vec3(0.36, 0.56, 0.78), day);
	vec3 sky_horiz = mix(vec3(0.11, 0.165, 0.28), vec3(0.62, 0.76, 0.86), day);
	vec3 sky = mix(sky_horiz, sky_zenith, clamp(ray.y * 1.8, 0.0, 1.0));
	sky = mix(sky, vec3(0.86, 0.48, 0.30), genso_dusk * 0.48 * (1.0 - clamp(ray.y * 1.4, 0.0, 1.0)));

	// Smooth sky mask & lantern glow reflection (ZERO hard step(.985, a) orange/cyan halos!).
	float sky_mask = smoothstep(0.92, 0.995, reflection.a);
	vec3 palace_refl = reflection.rgb * (0.40 + 0.68 * day);
	// Warm blurred lantern reflections at twilight/night strictly on non-sky emissive pixels.
	float lantern_w = smoothstep(0.38, 0.84, reflection.a) * (1.0 - smoothstep(0.88, 0.97, reflection.a));
	palace_refl += vec3(1.32, 0.62, 0.22) * lantern_w * (1.0 - day) * 0.92;
	vec3 mir = mix(palace_refl, sky, sky_mask);

	// Shallow mossy pond shore edge vs clear deep jade-emerald water body.
	float shore_d = min(min(pos.x + 12.8, 9.6 - pos.x), min(pos.z - 1.2, 20.8 - pos.z));
	float shallow = 1.0 - smoothstep(0.0, 2.8, shore_d);
	vec3 deep_water = mix(vec3(0.025, 0.055, 0.075), vec3(0.042, 0.138, 0.125), day);
	vec3 shallow_bed = mix(vec3(0.055, 0.088, 0.072), vec3(0.115, 0.205, 0.155), day) * (0.85 + 0.30 * (a.x + 0.5));
	// Subtle sunlit underwater pebble/leaf caustics in shallow margin.
	float caust = smoothstep(0.28, 0.72, sin(pos.x * 3.8 + a.x * 5.0 + TIME * 1.1) * cos(pos.z * 3.6 + b.y * 5.0 - TIME * 0.9) * 0.5 + 0.5);
	shallow_bed += vec3(0.045, 0.078, 0.055) * caust * day * shallow;
	vec3 water_body = mix(deep_water, shallow_bed, shallow * 0.65);

	// Physical Schlick Fresnel (F0 = 0.025 for calm clear garden pond).
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float fresnel = 0.025 + 0.975 * pow(max(0.0001, 1.0 - ndv), 4.2);
	float refl_mix = clamp(0.16 + 0.78 * fresnel, 0.0, 0.94);
	vec3 col = mix(water_body, mir, refl_mix);

	// Crisp sun / twilight glinting wave highlights (HDR >1.0 for subtle Bloom sparkle).
	vec3 sun_l = normalize(vec3(genso_sun_direction.x, max(0.18, genso_sun_direction.y), genso_sun_direction.z));
	vec3 h_vec = normalize(v + sun_l);
	float glint = pow(max(0.0001, dot(n, h_vec)), 108.0);
	vec3 glint_col = mix(vec3(0.85, 0.96, 1.24), vec3(1.38, 1.24, 0.98), day);
	glint_col = mix(glint_col, vec3(1.42, 0.78, 0.36), genso_dusk * 0.70);
	col += glint_col * glint * (0.34 + 0.68 * day);

	ALBEDO = col;
}
