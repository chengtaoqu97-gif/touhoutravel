// Unified Physically Based Rendering (PBR) BRDF & Analytical Sky IBL library
// for all Gensokyo outdoor & Scarlet Devil Mansion indoor scenes.
// GLES 3.0 / WebGL 2 / OpenGL 3.3 safe (no negative pow, zero NaN divisions).

// Tokuyoshi/Kaplanyan Geometric Specular Anti-Aliasing: folds sub-pixel normal curvature
// into effective roughness so distant roof tiles, wet stones, and metals never shimmer.
float pbr_spec_aa(vec3 view_nrm, float rough) {
	vec3 dndx = dFdx(view_nrm);
	vec3 dndy = dFdy(view_nrm);
	float variance = clamp(dot(dndx, dndx) + dot(dndy, dndy), 0.0, 0.36);
	return clamp(sqrt(rough * rough + variance * 0.65), 0.08, 0.98);
}

// Schlick Fresnel with safe base clamp for GLES 3.0 mobile GPUs.
vec3 pbr_fresnel_schlick(float cos_theta, vec3 f0) {
	float x = clamp(1.0 - cos_theta, 0.0, 1.0);
	float x2 = x * x;
	return f0 + (vec3(1.0) - f0) * (x2 * x2 * x);
}

// Roughness-attenuated Fresnel for environment IBL reflections.
vec3 pbr_fresnel_roughness(float cos_theta, vec3 f0, float rough) {
	float x = clamp(1.0 - cos_theta, 0.0, 1.0);
	float x2 = x * x;
	return f0 + (max(vec3(1.0 - rough), f0) - f0) * (x2 * x2 * x);
}

// Energy-conserving Disney-Burley diffuse + Cook-Torrance GGX microfacet specular.
void pbr_direct_brdf(
	vec3 n, vec3 v, vec3 l,
	vec3 albedo, float rough, float metallic, float f0_dielectric,
	out vec3 diff_brdf, out vec3 spec_brdf
) {
	float ndl = max(dot(n, l), 0.0);
	if (ndl <= 0.0005) {
		diff_brdf = vec3(0.0);
		spec_brdf = vec3(0.0);
		return;
	}
	float ndv = max(dot(n, v), 0.001);
	vec3 h_raw = v + l;
	vec3 h = h_raw * inversesqrt(max(dot(h_raw, h_raw), 1e-6));
	float ndh = clamp(dot(n, h), 0.0, 1.0);
	float vdh = clamp(dot(v, h), 0.0, 1.0);

	float r = clamp(rough, 0.08, 0.98);
	float a = r * r;
	float a2 = max(a * a, 0.00025);

	// Trowbridge-Reitz GGX NDF
	float d_den = ndh * ndh * (a2 - 1.0) + 1.0;
	float d_ggx = a2 / max(3.14159265 * d_den * d_den, 0.0004);

	// Height-correlated Smith-GGX Visibility
	float gv = ndl * sqrt(ndv * ndv * (1.0 - a2) + a2);
	float gl = ndv * sqrt(ndl * ndl * (1.0 - a2) + a2);
	float vis = 0.5 / max(gv + gl, 0.001);

	vec3 f0 = mix(vec3(f0_dielectric), albedo, metallic);
	vec3 fres = pbr_fresnel_schlick(vdh, f0);

	// Clamp extreme grazing GGX fireflies to stay clean for HDR bloom & TAA.
	spec_brdf = fres * min(d_ggx * vis, 6.0) * ndl;

	// Disney Burley energy-conserving diffuse (subtle retro-reflection on rough stone/wood/soil).
	float fd90 = 0.5 + 2.0 * r * vdh * vdh;
	float fl_x = clamp(1.0 - ndl, 0.0, 1.0);
	float fv_x = clamp(1.0 - ndv, 0.0, 1.0);
	float fl = 1.0 + (fd90 - 1.0) * (fl_x * fl_x * fl_x * fl_x * fl_x);
	float fv = 1.0 + (fd90 - 1.0) * (fv_x * fv_x * fv_x * fv_x * fv_x);
	vec3 kd = (vec3(1.0) - fres) * (1.0 - metallic);
	diff_brdf = kd * (fl * fv * ndl / 3.14159265);
}

// Estevez-Kulla Charlie sheen lobe for velvet, moss, meadows, and flower petals.
float pbr_charlie_sheen(vec3 n, vec3 v, vec3 l, float rough) {
	float ndl = max(dot(n, l), 0.0);
	if (ndl <= 0.001) return 0.0;
	vec3 h_raw = v + l;
	vec3 h = h_raw * inversesqrt(max(dot(h_raw, h_raw), 1e-6));
	float ndh = clamp(dot(n, h), 0.0, 1.0);
	float inv_r = 1.0 / max(rough * rough, 0.08);
	float sin2h = max(1.0 - ndh * ndh, 0.0078125);
	float d_charlie = (2.0 + inv_r) * pow(sin2h, inv_r * 0.5) / 6.2831853;
	return min(d_charlie, 3.0) * ndl * 0.14;
}

