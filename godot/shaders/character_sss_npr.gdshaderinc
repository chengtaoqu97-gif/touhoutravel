// Unified Character Pre-Integrated Subsurface Scattering (Skin SSS) &
// Mainstream Anime Non-Photorealistic Rendering (Non-Skin NPR) shader library.
// Covers Marisa, Cirno, Rumia, Aya, Hong Meiling, Patchouli, Villagers, and Wild Fairies.
// GLES 3.0 / WebGL 2 / OpenGL 3.3 safe (zero NaN divisions, no negative pow).

// Tokuyoshi/Kaplanyan Geometric Specular AA for clean anime highlights without edge shimmer.
float char_spec_aa(vec3 p_nrm, float p_rough) {
	vec3 dndx = dFdx(p_nrm);
	vec3 dndy = dFdy(p_nrm);
	float v = clamp(dot(dndx, dndx) + dot(dndy, dndy), 0.0, 0.34);
	return clamp(sqrt(p_rough * p_rough + v * 0.68), 0.14, 0.96);
}

// Screen-space surface curvature estimate (high on nose bridge, cheeks, chin, ears, fingers).
float char_curvature(vec3 p_nrm, vec3 p_view_pos) {
	float dn = length(fwidth(p_nrm));
	float dp = max(length(fwidth(p_view_pos)), 0.0025);
	return clamp((dn / dp) * 0.11, 0.18, 1.35);
}

// Smooth anime peach/porcelain skin classifier for combined body/outfit atlases.
float char_detect_skin_mask(vec3 p_col) {
	float luma = dot(p_col, vec3(0.299, 0.587, 0.114));
	float warm_rb = p_col.r - p_col.b;
	float warm_rg = p_col.r - p_col.g;
	float warm_gb = p_col.g - p_col.b;
	float hi_r = smoothstep(0.36, 0.62, p_col.r);
	float hi_l = smoothstep(0.26, 0.50, luma);
	float peach_rb = smoothstep(0.035, 0.12, warm_rb) * (1.0 - smoothstep(0.38, 0.58, warm_rb));
	float peach_rg = smoothstep(-0.015, 0.04, warm_rg) * (1.0 - smoothstep(0.20, 0.34, warm_rg));
	float not_yellow = 1.0 - smoothstep(0.18, 0.32, warm_gb - warm_rg);
	float not_blue = 1.0 - smoothstep(-0.02, 0.06, p_col.b - p_col.r);
	return clamp(hi_r * hi_l * peach_rb * peach_rg * not_yellow * not_blue, 0.0, 1.0);
}

