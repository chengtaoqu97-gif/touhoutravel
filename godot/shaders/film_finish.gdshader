shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Unified Linear-Space Post-Processing Pipeline:
// 1. MSAA 8x hardware input -> Temporal Anti-Aliasing (YCoCg 3x3 variance clipping) + FXAA 3.11 edge cleanup
// 2. Strict IEC 61966-2-1 Linear Color Space conversion
// 3. Velocity-Driven Flight Radial Motion Blur (protected sharp center around Marisa & reticle)
// 4. Secondary Linear HDR Soft Bloom halo + Screen-Space Solar Scattering
// 5. Linear 3-Way Lift/Gamma/Gain & Perceptual Vibrance Color Correction + AgX-compatible Filmic Shoulder
// 6. Exact Linear-to-sRGB encoding + 4x4 Bayer Dithering

uniform sampler2D resolved : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D taa_history : filter_linear, repeat_disable;
uniform bool taa_enabled = false;
uniform float taa_blend : hint_range(0.0, 0.92) = 0.0;
uniform vec2 taa_jitter_uv = vec2(0.0);
uniform mat4 taa_reproj = mat4(1.0);

uniform bool edge_filter = false;
uniform bool compact = false;
uniform float source_scale = 1.0;
uniform vec4 solar_screen = vec4(0.0);
uniform float warmth : hint_range(0.0, 1.0) = 0.0;
uniform float bloom_boost : hint_range(0.0, 1.0) = 0.32;
uniform float radial_blur : hint_range(0.0, 1.0) = 0.0;
uniform vec2 radial_center = vec2(0.5, 0.47);
uniform float radial_chroma : hint_range(0.0, 1.0) = 0.42;

global uniform float genso_indoor;
global uniform float genso_visual_quality;

// Exact IEC 61966-2-1 sRGB <-> Linear Light Space transforms (GLES 3.0 safe).
vec3 srgb_to_linear(vec3 c) {
	vec3 lo = c / 12.92;
	vec3 hi = pow(max((c + 0.055) / 1.055, vec3(0.00001)), vec3(2.4));
	return mix(hi, lo, step(c, vec3(0.04045)));
}

vec3 linear_to_srgb(vec3 c) {
	vec3 x = max(c, vec3(0.0));
	vec3 lo = x * 12.92;
	vec3 hi = 1.055 * pow(max(x, vec3(0.00001)), vec3(1.0 / 2.4)) - 0.055;
	return mix(hi, lo, step(x, vec3(0.0031308)));
}

