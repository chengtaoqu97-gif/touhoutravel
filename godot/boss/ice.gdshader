shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back, depth_draw_opaque;
// True 3D volumetric Touhou danmaku rendered on instanced 3D SphereMesh geometry.
// Local -Z points along bullet velocity. Every bullet's 3D world radius matches
// ice_field.gd's exact collision radius for crisp 3D depth perception & hit accuracy.
// INSTANCE_CUSTOM: r = kind/15, g = seed, b = spawn_t (0..1 over 0.18s), a = threat_weight (0..1).
// kind: 0 rice/lance(Cirno) 1 crystal flake(Cirno) 2 medium orb(rainbow) 3 frozen orb
//       4 hail lance 5 player ice needle 6-12 small orbs (red blue green gold purple pearl indigo)
//       13 large guided orb 14 player moon bolt
global uniform vec3 genso_sun_direction;
global uniform vec3 genso_player_core;
global uniform vec3 genso_battle_axis;
global uniform float genso_focus_weight;
uniform int family;
varying flat vec4 ice;
varying vec3 world_normal;
varying flat float read_focus;
varying flat float passed_plane;

void vertex(){
	ice = INSTANCE_CUSTOM;
	float kind = round(ice.r * 15.0);
	bool is_friendly = (kind == 5.0 || kind == 14.0);
	float spawn_t = clamp(ice.b, 0.0, 1.0);
	// Classic Touhou 0.18s spawn-bloom telegraph: contracts cleanly from 1.42x magic spark into 1.0x crisp bullet!
	float bloom_scale = is_friendly ? 1.0 : mix(1.42, 1.0, smoothstep(0.0, 1.0, spawn_t));

	vec3 v = VERTEX;
	vec3 n = NORMAL;
	vec3 scale_vec = vec3(0.36);

	if (kind == 0.0 || kind == 4.0) {
		// 3D pointed crystal rice / ice lance oriented along -Z velocity.
		float r = 0.28;
		float taper = 1.0 - 0.56 * abs(v.z);
		v.xy *= taper;
		scale_vec = vec3(r, r, r * 2.75);
	} else if (kind == 5.0) {
		// Player ice needle: sleek sharp 3D diamond crystal spear with longer tail.
		float r = 0.25;
		float taper = 1.0 - 0.65 * abs(v.z);
		v.xy *= taper;
		float stretch = v.z > 0.0 ? 3.8 : 2.9;
		scale_vec = vec3(r, r, r * stretch);
	} else if (kind == 1.0) {
		// 3D faceted ice crystal diamond.
		float r = 0.36;
		float facet = 1.0 - 0.34 * abs(v.z);
		v.xy *= facet;
		scale_vec = vec3(r, r, r * 1.75);
	} else if (kind == 2.0 || kind == 3.0) {
		// 3D medium sphere orb (Perfect Freeze).
		float r = 0.48;
		scale_vec = vec3(r);
	} else if (kind == 13.0) {
		// Large menacing 3D guided energy orb with subtle pulse.
		float r = 0.78 * (1.0 + 0.045 * sin(TIME * 8.0 + ice.g * 6.283));
		scale_vec = vec3(r);
	} else if (kind == 14.0) {
		// 3D crescent comet moon bolt with long luminous trailing tail (+Z).
		float r = 0.47;
		float tail_stretch = v.z > 0.0 ? 3.6 : 1.25;
		float tail_pinch = v.z > 0.0 ? (1.0 - 0.62 * v.z) : 1.0;
		v.xy *= tail_pinch;
		v.z *= tail_stretch;
		scale_vec = vec3(r, r, r);
	} else {
		// Small 3D danmaku orbs (kinds 6-12).
		float r = 0.36;
		scale_vec = vec3(r);
	}

	scale_vec *= bloom_scale;
	VERTEX = v * scale_vec;
	NORMAL = normalize(n / max(scale_vec, vec3(0.05)));
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);

	// Depth-threat classification relative to Marisa's dodging plane.
	vec3 world_center = MODEL_MATRIX[3].xyz;
	vec3 rel = world_center - genso_player_core;
	float signed_depth = dot(rel, genso_battle_axis);
	float lateral_dist = length(rel - genso_battle_axis * signed_depth);
	float corridor_near = (1.0 - smoothstep(2.2, 7.5, lateral_dist)) * smoothstep(-0.8, 1.5, signed_depth) * (1.0 - smoothstep(18.0, 34.0, signed_depth));
	read_focus = is_friendly ? 1.0 : max(clamp(ice.a, 0.0, 1.0), corridor_near * 0.72);
	passed_plane = is_friendly ? 0.0 : smoothstep(-0.35, -3.2, signed_depth);
}

vec3 palette(float kind, float seed){
	if (kind == 0.0 || kind == 4.0) return vec3(0.18, 0.68, 1.0);
	if (kind == 1.0) return vec3(0.35, 0.86, 1.0);
	if (kind == 2.0) {
		float k = floor(seed * 7.0);
		if (k < 1.0) return vec3(1.0, 0.16, 0.22);
		if (k < 2.0) return vec3(1.0, 0.54, 0.10);
		if (k < 3.0) return vec3(1.0, 0.88, 0.12);
		if (k < 4.0) return vec3(0.18, 0.94, 0.36);
		if (k < 5.0) return vec3(0.18, 0.82, 1.0);
		if (k < 6.0) return vec3(0.24, 0.38, 1.0);
		return vec3(0.76, 0.26, 1.0);
	}
	if (kind == 3.0) return vec3(0.84, 0.92, 1.0);
	if (kind == 5.0) return vec3(0.40, 0.98, 1.0);
	if (kind == 6.0) return vec3(1.0, 0.15, 0.22);
	if (kind == 7.0) return vec3(0.18, 0.52, 1.0);
	if (kind == 8.0) return vec3(0.18, 0.94, 0.44);
	if (kind == 9.0) return vec3(1.0, 0.80, 0.14);
	if (kind == 10.0) return vec3(0.76, 0.24, 1.0);
	if (kind == 11.0) return vec3(0.86, 0.92, 1.0);
	if (kind == 12.0) return vec3(0.32, 0.28, 0.98);
	if (kind == 13.0) return vec3(0.26, 0.42, 1.0);
	return vec3(0.78, 0.44, 1.0);
}