// Pre-Integrated RGB Subsurface Scattering BRDF for anime character skin.
// Models deeper red dermal scattering vs shallower green/blue scatter, curvature-scaled
// hemoglobin terminator glow, warm backlit ear/cheek translucency, and dual-lobe living skin sheen.
void char_skin_sss_brdf(
	vec3 p_nrm, vec3 p_view, vec3 p_light,
	float p_curv, float p_ao, float p_rough,
	out vec3 out_diff, out vec3 out_spec
) {
	float ndl = dot(p_nrm, p_light);
	float ndv = clamp(dot(p_nrm, p_view), 0.001, 1.0);
	float curv = clamp(p_curv, 0.18, 1.35);

	// Per-channel dermal wrap widths: Red penetrates deep, Green medium, Blue shallow.
	float w_r = mix(0.34, 0.56, curv * 0.62);
	float w_g = mix(0.18, 0.30, curv * 0.62);
	float w_b = mix(0.08, 0.16, curv * 0.62);

	float sss_r = smoothstep(-w_r - 0.14, 0.24, ndl + 0.10);
	float sss_g = smoothstep(-w_g - 0.12, 0.24, ndl + 0.08);
	float sss_b = smoothstep(-w_b - 0.10, 0.25, ndl + 0.06);

	// Porcelain anime skin shadow color stays warm rosy-lavender (never muddy grey).
	vec3 shadow_col = vec3(0.64, 0.49, 0.54);
	vec3 lit_col = vec3(0.99, 0.96, 0.94);
	vec3 scatter = mix(shadow_col, lit_col, vec3(sss_r, sss_g, sss_b));

	// Sub-dermal hemoglobin scatter band concentrated along the light-shadow terminator.
	float term_pos = ndl + 0.09;
	float term_width = mix(0.17, 0.27, curv * 0.58);
	float term = exp(-(term_pos * term_pos) / max(term_width * term_width * 0.42, 0.005));
	scatter += vec3(0.25, 0.072, 0.044) * term * (0.72 + 0.36 * curv);

	// Backlit translucent dermal transmission (ears, cheeks, jawline, fingers).
	vec3 back_dir = normalize(-p_light + p_nrm * 0.46);
	float back_dot = clamp(dot(p_view, back_dir), 0.0, 1.0);
	float back_lobe = back_dot * back_dot * back_dot;
	float thin_rim = pow(1.0 - ndv, 2.2) * (0.45 + 0.55 * curv);
	float back_mask = smoothstep(-0.75, 0.32, -ndl) * (0.35 + 0.65 * thin_rim);
	scatter += vec3(0.36, 0.125, 0.072) * back_lobe * back_mask * 0.55;

	// Gentle ambient occlusion in crevices (neck, under chin, eyelids) tinted warmly by dermal bleed.
	vec3 ao_tint = mix(vec3(0.84, 0.72, 0.74), vec3(1.0), smoothstep(0.22, 0.88, p_ao));
	out_diff = scatter * ao_tint;

	// Dual-lobe living skin specular (very soft epidermis oil + subtle moist highlight, F0 = 0.028).
	vec3 h_raw = p_view + p_light;
	vec3 h = h_raw * inversesqrt(max(dot(h_raw, h_raw), 1e-6));
	float ndh = clamp(dot(p_nrm, h), 0.0, 1.0);
	float vdh = clamp(dot(p_view, h), 0.0, 1.0);
	float front = smoothstep(-0.08, 0.45, ndl);
	float f_x = clamp(1.0 - vdh, 0.0, 1.0);
	float fres = 0.028 + 0.18 * (f_x * f_x * f_x * f_x * f_x);
	float r_soft = clamp(p_rough, 0.38, 0.72);
	float lobe_broad = pow(ndh, mix(14.0, 6.0, r_soft)) * 0.16;
	float lobe_crisp = pow(ndh, mix(48.0, 22.0, r_soft)) * 0.20;
	out_spec = vec3(1.0, 0.93, 0.89) * (lobe_broad + lobe_crisp) * fres * front * p_ao * 1.45;
}

// Kajiya-Kay dual-band anime hair angel-ring highlight (primary ribbon + core + soft echo).
vec3 char_hair_npr_spec(
	vec3 p_strand_axis, vec3 p_view, vec3 p_light,
	vec3 p_albedo, float p_rough, float p_ao, float p_ndl
) {
	vec3 h_raw = p_view + p_light;
	vec3 h = h_raw * inversesqrt(max(dot(h_raw, h_raw), 1e-6));
	float front = smoothstep(-0.10, 0.46, p_ndl);
	float tilt = dot(p_strand_axis, h);
	float aa_soft = 0.026 * clamp(p_rough, 0.20, 0.90);
	float ribbon = 1.0 - smoothstep(0.032, 0.118 + aa_soft, abs(tilt - 0.14));
	float core = 1.0 - smoothstep(0.012, 0.048 + aa_soft, abs(tilt - 0.14));
	float echo = 1.0 - smoothstep(0.022, 0.095 + aa_soft, abs(tilt + 0.17));
	vec3 hair_tint = mix(vec3(1.0, 0.96, 0.90), max(p_albedo * 1.35, vec3(0.35)), 0.48);
	float mask = smoothstep(0.28, 0.82, p_ao) * front;
	return (hair_tint * (0.34 * ribbon + 0.12 * echo) + vec3(0.30, 0.28, 0.25) * core) * mask;
}

