shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, ambient_light_disabled;
#include "res://shaders/hemisphere.gdshaderinc"
#include "res://shaders/weather_light.gdshaderinc"
#include "res://shaders/moon_sites.gdshaderinc"
global uniform float genso_daylight;
global uniform float genso_dusk;
global uniform vec3 genso_sun_direction;
global uniform float genso_visual_quality;
uniform sampler2D brush : repeat_enable, filter_linear_mipmap;
uniform sampler2D timber : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D granite : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D glaze : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bark_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D foliage_atlas : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform bool temple = false;
uniform bool planted = false;

varying vec3 local_pos;
varying vec3 scene_pos;
varying vec3 nrm;
varying vec3 fill;
varying vec2 leaf_uv;
varying float has_leaf_uv;
varying float tint;
varying flat int kind;

// Bounded screen-space height-to-normal perturbation (zero tangent buffer needed, GLES3 safe).
vec3 surface_bump(vec3 n, vec3 view_pos, float h) {
	vec3 dx = dFdx(view_pos);
	vec3 dy = dFdy(view_pos);
	vec3 u = cross(dy, n);
	vec3 v = cross(n, dx);
	float det = dot(dx, u);
	vec3 slope = (dFdx(h) * u + dFdy(h) * v) * sign(det) / max(abs(det), 0.000001);
	return normalize(n - slope * inversesqrt(1.0 + dot(slope, slope) * 5.0));
}

void vertex() {
	kind = int(round(COLOR.a * 32.0));
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	local_pos = VERTEX;
	scene_pos = world;
	leaf_uv = UV;
	has_leaf_uv = step(0.001, UV.x + UV.y);
	tint = 1.0;
	if (planted) {
		vec3 origin = MODEL_MATRIX[3].xyz;
		tint = 0.85 + 0.24 * fract(sin(dot(origin.xz, vec2(0.67, 0.92))) * 112.5);
		float wind = sin(world.x * 0.31 + world.z * 0.23 + TIME * 1.72) + 0.38 * sin(world.z * 0.72 + TIME * 2.55);
		float lever = clamp(VERTEX.y / 15.0, 0.0, 1.0);
		VERTEX.x += (0.24 * lever * lever + (kind == 9 ? 0.028 : 0.0)) * wind;
		VERTEX.z += 0.068 * lever * sin(TIME * 2.0 + world.x);
	} else if (kind == 9) {
		VERTEX.x += sin(TIME * 1.65 + world.z * 1.55 + world.x) * 0.028;
	} else if (temple && kind == 2 && VERTEX.y > 20.5) {
		// Gentle breeze billow on the Palanquin Ship hemp sail.
		float billow = sin(TIME * 1.85 + VERTEX.y * 0.42 + VERTEX.z * 0.28) * 0.085;
		VERTEX.x += billow * smoothstep(20.5, 28.0, VERTEX.y);
	} else if (temple && kind == 10) {
		// Subtle flutter on temple vertical banners.
		float flut = sin(TIME * 2.4 + world.x * 1.1 + VERTEX.y * 1.4) * 0.022;
		VERTEX.z += flut * (1.0 - smoothstep(1.2, 4.6, VERTEX.y));
	}
	cloud_penumbra = sky_occlusion(world);
	fill = hemisphere_fill(nrm, world, genso_daylight, vec3(1.0));
}

#include "res://shaders/filtered_joint.gdshaderinc"