void fragment(){
	float kind = round(ice.r * 15.0);
	bool is_friendly = (kind == 5.0 || kind == 14.0);
	vec3 tint = palette(kind, ice.g);
	vec3 n = NORMAL;
	vec3 view_dir = VIEW;
	float ndotv = clamp(abs(dot(n, view_dir)), 0.0, 1.0);
	float spawn_flash = is_friendly ? 0.0 : (1.0 - smoothstep(0.0, 0.85, clamp(ice.b, 0.0, 1.0)));

	// Directional 3D shading + specular glint gives unmistakable depth & volume in 3D space.
	vec3 key_dir = normalize(genso_sun_direction + vec3(0.0, 0.45, 0.15));
	float hemi = clamp(dot(normalize(world_normal), key_dir) * 0.5 + 0.5, 0.0, 1.0);
	float spec = max(dot(normalize(world_normal), normalize(key_dir + vec3(0.0, 0.6, 0.2))), 0.0);
	spec *= spec;
	spec *= spec;
	spec *= spec;
	spec *= spec;

	// Crisp Touhou white core matching the exact 48% lethal inner hitbox!
	// Approaching plane-corridor bullets sharpen their white core & dark ink outer rim for effortless 3D reading;
	// bullets already past Marisa soften white glare while keeping rich jewel spectacle.
	float core_pow = (kind == 13.0) ? 1.45 : ((kind == 2.0 || kind == 3.0) ? 1.72 : 1.92);
	float white_core = smoothstep(0.54, 0.86, pow(ndotv, core_pow));
	float ink_rim = (1.0 - smoothstep(0.16, 0.40, ndotv)) * smoothstep(0.03, 0.16, ndotv);
	float fresnel_glow = pow(1.0 - ndotv, 2.3);

	float threat_boost = mix(0.68, 1.18, read_focus) * mix(1.0, 0.62, passed_plane);
	float focus_clarity = 1.0 + 0.22 * genso_focus_weight * read_focus;
	float urgent_pulse = smoothstep(0.75, 0.96, read_focus) * (1.0 - passed_plane) * (0.5 + 0.5 * sin(TIME * 14.0));

	vec3 shaded_body = tint * mix(0.74, 1.32, hemi) + vec3(0.30) * spec;
	if (kind == 3.0) {
		shaded_body = mix(vec3(0.45, 0.65, 0.92), vec3(0.95, 0.98, 1.0), hemi);
	}
	// Stronger dark ink outline on approaching bullets so they never wash out against bright sky/water!
	float dark_strength = mix(0.56, 0.84, read_focus) * (1.0 - passed_plane * 0.45);
	vec3 ink_col = tint * 0.22;
	vec3 col = mix(shaded_body, ink_col, ink_rim * dark_strength);

	vec3 core_col = vec3(1.82) * threat_boost * focus_clarity;
	col = mix(col, core_col, white_core * mix(0.65, 1.0, read_focus) * (1.0 - passed_plane * 0.38));

	if (kind == 5.0) {
		float facet_spark = pow(abs(sin(dot(world_normal, vec3(4.0, 7.0, 5.0)) + TIME * 6.0)), 6.0);
		col += vec3(0.55, 1.65, 2.15) * fresnel_glow * 1.45 + vec3(1.4, 2.1, 2.4) * (0.45 * facet_spark);
	} else if (kind == 14.0) {
		col += mix(vec3(1.35, 0.65, 2.25), vec3(1.85, 1.85, 2.35), 0.5 + 0.5 * sin(TIME * 10.0)) * fresnel_glow * 1.55;
	} else {
		float crystal_glint = 0.0;
		if (kind == 0.0 || kind == 1.0 || kind == 4.0) {
			crystal_glint = pow(abs(sin(dot(world_normal, vec3(5.2, 8.4, 6.1)) + ice.g * 12.0 + TIME * 4.5)), 10.0) * 0.42;
		}
		vec3 prism_edge = (kind == 2.0 || kind == 3.0 || kind == 13.0)
			? mix(tint, tint.gbr * 1.12 + vec3(0.16, 0.14, 0.20), fresnel_glow * 0.52)
			: tint;
		vec3 glow_tint = mix(prism_edge, vec3(1.0, 0.90, 0.54), urgent_pulse * 0.48);
		col += glow_tint * fresnel_glow * (1.14 + 0.50 * read_focus) * mix(1.0, 0.58, passed_plane);
		col += vec3(1.15, 1.55, 1.85) * crystal_glint * mix(1.0, 0.50, passed_plane);
		// Prismatic Touhou birth-bloom flash
		vec3 bloom_col = mix(tint, vec3(1.92, 1.88, 1.76), 0.72 + 0.18 * fresnel_glow);
		col = mix(col, bloom_col, spawn_flash * 0.78);
	}

	ALBEDO = col;
}