// Mainstream anime NPR shading for hair, cloth/silk/dress, metal/gold, and eye details.
// p_kind: 1=HAIR, 2=CLOTH, 3=METAL, 4=DETAILS (eyes/brows/mouth)
void char_npr_cel_brdf(
	int p_kind, vec3 p_nrm, vec3 p_view, vec3 p_light, vec3 p_strand_axis,
	vec3 p_albedo, float p_rough, float p_ao, float p_quality,
	out vec3 out_diff, out vec3 out_spec
) {
	float ndl = dot(p_nrm, p_light);
	float ndv = clamp(dot(p_nrm, p_view), 0.001, 1.0);
	float ao_s = mix(0.78, 1.0, smoothstep(0.24, 0.86, p_ao));
	float luma = dot(p_albedo, vec3(0.299, 0.587, 0.114));
	float is_white = smoothstep(0.62, 0.88, luma) * (1.0 - smoothstep(0.10, 0.26, max(p_albedo.r, max(p_albedo.g, p_albedo.b)) - min(p_albedo.r, min(p_albedo.g, p_albedo.b))));
	float is_warm = smoothstep(0.06, 0.28, p_albedo.r - p_albedo.b);

	vec3 h_raw = p_view + p_light;
	vec3 h = h_raw * inversesqrt(max(dot(h_raw, h_raw), 1e-6));
	float ndh = clamp(dot(p_nrm, h), 0.0, 1.0);
	float front = smoothstep(-0.08, 0.48, ndl);

	out_spec = vec3(0.0);

	if (p_kind == 1) {
		// HAIR NPR: silky 2-step cel ramp + warm/tinted terminator + Kajiya-Kay angel ring.
		float lit = smoothstep(-0.14, 0.18, ndl + 0.05);
		float broad = smoothstep(0.30, 0.70, ndl);
		float term = 1.0 - smoothstep(0.015, 0.15, abs(ndl + 0.02));
		vec3 sh_col = mix(vec3(0.36, 0.34, 0.48), vec3(0.48, 0.34, 0.32), is_warm);
		vec3 shade = mix(sh_col, vec3(0.90, 0.88, 0.86), lit);
		shade += vec3(0.14, 0.135, 0.125) * broad;
		shade += mix(vec3(0.12, 0.08, 0.16), vec3(0.22, 0.095, 0.04), is_warm) * term;
		out_diff = shade * ao_s;
		out_spec = char_hair_npr_spec(p_strand_axis, p_view, p_light, p_albedo, p_rough, p_ao, ndl);
	} else if (p_kind == 3) {
		// METAL / GOLD NPR: deep bronze/steel shadow, crisp bright cel highlight band & sparkle.
		float lit = smoothstep(-0.10, 0.14, ndl + 0.02);
		float mid = smoothstep(0.28, 0.62, ndl);
		float term = 1.0 - smoothstep(0.01, 0.12, abs(ndl + 0.01));
		vec3 sh_col = mix(vec3(0.22, 0.24, 0.36), vec3(0.44, 0.29, 0.18), is_warm);
		out_diff = (mix(sh_col, vec3(0.92, 0.90, 0.86), lit) + vec3(0.20, 0.18, 0.14) * mid + vec3(0.18, 0.10, 0.04) * term) * ao_s;
		float spec_th = mix(0.84, 0.955, 1.0 - clamp(p_rough, 0.15, 0.85));
		float peak = smoothstep(spec_th - 0.10, 0.995, ndh);
		vec3 metal_tint = mix(vec3(0.85, 0.90, 1.02), vec3(1.06, 0.84, 0.38), is_warm);
		out_spec = metal_tint * peak * (0.55 + 0.45 * peak) * front * 1.15;
	} else if (p_kind == 4) {
		// EYE / DETAILS NPR: clear soft-wrap illumination (no harsh shadow bands) + crisp cornea sparkle.
		float lit = smoothstep(-0.48, 0.34, ndl);
		out_diff = mix(vec3(0.68, 0.65, 0.70), vec3(0.98, 0.97, 0.96), lit);
		float glint = smoothstep(0.955, 0.996, ndh);
		out_spec = vec3(0.62, 0.58, 0.50) * glint * front;
	} else {
		// CLOTH / SILK / DRESS / RIBBON / SHOES NPR: crisp anime cel ramp with chromatic shadow shift + silk sheen.
		float lit = smoothstep(-0.12, 0.17, ndl + 0.03);
		float broad = smoothstep(0.32, 0.72, ndl);
		float term = 1.0 - smoothstep(0.015, 0.135, abs(ndl + 0.01));
		vec3 sh_dark = mix(vec3(0.26, 0.25, 0.38), vec3(0.40, 0.24, 0.30), is_warm * 0.65);
		vec3 sh_col = mix(sh_dark, vec3(0.56, 0.58, 0.72), is_white);
		vec3 lit_col = mix(vec3(0.87, 0.86, 0.86), vec3(0.93, 0.93, 0.95), is_white);
		vec3 shade = mix(sh_col, lit_col, lit);
		shade += vec3(0.15, 0.145, 0.14) * broad;
		shade += mix(vec3(0.11, 0.06, 0.10), vec3(0.16, 0.09, 0.05), is_warm) * term;
		float lambert = clamp(0.75 * ndl + 0.25, 0.0, 1.0);
		shade = mix(shade, mix(sh_col, vec3(0.96, 0.95, 0.94), lambert), 0.22);
		out_diff = shade * ao_s;
		if (p_quality > 0.25) {
			float sheen = smoothstep(0.50, 0.94, 1.0 - ndv) * smoothstep(-0.05, 0.52, ndl);
			vec3 sheen_tint = mix(vec3(0.15, 0.16, 0.26), vec3(0.18, 0.18, 0.22), is_white);
			out_spec = sheen_tint * sheen * (0.65 + 0.35 * p_ao);
		}
	}
}