float luma_lin(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
float pluma(vec3 c) { return sqrt(max(dot(c, vec3(0.299, 0.587, 0.114)), 0.0)); }

// YCoCg color space for tight ghost-free TAA neighborhood variance clipping.
vec3 rgb_to_ycocg(vec3 rgb) {
	float y = dot(rgb, vec3(0.25, 0.50, 0.25));
	float co = dot(rgb, vec3(0.50, 0.00, -0.50));
	float cg = dot(rgb, vec3(-0.25, 0.50, -0.25));
	return vec3(y, co, cg);
}

vec3 ycocg_to_rgb(vec3 ycc) {
	float tmp = ycc.x - ycc.z;
	return vec3(tmp + ycc.y, ycc.x + ycc.z, tmp - ycc.y);
}

vec3 clip_aabb(vec3 aabb_min, vec3 aabb_max, vec3 p) {
	vec3 center = 0.5 * (aabb_max + aabb_min);
	vec3 extents = max(0.5 * (aabb_max - aabb_min), vec3(0.0002));
	vec3 v_clip = p - center;
	vec3 v_unit = v_clip / extents;
	vec3 a_unit = abs(v_unit);
	float ma = max(a_unit.x, max(a_unit.y, a_unit.z));
	return (ma > 1.0) ? (center + v_clip / ma) : p;
}

// A bounded unsharp correction on smooth detail. Never create new extrema or brighten dark contours.
vec3 restore_detail(vec3 c, vec3 n, vec3 s, vec3 w, vec3 e, float contrast) {
	vec3 lo = min(c, min(min(n, s), min(w, e)));
	vec3 hi = max(c, max(max(n, s), max(w, e)));
	float strength = 0.14 + 0.40 * (1.0 - smoothstep(0.58, 1.0, source_scale));
	float weight = strength * smoothstep(0.008, 0.034, contrast) * (1.0 - smoothstep(0.065, 0.19, contrast));
	return clamp(c + (c - (n + s + w + e) * 0.25) * weight, lo, hi);
}

// Portable resolve for mobile/low-tier.
vec3 compact_aa(vec2 uv, vec2 px, vec3 c) {
	vec3 n = texture(resolved, uv - vec2(0.0, px.y)).rgb;
	vec3 s = texture(resolved, uv + vec2(0.0, px.y)).rgb;
	vec3 w = texture(resolved, uv - vec2(px.x, 0.0)).rgb;
	vec3 e = texture(resolved, uv + vec2(px.x, 0.0)).rgb;
	float a = luma(n), b = luma(s), d = luma(w), f = luma(e), m = luma(c);
	float lo = min(m, min(min(a, b), min(d, f)));
	float hi = max(m, max(max(a, b), max(d, f)));
	float span = hi - lo;
	vec3 base = restore_detail(c, n, s, w, e, span);
	if (span < max(0.035, hi * 0.09)) { return base; }
	vec2 tangent = vec2(a - b, f - d);
	float grad = max(abs(tangent.x), abs(tangent.y));
	vec2 offset = tangent * (0.78 / max(grad, 0.001)) * px;
	vec3 pair = 0.5 * (texture(resolved, uv + offset).rgb + texture(resolved, uv - offset).rgb);
	float edge = smoothstep(0.12, 0.60, grad / span);
	float isolate = smoothstep(0.55, 0.96, abs(m - (a + b + d + f) * 0.25) / span);
	return mix(base, pair, 0.68 * edge) + ((n + s + w + e) * 0.25 - c) * (0.16 * isolate * (1.0 - edge));
}

// FXAA 3.11 Extreme (Quality 39) with perceptual luma + 8-step long-span directional search.
vec3 fxaa_311(vec2 uv, vec2 px, vec3 rgbM) {
	vec3 rgbN  = texture(resolved, uv + vec2( 0.0, -px.y)).rgb;
	vec3 rgbS  = texture(resolved, uv + vec2( 0.0,  px.y)).rgb;
	vec3 rgbW  = texture(resolved, uv + vec2(-px.x,  0.0)).rgb;
	vec3 rgbE  = texture(resolved, uv + vec2( px.x,  0.0)).rgb;

	float lumaM = pluma(rgbM);
	float lumaN = pluma(rgbN);
	float lumaS = pluma(rgbS);
	float lumaW = pluma(rgbW);
	float lumaE = pluma(rgbE);

	float rangeMin = min(lumaM, min(min(lumaN, lumaS), min(lumaW, lumaE)));
	float rangeMax = max(lumaM, max(max(lumaN, lumaS), max(lumaW, lumaE)));
	float range = rangeMax - rangeMin;
	if (range < max(0.022, rangeMax * 0.0625)) {
		return restore_detail(rgbM, rgbN, rgbS, rgbW, rgbE, range);
	}

	vec3 rgbNW = texture(resolved, uv + vec2(-px.x, -px.y)).rgb;
	vec3 rgbNE = texture(resolved, uv + vec2( px.x, -px.y)).rgb;
	vec3 rgbSW = texture(resolved, uv + vec2(-px.x,  px.y)).rgb;
	vec3 rgbSE = texture(resolved, uv + vec2( px.x,  px.y)).rgb;

	float lumaNW = pluma(rgbNW);
	float lumaNE = pluma(rgbNE);
	float lumaSW = pluma(rgbSW);
	float lumaSE = pluma(rgbSE);

	float lumaNS = lumaN + lumaS;
	float lumaWE = lumaW + lumaE;
	float subpixRcpRange = 1.0 / range;
	float subpixNSWE = lumaNS + lumaWE;
	float edgeHorz = abs((-2.0 * lumaW) + lumaNW + lumaSW)
		+ abs((-2.0 * lumaM) + lumaNS) * 2.0
		+ abs((-2.0 * lumaE) + lumaNE + lumaSE);
	float edgeVert = abs((-2.0 * lumaN) + lumaNW + lumaNE)
		+ abs((-2.0 * lumaM) + lumaWE) * 2.0
		+ abs((-2.0 * lumaS) + lumaSW + lumaSE);
	bool horzSpan = edgeHorz >= edgeVert;

	float luma1 = horzSpan ? lumaN : lumaW;
	float luma2 = horzSpan ? lumaS : lumaE;
	float grad1 = abs(luma1 - lumaM);
	float grad2 = abs(luma2 - lumaM);
	bool is1Steepest = grad1 >= grad2;
	float gradScaled = 0.25 * max(grad1, grad2);

	float stepLen = horzSpan ? px.y : px.x;
	float lumaLocalAvg = 0.0;
	if (is1Steepest) {
		stepLen = -stepLen;
		lumaLocalAvg = 0.5 * (luma1 + lumaM);
	} else {
		lumaLocalAvg = 0.5 * (luma2 + lumaM);
	}

	vec2 curUv = uv;
	if (horzSpan) {
		curUv.y += stepLen * 0.5;
	} else {
		curUv.x += stepLen * 0.5;
	}

	vec2 offset = horzSpan ? vec2(px.x, 0.0) : vec2(0.0, px.y);
	vec2 uv1 = curUv - offset;
	vec2 uv2 = curUv + offset;
	float lumaEnd1 = pluma(texture(resolved, uv1).rgb) - lumaLocalAvg;
	float lumaEnd2 = pluma(texture(resolved, uv2).rgb) - lumaLocalAvg;
	bool reached1 = abs(lumaEnd1) >= gradScaled;
	bool reached2 = abs(lumaEnd2) >= gradScaled;
	bool reachedBoth = reached1 && reached2;
	if (!reached1) uv1 -= offset;
	if (!reached2) uv2 += offset;

	if (!reachedBoth) {
		for (int i = 0; i < 8; i++) {
			float mult = (i < 3) ? 1.0 : ((i == 3) ? 1.5 : ((i < 6) ? 2.0 : ((i == 6) ? 4.0 : 8.0)));
			if (!reached1) lumaEnd1 = pluma(texture(resolved, uv1).rgb) - lumaLocalAvg;
			if (!reached2) lumaEnd2 = pluma(texture(resolved, uv2).rgb) - lumaLocalAvg;
			reached1 = abs(lumaEnd1) >= gradScaled;
			reached2 = abs(lumaEnd2) >= gradScaled;
			reachedBoth = reached1 && reached2;
			if (!reached1) uv1 -= offset * mult;
			if (!reached2) uv2 += offset * mult;
			if (reachedBoth) break;
		}
	}

	float dist1 = horzSpan ? (uv.x - uv1.x) : (uv.y - uv1.y);
	float dist2 = horzSpan ? (uv2.x - uv.x) : (uv2.y - uv.y);
	bool isDir1 = dist1 < dist2;
	float distFinal = min(dist1, dist2);
	float edgeThickness = max(dist1 + dist2, 0.0001);
	bool isLumaCenterSmaller = lumaM < lumaLocalAvg;
	bool correctVariation = ((isDir1 ? lumaEnd1 : lumaEnd2) < 0.0) != isLumaCenterSmaller;
	float pixelOffset = -distFinal / edgeThickness + 0.5;
	float finalOffset = correctVariation ? pixelOffset : 0.0;

	float lumaAvg = (1.0 / 12.0) * (2.0 * subpixNSWE + lumaNW + lumaNE + lumaSW + lumaSE);
	float subpixOff1 = clamp(abs(lumaAvg - lumaM) * subpixRcpRange, 0.0, 1.0);
	float subpixOff2 = (-2.0 * subpixOff1 + 3.0) * subpixOff1 * subpixOff1;
	float subpixFinal = subpixOff2 * subpixOff2 * 0.36;
	finalOffset = max(finalOffset, subpixFinal);

	vec2 finalUv = uv;
	if (horzSpan) {
		finalUv.y += finalOffset * stepLen;
	} else {
		finalUv.x += finalOffset * stepLen;
	}
	vec3 aaColor = texture(resolved, finalUv).rgb;
	return restore_detail(aaColor, rgbN, rgbS, rgbW, rgbE, range);
}

// Genuine Temporal Anti-Aliasing resolve in Linear Color Space with YCoCg 3x3 variance clipping.
// Eliminates sub-pixel foliage, roof-tile, and hair specular shimmer on top of MSAA 8x with zero ghosting.
vec3 resolve_taa_linear(vec2 uv, vec2 px, vec3 curr_srgb) {
	// Reproject using un-jittered camera matrix (clip NDC: y flipped in UV vs clip space).
	vec4 clip_curr = vec4(uv.x * 2.0 - 1.0, (1.0 - uv.y) * 2.0 - 1.0, 0.88, 1.0);
	vec4 clip_prev = taa_reproj * clip_curr;
	vec2 ndc_prev = clip_prev.xy / max(abs(clip_prev.w), 0.0001);
	vec2 prev_uv = vec2(ndc_prev.x * 0.5 + 0.5, 0.5 - ndc_prev.y * 0.5);

	vec3 curr_lin = srgb_to_linear(curr_srgb);
	if (prev_uv.x < 0.002 || prev_uv.x > 0.998 || prev_uv.y < 0.002 || prev_uv.y > 0.998 || clip_prev.w <= 0.0) {
		return curr_lin;
	}

	// 3x3 neighborhood YCoCg moments (variance clipping box).
	vec3 m1 = vec3(0.0);
	vec3 m2 = vec3(0.0);
	vec3 n_min = vec3(1e9);
	vec3 n_max = vec3(-1e9);
	for (int dy = -1; dy <= 1; dy++) {
		for (int dx = -1; dx <= 1; dx++) {
			vec3 s_lin = (dx == 0 && dy == 0)
				? curr_lin
				: srgb_to_linear(texture(resolved, clamp(uv + vec2(float(dx), float(dy)) * px, vec2(0.001), vec2(0.999))).rgb);
			vec3 ycc = rgb_to_ycocg(s_lin);
			m1 += ycc;
			m2 += ycc * ycc;
			n_min = min(n_min, ycc);
			n_max = max(n_max, ycc);
		}
	}
	vec3 mean = m1 / 9.0;
	vec3 stddev = sqrt(max(m2 / 9.0 - mean * mean, vec3(0.0)));
	// Tight variance gamma (1.08) ensures zero trails on fast danmaku, Marisa, or HUD boundaries.
	vec3 box_min = max(n_min, mean - stddev * 1.08);
	vec3 box_max = min(n_max, mean + stddev * 1.08);

	vec3 hist_lin = srgb_to_linear(texture(taa_history, prev_uv).rgb);
	vec3 hist_ycc = rgb_to_ycocg(hist_lin);
	vec3 clipped_ycc = clip_aabb(box_min, box_max, hist_ycc);
	vec3 clipped_lin = max(ycocg_to_rgb(clipped_ycc), vec3(0.0));

	// Reject stale history on sudden exposure or disocclusion changes.
	float l_curr = luma_lin(curr_lin);
	float l_hist = luma_lin(hist_lin);
	float disocc = smoothstep(0.06, 0.24, abs(l_curr - l_hist) / max(max(l_curr, l_hist), 0.12));
	float motion_uv = length(prev_uv - uv);
	float motion_damp = 1.0 - smoothstep(0.002, 0.022, motion_uv) * 0.65;
	// Reduce TAA history weight slightly during intense radial flight blur so streaks stay fresh.
	float w = taa_blend * (1.0 - disocc * 0.72) * motion_damp * (1.0 - radial_blur * 0.55);

	// Luminance-weighted Karis blend prevents bright HDR specular fireflies from pulsing.
	float w_curr = (1.0 - w) / (1.0 + l_curr);
	float w_hist = w / (1.0 + luma_lin(clipped_lin));
	return (curr_lin * w_curr + clipped_lin * w_hist) / max(w_curr + w_hist, 0.0001);
}

// Linear-Space Velocity-Driven Flight Radial Motion Blur with protected crisp center around Marisa.
vec3 apply_flight_radial_blur(vec2 uv, vec3 base_lin, float dither, vec2 px) {
	float aspect = px.y / max(px.x, 1e-6);
	vec2 delta = uv - radial_center;
	vec2 delta_aspect = vec2(delta.x * aspect, delta.y);
	float dist = length(delta_aspect);

	// Protected crisp center: Marisa, her face/hat, and forward reticle stay 100% razor sharp!
	float safe_r = mix(0.29, 0.20, radial_blur);
	float falloff = smoothstep(safe_r, 0.92, dist);
	float amount = radial_blur * falloff;
	if (amount <= 0.001) {
		return base_lin;
	}

	vec2 dir = delta / max(length(delta), 0.0001);
	float span = amount * (0.042 + 0.036 * radial_blur);

	// 10-tap Bayer-jittered linear zoom streaks expanding outward from vanishing point.
	vec3 accum = base_lin * 1.45;
	float total_w = 1.45;
	for (int i = 1; i <= 9; i++) {
		float fi = (float(i) - 0.5 + dither * 0.78) / 9.0;
		float w = exp(-fi * 1.45);
		vec2 sample_uv = clamp(uv - dir * (fi * span), vec2(0.001), vec2(0.999));
		accum += srgb_to_linear(texture(resolved, sample_uv).rgb) * w;
		total_w += w;
	}
	vec3 blurred = accum / total_w;

	// Subtle optical radial chromatic dispersion on outermost wind streaks during boost/dive.
	float edge_chroma = smoothstep(0.42, 0.96, dist) * radial_blur * radial_chroma;
	if (edge_chroma > 0.01) {
		float c_off = edge_chroma * 0.0075;
		float r_ch = srgb_to_linear(texture(resolved, clamp(uv - dir * (span * 0.55 + c_off), vec2(0.001), vec2(0.999))).rgb).r;
		float b_ch = srgb_to_linear(texture(resolved, clamp(uv - dir * max(0.0, span * 0.55 - c_off), vec2(0.001), vec2(0.999))).rgb).b;
		blurred.r = mix(blurred.r, r_ch, 0.42 * edge_chroma);
		blurred.b = mix(blurred.b, b_ch, 0.42 * edge_chroma);
	}
	return mix(base_lin, blurred, clamp(amount * 1.15, 0.0, 0.92));
}

// Secondary Linear Soft Bloom halo: smoothly wraps bright lanterns, magic circles, sun glints,
// and Master Spark in wide optical glow (complements Godot's multi-level HDR Bloom Pyramid).
vec3 linear_soft_bloom(vec2 uv, vec2 px, vec3 base_lin) {
	if (bloom_boost <= 0.002) return base_lin;
	vec2 r1 = px * 3.2;
	vec2 r2 = px * 7.5;
	vec3 acc = vec3(0.0);
	const vec2 OFF[4] = vec2[4](
		vec2( 1.0,  0.4), vec2(-1.0, -0.4),
		vec2(-0.4,  1.0), vec2( 0.4, -1.0)
	);
	for (int i = 0; i < 4; i++) {
		vec3 s1 = srgb_to_linear(texture(resolved, clamp(uv + OFF[i] * r1, vec2(0.001), vec2(0.999))).rgb);
		vec3 s2 = srgb_to_linear(texture(resolved, clamp(uv + OFF[i].yx * r2, vec2(0.001), vec2(0.999))).rgb);
		float w1 = smoothstep(0.64, 1.02, max(s1.r, max(s1.g, s1.b)));
		float w2 = smoothstep(0.70, 1.05, max(s2.r, max(s2.g, s2.b)));
		acc += s1 * (w1 * 0.15) + s2 * (w2 * 0.11);
	}
	return base_lin + acc * (bloom_boost * 0.28 * genso_visual_quality);
}

float bayer2(ivec2 v) { return float(((v.x ^ v.y) << 1) + v.y); }

// Screen-space single solar scattering in Linear Light Space.
vec3 sun_scatter_linear(vec2 uv, vec3 color_lin, float noise) {
	vec2 ray = solar_screen.xy - uv;
	vec2 delta = vec2(ray.x * solar_screen.z, ray.y);
	float envelope = 1.0 - smoothstep(0.003, 0.48, dot(delta, delta));
	if (envelope <= 0.0) { return color_lin; }
	float radiance = 0.0;
	float transmittance = 1.0;
	for (int i = 0; i < 12; i++) {
		vec2 p = uv + ray * (0.995 - (float(i) + 0.12 + 0.72 * noise) * 0.082);
		vec3 sample_lin = srgb_to_linear(textureLod(resolved, clamp(p, vec2(0.001), vec2(0.999)), 0.0).rgb);
		float lit = smoothstep(0.28, 0.85, luma_lin(sample_lin));
		transmittance *= 0.66 + 0.34 * lit;
		radiance += lit * transmittance;
	}
	vec3 sunlight = mix(vec3(1.12, 0.82, 0.38), vec3(1.22, 0.40, 0.11), warmth);
	float amount = solar_screen.w * envelope * radiance * 0.024;
	return color_lin + sunlight * amount * (1.0 / (1.0 + color_lin * 0.85));
}

// Linear Color Correction: calibrated 3-way Lift/Gamma/Gain, perceptual vibrance,
// split-tone warmth/coolness, and gentle filmic highlight rolloff.
vec3 linear_color_grade(vec3 lin) {
	float y = luma_lin(lin);
	float mid_w = smoothstep(0.02, 0.55, y);
	// Subtle shadow lift & cool-indigo depth in dark corners, warm golden sunlight gain in peaks.
	vec3 lift = mix(vec3(-0.0015, 0.0010, 0.0042), vec3(0.0035, 0.0015, 0.0025), genso_indoor);
	vec3 gain = mix(vec3(1.022, 1.010, 0.992), vec3(1.045, 1.005, 0.972), warmth);
	vec3 graded = max(lin * mix(vec3(0.99), gain, mid_w) + lift * (1.0 - mid_w), vec3(0.0));

	// Perceptual vibrance: lifts muted foliage/fabric tones without oversaturating bright anime skin.
	float mx = max(graded.r, max(graded.g, graded.b));
	float mn = min(graded.r, min(graded.g, graded.b));
	float sat = (mx > 0.0001) ? ((mx - mn) / mx) : 0.0;
	float vib = 1.0 + (0.095 * (1.0 - sat * 0.78)) * genso_visual_quality;
	float gy = luma_lin(graded);
	graded = max(mix(vec3(gy), graded, vib), vec3(0.0));

	// Smooth linear highlight shoulder prevents harsh RGB channel clipping on bright blooms.
	vec3 over = max(graded - vec3(0.84), vec3(0.0));
	graded = graded - over + over / (1.0 + over * 1.15);
	return mix(lin, graded, genso_visual_quality);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 raw_srgb = texture(resolved, uv).rgb;
	vec2 step_px = SCREEN_PIXEL_SIZE / max(source_scale, 0.50);

	if (compact) {
		vec3 aa_srgb = compact_aa(uv, step_px, raw_srgb);
		if (radial_blur > 0.002) {
			ivec2 px_i = ivec2(FRAGCOORD.xy);
			float dither = (4.0 * bayer2(px_i & ivec2(1)) + bayer2((px_i >> ivec2(1)) & ivec2(1)) + 0.5) / 16.0;
			vec3 lin = apply_flight_radial_blur(uv, srgb_to_linear(aa_srgb), dither, SCREEN_PIXEL_SIZE);
			aa_srgb = linear_to_srgb(lin);
		}
		COLOR = vec4(clamp(aa_srgb, 0.0, 1.0), 1.0);
	} else {
		// 1. Edge AA (FXAA 3.11) + Linear-Space Temporal AA (TAA with YCoCg variance clipping).
		vec3 aa_srgb = edge_filter ? fxaa_311(uv, step_px, raw_srgb) : raw_srgb;
		vec3 lin = (taa_enabled && taa_blend > 0.001)
			? resolve_taa_linear(uv, step_px, aa_srgb)
			: srgb_to_linear(aa_srgb);

		ivec2 pixel = ivec2(FRAGCOORD.xy);
		float dither = (4.0 * bayer2(pixel & ivec2(1)) + bayer2((pixel >> ivec2(1)) & ivec2(1)) + 0.5) / 16.0;

		// 2. Linear-Space Velocity-Driven Flight Radial Motion Blur (zero cost when standing/walking).
		if (radial_blur > 0.002) {
			lin = apply_flight_radial_blur(uv, lin, dither, SCREEN_PIXEL_SIZE);
		}

		// 3. Linear Soft Bloom halo + Solar atmospheric scatter.
		lin = linear_soft_bloom(uv, SCREEN_PIXEL_SIZE, lin);
		if (solar_screen.w > 0.001 && genso_indoor < 0.5) {
			lin = sun_scatter_linear(uv, lin, dither);
		}

		// 4. Linear Color Correction + subtle cinematic lens vignette.
		lin = linear_color_grade(lin);
		vec2 field = 2.0 * uv - 1.0;
		float corner = smoothstep(0.32, 1.95, dot(field, field));
		lin *= 1.0 - (0.085 + 0.055 * radial_blur) * corner;

		// 5. Exact IEC Linear -> sRGB display transform + 8-bit de-banding Bayer dither.
		vec3 out_srgb = linear_to_srgb(lin) + (dither - 0.5) / 255.0;
		COLOR = vec4(clamp(out_srgb, 0.0, 1.0), 1.0);
	}
}