// Analytical pre-filtered Sky/Ground PBR IBL specular reflection (zero cubemap cost, GLES3 safe).
// Gives wet cobbles, glazed roof tiles, lacquer, bronze, brass, and marble realistic sky & sunset bounce.
vec3 pbr_ibl_specular(
	vec3 world_nrm, vec3 world_view, vec3 sun_dir,
	vec3 p_albedo, float p_rough, float p_metallic, float p_f0_dielectric,
	float p_day, float p_dusk, float p_ao
) {
	vec3 r_dir = reflect(-world_view, world_nrm);
	float ndv = clamp(dot(world_nrm, world_view), 0.0, 1.0);
	float r = clamp(p_rough, 0.08, 0.98);
	// Softly blur horizon transition as roughness increases (analytical mip-level approximation).
	float blur = mix(0.06, 0.62, r * r);
	float sky_t = smoothstep(-blur, blur + 0.25, r_dir.y);
	float zenith_t = smoothstep(0.05, 0.85, r_dir.y);

	vec3 day_horizon = mix(vec3(0.54, 0.70, 0.84), vec3(0.95, 0.58, 0.36), p_dusk * 0.82);
	vec3 day_zenith = mix(vec3(0.18, 0.40, 0.76), vec3(0.32, 0.28, 0.54), p_dusk * 0.75);
	vec3 night_horizon = vec3(0.075, 0.115, 0.205);
	vec3 night_zenith = vec3(0.028, 0.046, 0.105);

	vec3 horizon = mix(night_horizon, day_horizon, p_day);
	vec3 zenith = mix(night_zenith, day_zenith, p_day);
	vec3 ground_col = mix(vec3(0.032, 0.042, 0.058), vec3(0.17, 0.19, 0.15), p_day);
	vec3 env_col = mix(ground_col, mix(horizon, zenith, zenith_t), sky_t);

	// Analytical sun reflection lobe inside the sky environment for glossy metals & wet surfaces.
	float sun_dot = max(dot(r_dir, sun_dir), 0.0);
	float lobe_exp = mix(48.0, 3.0, r * r);
	float sun_lobe = pow(sun_dot, lobe_exp) * smoothstep(0.0, 0.18, sun_dir.y) * (1.0 - r * 0.72);
	vec3 sun_tint = mix(vec3(1.15, 0.96, 0.74), vec3(1.30, 0.62, 0.28), p_dusk * 0.85);
	env_col += sun_tint * sun_lobe * (0.38 * p_day);

	vec3 f0 = mix(vec3(p_f0_dielectric), p_albedo, p_metallic);
	vec3 fres = pbr_fresnel_roughness(ndv, f0, r);
	// Specular occlusion (Lagarde) prevents bright sky reflections inside dark crevices.
	float spec_ao = clamp(pow(ndv + p_ao, exp2(-16.0 * r - 1.0)) - 1.0 + p_ao, 0.0, 1.0);
	return env_col * fres * spec_ao * mix(0.32, 0.82, p_metallic);
}

// Indoor Scarlet Devil Mansion warm chandelier + moonlit stained-glass PBR IBL reflection.
vec3 pbr_indoor_ibl(
	vec3 world_nrm, vec3 world_view,
	vec3 p_albedo, float p_rough, float p_metallic, float p_f0_dielectric, float p_ao
) {
	vec3 r_dir = reflect(-world_view, world_nrm);
	float ndv = clamp(dot(world_nrm, world_view), 0.0, 1.0);
	float r = clamp(p_rough, 0.08, 0.98);
	float up = smoothstep(-0.35, 0.65, r_dir.y);
	vec3 floor_bounce = vec3(0.11, 0.06, 0.075);
	vec3 chandelier_dome = mix(vec3(0.18, 0.16, 0.24), vec3(0.62, 0.42, 0.24), smoothstep(0.18, 0.92, r_dir.y));
	vec3 env_col = mix(floor_bounce, chandelier_dome, up);
	vec3 f0 = mix(vec3(p_f0_dielectric), p_albedo, p_metallic);
	vec3 fres = pbr_fresnel_roughness(ndv, f0, r);
	float spec_ao = clamp(pow(ndv + p_ao, exp2(-16.0 * r - 1.0)) - 1.0 + p_ao, 0.0, 1.0);
	return env_col * fres * spec_ao * mix(0.28, 0.88, p_metallic);
}