// Unified crisp two-step anime silhouette rim light (sun gold / dusk amber / moon cyan / indoor candle).
vec3 char_npr_rim(
	vec3 p_world_nrm, vec3 p_world_view,
	vec3 p_sun_dir, vec3 p_moon_dir,
	float p_day, float p_dusk, float p_dawn, float p_indoor,
	float p_strength, float p_ao
) {
	float edge = 1.0 - clamp(abs(dot(p_world_nrm, p_world_view)), 0.0, 1.0);
	float aa = min(0.14, 0.42 * fwidth(edge));
	float step_rim = smoothstep(0.56 - aa, 0.86 + aa, edge) * smoothstep(0.32, 0.78, p_ao);
	float solar = smoothstep(-0.28, 0.72, dot(p_world_nrm, p_sun_dir)) * (0.52 + 0.48 * max(0.0, -dot(p_world_view, p_sun_dir)));
	float lunar = smoothstep(-0.28, 0.72, dot(p_world_nrm, p_moon_dir)) * (0.52 + 0.48 * max(0.0, -dot(p_world_view, p_moon_dir)));
	vec3 gold_rim = mix(vec3(1.0, 0.93, 0.78), vec3(1.0, 0.64, 0.40), max(p_dusk, p_dawn * 0.60));
	vec3 outdoor_rim = mix(vec3(0.48, 0.64, 0.94) * lunar, gold_rim * solar, p_day);
	vec3 indoor_rim = vec3(0.95, 0.70, 0.48) * (0.45 + 0.55 * max(0.0, p_world_nrm.y));
	vec3 col = mix(outdoor_rim, indoor_rim, clamp(p_indoor, 0.0, 1.0));
	return col * step_rim * p_strength;
}