void fragment() {
	vec3 p = local_pos;
	vec3 w = scene_pos;
	vec3 face = normalize(nrm) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 axis = abs(face);
	vec2 uv = axis.y > 0.71 ? p.xz : vec2(axis.x > axis.z ? p.z : p.x, p.y);
	vec3 col = COLOR.rgb * tint;
	float day = genso_daylight;
	float lamp = 1.0 - smoothstep(0.06, 0.84, day);
	float range_m = distance(w, CAMERA_POSITION_WORLD);
	float close = 1.0 - smoothstep(18.0, 62.0, range_m);
	float bump_fade = close * smoothstep(0.15, 0.55, genso_visual_quality);

	float spec = 0.24;
	float rough = 0.72;
	float metal = 0.0;
	float sss_amt = 0.0;
	vec3 sss_col = vec3(1.0);
	vec3 glow = vec3(0.0);
	int k = kind;
	ALPHA = 1.0;
	ALPHA_SCISSOR_THRESHOLD = 0.34;
	ALPHA_ANTIALIASING_EDGE = 0.25;

	if (k == 0) {
		// Authentic Japanese glazed clay roof tiles (marugawara & hiragawara) with real normal relief.
		vec2 tiles = (abs(face.x) > abs(face.z) ? p.zx : p.xz) * vec2(3.87, 3.32);
		vec2 footprint = fwidth(tiles);
		float curve = cos(tiles.x * TAU) * (1.0 - smoothstep(0.22, 0.65, footprint.x));
		float seam = filtered_joint(tiles.y - 0.08, 0.04);
		float variation = sin(dot(floor(tiles), vec2(74.731, 8.92))) * 0.068 * (1.0 - smoothstep(0.25, 0.85, max(footprint.x, footprint.y)));
		vec3 glz = texture(glaze, uv * 0.56).rgb;
		float tile_h = curve * 0.55 - seam * 0.45 + (glz.r - 0.5) * 0.22;
		// Authentic smoked ibushi-gin silver-indigo ceramic tile glaze.
		float luma = dot(col, vec3(0.28, 0.58, 0.14));
		col = mix(col, vec3(luma) * vec3(0.84, 0.92, 1.05), 0.36);
		col *= 0.78 + 0.18 * glz.r + close * (curve * 0.12 - 0.20 * seam + variation);
		float valley_moss = smoothstep(0.62, 0.84, glz.g) * max(0.0, -curve) * smoothstep(0.35, 0.85, face.y);
		col = mix(col, vec3(0.18, 0.26, 0.15), valley_moss * 0.28);
		if (bump_fade > 0.02) {
			NORMAL = surface_bump(NORMAL, VERTEX, tile_h * 0.028 * bump_fade);
		}
		spec = 0.52;
		rough = mix(0.46, 0.34, clamp(curve * 0.5 + 0.5, 0.0, 1.0));
	} else if (k == 1) {
		// Detect organic bark (cedar trunks or Myouren courtyard cherry trunks) vs architectural timber.
		bool is_bark = planted || (temple && abs(p.x) > 4.5 && abs(p.x) < 22.0 && p.z > 4.0 && p.z < 30.0
			&& p.y < 12.5 && axis.x < 0.98 && axis.y < 0.92 && axis.z < 0.98);
		if (is_bark) {
			// Seamless cylindrical triplanar bark wrap (zero diagonal stretching or shadow crush).
			float u_cyl = atan(face.z, face.x) * 0.48 + (w.x * 0.11 + w.z * 0.09);
			vec2 buv = vec2(u_cyl, w.y * 0.34);
			vec3 bk = texture(bark_tex, buv).rgb;
			float fis = dot(bk, vec3(0.32, 0.56, 0.12));
			vec3 natural_bark = bk * mix(vec3(0.92, 0.84, 0.76), vec3(1.18, 1.04, 0.90), clamp(col.r * 1.4, 0.0, 1.0));
			col = mix(col * 0.95, natural_bark, 0.78) * (0.78 + 0.46 * smoothstep(0.14, 0.68, fis));
			float foot_moss = (1.0 - smoothstep(0.0, 1.35, p.y)) * smoothstep(0.34, 0.64, bk.g + 0.12);
			col = mix(col, vec3(0.19, 0.29, 0.14), foot_moss * 0.55);
			if (bump_fade > 0.02) {
				NORMAL = surface_bump(NORMAL, VERTEX, fis * 0.036 * bump_fade);
			}
			rough = 0.90;
			spec = 0.12;
		} else {
			vec2 grain_uv = uv * (axis.y > 0.7 ? vec2(0.28, 1.55) : vec2(2.15, 0.28));
			vec3 tm = texture(timber, grain_uv).rgb;
			float gr = tm.r;
			float plank_seam = 0.0;
			if (axis.y > 0.75) {
				// Distinct corridor/veranda/ship-deck timber planks with board-to-board variation.
				vec2 pl = p.xz * vec2(3.6, 0.45);
				float seam_x = filtered_joint(pl.x - 0.5, 0.0175);
				float board_v = sin(floor(pl.x) * 19.37 + floor(pl.y) * 5.13) * 0.065;
				col *= 0.96 + board_v;
				plank_seam = seam_x * 0.24 * close;
			}
			col *= 0.68 + 0.58 * gr - plank_seam;
			// Natural damp weathering near ground sills.
			col *= mix(vec3(0.76, 0.78, 0.76), vec3(1.0), smoothstep(0.0, 0.65, p.y));
			if (bump_fade > 0.02) {
				NORMAL = surface_bump(NORMAL, VERTEX, (gr * 0.018 - plank_seam * 0.045) * bump_fade);
			}
			rough = axis.y > 0.75 ? 0.56 : 0.68;
			spec = axis.y > 0.75 ? 0.34 : 0.22;
		}
	} else if (k == 4) {
		// Authentic Kyoto cinnabar-vermilion urushi lacquer (deep rich satin sheen, not flat neon red).
		vec2 grain_uv = uv * (axis.y > 0.7 ? vec2(0.25, 1.4) : vec2(2.0, 0.25));
		float gr = texture(timber, grain_uv).r;
		col *= vec3(0.86, 0.78, 0.76) * (0.78 + 0.34 * gr);
		col *= mix(vec3(0.72, 0.70, 0.72), vec3(1.0), smoothstep(0.0, 0.55, p.y));
		if (bump_fade > 0.02) {
			NORMAL = surface_bump(NORMAL, VERTEX, gr * 0.010 * bump_fade);
		}
		rough = 0.34;
		spec = 0.56;
	} else if (k == 2) {
		if (temple && p.y > 19.5) {
			// Palanquin Ship woven hemp-linen sail with vertical stitched panel ribs & backlit translucency.
			vec2 suv = uv * vec2(1.4, 1.4);
			float weave = texture(timber, suv * 3.8).r * 0.5 + texture(timber, suv.yx * 3.8).r * 0.5;
			float panel = filtered_joint(uv.x * 1.15 - 0.5, 0.0275);
			col *= (0.86 + 0.22 * weave - 0.14 * panel * close);
			if (bump_fade > 0.02) {
				NORMAL = surface_bump(NORMAL, VERTEX, (weave * 0.012 - panel * 0.03) * bump_fade);
			}
			rough = 0.82;
			spec = 0.12;
			sss_amt = 0.42;
			sss_col = vec3(1.0, 0.90, 0.74);
		} else {
			// Hand-troweled Japanese shikkui lime plaster with subtle eave weathering & micro-stucco relief.
			vec3 pl = texture(granite, uv * 0.72).rgb;
			vec3 st = texture(brush, uv * 0.24).rgb;
			col *= 0.88 + 0.18 * pl.r + 0.06 * (st.g - 0.5);
			// Warm rain-shadow & foundation damp darkening.
			float base_damp = 1.0 - smoothstep(0.0, 0.75, p.y);
			col *= mix(1.0, 0.82, base_damp * 0.7);
			if (bump_fade > 0.02) {
				NORMAL = surface_bump(NORMAL, VERTEX, pl.r * 0.012 * bump_fade);
			}
			rough = 0.86;
			spec = 0.10;
		}
	} else if (k == 3) {
		// Cut granite flagstones, steps, stone lanterns & mossy garden boulders.
		vec3 g = texture(granite, uv * 0.95).rgb;
		vec3 g2 = texture(granite, uv * 2.65 + vec2(0.31, 0.17)).rgb;
		float mineral = g.r * 0.65 + g2.r * 0.35;
		bool is_eientei_rock = (!temple && p.y < 1.65 && axis.y < 0.96 && (p.x < 5.5 || p.z < 24.0));
		if (is_eientei_rock) {
			// Refine bright orange/chalky pond boulders into authentic weathered dark Kyoto granite & kurama stone.
			float luma = dot(col, vec3(0.30, 0.55, 0.15));
			col = mix(col, vec3(luma * 0.86, luma * 0.88, luma * 0.82), 0.58);
			float wet_rim = 1.0 - smoothstep(-0.18, 0.26, p.y);
			col *= mix(1.0, 0.56, wet_rim);
			rough = mix(0.68, 0.24, wet_rim);
			spec = mix(0.28, 0.68, wet_rim);
		} else {
			rough = 0.64;
			spec = 0.28;
		}
		col *= 0.66 + 0.56 * mineral;
		float moss = smoothstep(0.42, 0.72, g.g) * (1.0 - smoothstep(0.06, 0.55, p.y)) * smoothstep(0.15, 0.85, face.y);
		col = mix(col, vec3(0.16, 0.26, 0.13) * (0.75 + 0.55 * mineral), moss * 0.58);
		float joint_h = 0.0;
		if (temple && p.y < 0.09 && abs(p.x) < 3.05 && p.z > 6.8) {
			vec2 cell = p.xz / vec2(0.90, 0.51);
			float bevel = max(filtered_joint(cell.x, 0.0315), filtered_joint(cell.y, 0.0315));
			float slab_var = sin(dot(floor(cell), vec2(13.42, 7.13))) * 0.065;
			col *= 0.86 - 0.30 * bevel * close + slab_var;
			// Faint moss tucked into outer stone joints.
			float edge_m = smoothstep(1.3, 2.8, abs(p.x)) * bevel;
			col = mix(col, vec3(0.17, 0.24, 0.14), edge_m * 0.45 * close);
			joint_h = -bevel * 0.045;
			rough = mix(0.56, 0.78, bevel);
			spec = 0.34;
		}
		if (bump_fade > 0.02) {
			NORMAL = surface_bump(NORMAL, VERTEX, (mineral * 0.026 + joint_h) * bump_fade);
		}
	} else if (k == 5) {
		// Gilded bronze, altar gold, roof finials, temple incense burner & bronze lanterns.
		float pat = texture(granite, uv * 1.4).g;
		float verdigris = smoothstep(0.56, 0.82, pat) * smoothstep(0.1, 0.9, face.y);
		bool is_dark_bronze = (col.r + col.g + col.b) < 1.25;
		if (is_dark_bronze) {
			col = mix(col, vec3(0.24, 0.42, 0.35), verdigris * 0.34);
			rough = mix(0.36, 0.62, verdigris * 0.45);
		} else {
			rough = 0.26;
		}
		metal = 0.78;
		spec = 0.68;
		glow = col * (0.04 + 0.05 * day);
		if (bump_fade > 0.02) {
			NORMAL = surface_bump(NORMAL, VERTEX, pat * 0.012 * bump_fade);
		}
	} else if (k == 6 || k == 7) {
		// Mulberry washi shoji paper screens & glowing paper lanterns.
		float fiber = texture(granite, uv * 2.4).r;
		float flicker = 0.96 + 0.04 * sin(TIME * 2.6 + w.x * 1.3 + w.z * 0.7);
		float warm_core = 0.82 + 0.26 * fiber;
		float light_l = k == 6 ? (0.10 + 0.56 * lamp) : (0.38 + 0.82 * lamp);
		glow = vec3(1.0, 0.62, 0.30) * light_l * flicker * warm_core;
		col *= 0.62 + 0.14 * fiber;
		rough = 0.88;
		sss_amt = 0.55;
		sss_col = vec3(1.0, 0.82, 0.56);
	} else if (k == 9) {
		// Photorealistic botanical foliage (alpha-to-coverage anti-aliased atlas for bamboo/cedar/sakura/fern/cherry,
		// plus natural backlit shading for Eientei maple clusters & fallen petals).
		float paper = 0.68;
		bool is_pink = (col.r > col.g * 1.15 && col.b > col.g * 1.02);
		if (has_leaf_uv > 0.5) {
			vec4 tex = texture(foliage_atlas, leaf_uv);
			ALPHA = tex.a;
			paper = dot(tex.rgb, vec3(0.28, 0.58, 0.14));
			// Preserve delicate Somei-Yoshino pink petal detail without noon highlight blowout.
			vec3 atlas_tint = is_pink ? mix(vec3(0.64, 0.56, 0.62), tex.rgb * 0.86, 0.85)
				: mix(vec3(0.46, 0.58, 0.52), tex.rgb * 1.22, paper);
			col *= atlas_tint;
			if (bump_fade > 0.02) {
				NORMAL = surface_bump(NORMAL, VERTEX, paper * 0.015 * bump_fade);
			}
		} else {
			// Eientei red Japanese maples (06_maple.res) & scattered cherry petals:
			float fleck = texture(brush, w.xz * 0.65 + w.y * 0.42).g;
			col *= mix(vec3(0.74, 0.64, 0.68), vec3(1.16, 1.06, 0.90), fleck);
			paper = 0.55 + 0.35 * fleck;
		}
		float sun_dot = abs(dot(face, genso_sun_direction));
		glow = is_pink ? col * (0.025 + 0.035 * day) : col * (0.065 + 0.105 * day + 0.07 * sun_dot * day);
		rough = is_pink ? 0.62 : 0.44;
		spec = is_pink ? 0.20 : 0.34;
		sss_amt = is_pink ? 0.34 : 0.56;
		sss_col = is_pink ? vec3(1.02, 0.72, 0.82) : vec3(0.92, 1.05, 0.36);
	} else if (k == 10) {
		// Temple calligraphy plaques & vertical red/gold Bishamonten banners.
		float silk = texture(timber, uv * 4.5).r;
		float fold = 0.92 + 0.10 * sin(p.y * 5.2 + p.x * 2.1 + TIME * 1.8);
		col *= (0.86 + 0.20 * silk) * fold;
		if (bump_fade > 0.02) {
			NORMAL = surface_bump(NORMAL, VERTEX, silk * 0.010 * bump_fade);
		}
		rough = 0.52;
		spec = 0.36;
		sss_amt = 0.26;
		sss_col = vec3(1.0, 0.45, 0.22);
	} else if (k == 11) {
		// Eientei Bamboo Forest ground bank: damp mossy woodland loam + fallen bamboo leaves + packed trail.
		vec3 noise = texture(brush, p.xz * 0.17).rgb;
		vec3 gr = texture(granite, p.xz * 0.78).rgb;
		float path = (1.0 - smoothstep(0.94, 1.92, abs(p.x - bamboo_path(p.z)) + noise.x * 0.28)) * smoothstep(23.0, 28.0, p.z);
		float court = 1.0 - smoothstep(21.0, 28.0, max(abs(p.x), abs(p.z)));
		vec3 moss = mix(vec3(0.11, 0.18, 0.085), vec3(0.22, 0.29, 0.13), noise.g);
		vec3 straw = vec3(0.45, 0.37, 0.22) * (0.72 + 0.48 * gr.r);
		vec3 forest_bed = mix(moss, straw, smoothstep(0.38, 0.76, noise.b * 0.6 + gr.g * 0.4) * 0.50);
		vec3 court_gravel = vec3(0.42, 0.40, 0.34) * (0.72 + 0.56 * gr.r);
		col = mix(forest_bed, court_gravel, court * 0.66);
		col = mix(col, vec3(0.50, 0.41, 0.28) * (0.68 + 0.62 * gr.r), path);
		col *= 0.68 + 0.62 * gr.r;
		float spots = texture(brush, p.xz * 0.052 + TIME * 0.0015).b;
		col *= 0.74 + 0.38 * smoothstep(0.24, 0.72, spots);
		if (bump_fade > 0.02) {
			NORMAL = surface_bump(NORMAL, VERTEX, gr.r * 0.024 * bump_fade);
		}
		rough = 0.86;
		spec = 0.14;
	} else if (k == 13) {
		// Photorealistic Moso bamboo culms: waxy olive-jade culm, fine longitudinal fibers,
		// raised subtle nodal ridge + pale powdery whitish-green sheath band below each node.
		float seg = p.y * 2.15;
		float ridge_dark = filtered_joint(seg - 0.5, 0.016);
		float powder_band = filtered_joint(seg - 0.468, 0.024);
		float fiber_phase = (p.x * 1.1 + p.z * 0.9) * 320.0 + p.y * 2.0;
		float fiber = sin(fiber_phase) * 0.036 * (1.0 - smoothstep(1.0, 3.1, fwidth(fiber_phase)));
		float age_var = texture(timber, vec2((p.x + p.z) * 1.8, p.y * 0.35)).r;
		col *= 0.82 + fiber + 0.14 * age_var + 0.22 * smoothstep(0.0, 10.0, p.y) - 0.16 * ridge_dark;
		// Characteristic pale powdery ring below each bamboo node!
		col = mix(col, vec3(0.56, 0.64, 0.48), powder_band * 0.42);
		col += vec3(0.025, 0.042, 0.012) * smoothstep(0.1, 1.4, p.y);
		if (bump_fade > 0.02) {
			float culm_h = ridge_dark * 0.035 + fiber * 0.18 + age_var * 0.012;
			NORMAL = surface_bump(NORMAL, VERTEX, culm_h * bump_fade);
		}
		glow = col * vec3(0.055, 0.088, 0.038) * day;
		rough = 0.36;
		spec = 0.54;
	}

	// Warm lantern light pools along corridors, eaves & temple approach at dusk/night.
	if (!planted) {
		float edge = temple ? abs(abs(p.x) - 5.4) : min(abs(p.z), abs(p.x - 11.0));
		float pools = 1.0 - smoothstep(0.35, 3.8, edge);
		glow += col * lamp * vec3(0.82, 0.35, 0.12) * pools * (1.0 - smoothstep(2.8, 5.4, p.y));
	}

	vec3 light = fill + mix(vec3(0.145, 0.178, 0.245), vec3(0.255, 0.245, 0.225), day);
	if (planted) {
		float dapple = 0.72 + 0.28 * sin(w.x * 1.65 + w.z * 0.53 + sin(w.y * 0.62 + TIME * 0.22));
		col *= mix(vec3(0.72, 0.80, 0.78), vec3(0.99, 0.99, 0.92), dapple);
		if (!temple) {
			float shelter = 1.0 - smoothstep(1.0, 14.5, p.y);
			col *= mix(0.64, 1.0, dapple * (1.0 - shelter * 0.70));
			glow *= 0.58;
		}
	} else if (k != 7 && k != 6) {
		glow += col * lamp * vec3(0.095, 0.068, 0.054);
	}

	// Atmospheric depth mist blending cleanly into Gensokyo horizon haze.
	float mist = 1.0 - exp(-max(range_m - 10.0, 0.0) * (temple ? 0.0029 : 0.0086));
	vec3 haze = mix(vec3(0.048, 0.105, 0.195), vec3(0.42, 0.58, 0.62), day);
	haze = mix(haze, vec3(0.65, 0.52, 0.43), genso_dusk * 0.72);
	glow = mix(glow, haze, mist * 0.70);
	col *= 1.0 - mist * 0.80;

	ALBEDO = sky_shade(col, cloud_penumbra);
	EMISSION = glow + light * col * (1.0 - metal * 0.45);
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	BACKLIGHT = sss_col * sss_amt;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float wrap = (BACKLIGHT.r + BACKLIGHT.g + BACKLIGHT.b > 0.05) ? 0.30 : 0.10;
	float diff = clamp((ndl + wrap) / (1.0 + wrap), 0.0, 1.0);
	// Subsurface transmission for foliage, shoji paper & linen ship sail.
	vec3 sss = vec3(0.0);
	if (BACKLIGHT.r + BACKLIGHT.g + BACKLIGHT.b > 0.05) {
		float through = smoothstep(-0.10, 0.78, -ndl);
		float back_v = smoothstep(-0.20, 0.82, dot(-LIGHT, VIEW));
		sss = BACKLIGHT * through * (0.35 + 0.65 * back_v) * 0.75;
	}
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (vec3(diff) + sss) / PI;

	// Physically-grounded GGX microfacet specular (tiles, lacquer, bronze, wet stone, waxy bamboo & leaves).
	if (ndl > 0.005) {
		vec3 h = normalize(VIEW + LIGHT);
		float ndh = max(0.0001, dot(NORMAL, h));
		float ndv = max(0.0001, dot(NORMAL, VIEW));
		float vdh = clamp(dot(h, VIEW), 0.0, 1.0);
		float r = clamp(ROUGHNESS, 0.18, 0.96);
		float a2 = r * r;
		a2 = a2 * a2;
		float denom = ndh * ndh * (a2 - 1.0) + 1.0;
		float d_ggx = a2 / max(0.0008, PI * denom * denom);
		vec3 f0 = mix(vec3(mix(0.062, 0.030, r)), ALBEDO, METALLIC);
		vec3 fres = f0 + (vec3(1.0) - f0) * pow(max(0.0001, 1.0 - vdh), 5.0);
		float vis = 0.25 / max(0.12, ndl * ndv + 0.18);
		SPECULAR_LIGHT += (LIGHT_COLOR / PI) * ATTENUATION * fres * min(d_ggx * vis, 2.2) * ndl;
	}
}
