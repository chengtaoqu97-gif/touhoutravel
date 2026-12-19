shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back, depth_draw_opaque;
// True 3D volumetric Touhou danmaku rendered on instanced 3D SphereMesh geometry.
// Local -Z points along bullet velocity. Every bullet's 3D world radius matches
// ice_field.gd's exact collision radius for crisp 3D depth perception & hit accuracy.
// kind: 0 rice/lance(Cirno) 1 crystal flake(Cirno) 2 medium orb(rainbow) 3 frozen orb
//       4 hail lance 5 player ice needle 6-12 small orbs (red blue green gold purple pearl indigo)
//       13 large guided orb 14 player moon bolt
global uniform vec3 genso_sun_direction;
uniform int family;
varying flat vec4 ice;
varying vec3 world_normal;

void vertex(){
	ice = INSTANCE_CUSTOM;
	float kind = round(ice.r * 15.0);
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

	VERTEX = v * scale_vec;
	NORMAL = normalize(n / max(scale_vec, vec3(0.05)));
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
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
	vec3 tint = palette(kind, ice.g);
	vec3 n = NORMAL;
	vec3 view_dir = VIEW;
	float ndotv = clamp(abs(dot(n, view_dir)), 0.0, 1.0);

	// Directional 3D shading + specular glint gives unmistakable depth & volume in 3D space.
	vec3 key_dir = normalize(genso_sun_direction + vec3(0.0, 0.45, 0.15));
	float hemi = clamp(dot(normalize(world_normal), key_dir) * 0.5 + 0.5, 0.0, 1.0);
	float spec = max(dot(normalize(world_normal), normalize(key_dir + vec3(0.0, 0.6, 0.2))), 0.0);
	spec *= spec;
	spec *= spec;
	spec *= spec;
	spec *= spec;

	// Bright Touhou white core, rich 3D-shaded body, crisp dark rim for sky legibility, and HDR bloom edge.
	float core_pow = (kind == 13.0) ? 1.35 : ((kind == 2.0 || kind == 3.0) ? 1.55 : 1.75);
	float white_core = smoothstep(0.46, 0.86, pow(ndotv, core_pow));
	float rim_dark = (1.0 - smoothstep(0.18, 0.42, ndotv)) * smoothstep(0.05, 0.18, ndotv);
	float fresnel_glow = pow(1.0 - ndotv, 2.3);

	vec3 shaded_body = tint * mix(0.72, 1.34, hemi) + vec3(0.32) * spec;
	if (kind == 3.0) {
		shaded_body = mix(vec3(0.45, 0.65, 0.92), vec3(0.95, 0.98, 1.0), hemi);
	}
	vec3 col = mix(shaded_body, tint * 0.44, rim_dark * 0.60);
	col = mix(col, vec3(1.75), white_core);
	if (kind == 5.0) {
		float facet_spark = pow(abs(sin(dot(world_normal, vec3(4.0, 7.0, 5.0)) + TIME * 6.0)), 6.0);
		col += vec3(0.55, 1.65, 2.15) * fresnel_glow * 1.45 + vec3(1.4, 2.1, 2.4) * (0.45 * facet_spark);
	} else if (kind == 14.0) {
		col += mix(vec3(1.35, 0.65, 2.25), vec3(1.85, 1.85, 2.35), 0.5 + 0.5 * sin(TIME * 10.0)) * fresnel_glow * 1.55;
	} else {
		col += tint * fresnel_glow * 1.25;
	}

	ALBEDO = col;

}
