shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Diegetic 3D Touhou Danmaku Sight-Reading Shader (GLES 3.0 / WebGL 2 compatible).
// INSTANCE_CUSTOM:
//   x = mode (0 = astrolabe dodging plane, 1 = bullet crossing reticle, 2 = trajectory thread, 3 = landing/beam ring)
//   y = ttc_norm (0 = imminent impact, 1 = far lookahead) OR spin angle for plane
//   z = threat_level (0..1; >= 0.72 = direct collision threat) OR focus_weight for plane
//   w = opacity (0..1)
uniform float graze_pulse = 0.0;
varying flat vec4 guide;
varying flat vec3 tint;

void vertex() {
	guide = INSTANCE_CUSTOM;
	tint = COLOR.rgb;
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float r = length(q);
	float mode = guide.x;
	float t = TIME;
	vec3 col = tint;
	float a = 0.0;

	if (mode < 0.5) {
		// Mode 0: Translucent Touhou Astrolabe Dodging Plane centered on Marisa's waist.
		// Outer radius maps to 4.5 m in world space:
		//   1.00 m -> 0.222,  2.05 m (exact graze ring) -> 0.456,  3.60 m (near ring) -> 0.800
		float focus = clamp(guide.z, 0.0, 1.0);
		float ang = atan(q.y, q.x);
		float ring_inner = 1.0 - smoothstep(0.004, 0.015, abs(r - 0.222));
		float ring_graze = 1.0 - smoothstep(0.005, 0.018, abs(r - 0.456));
		float ring_near  = 1.0 - smoothstep(0.005, 0.020, abs(r - 0.800));
		float ring_outer = 1.0 - smoothstep(0.004, 0.016, abs(r - 0.960));

		// Counter-rotating 8-petal + 6-point Touhou spell circle filigree outside the graze ring
		float rot_ang = ang + guide.y * 0.45;
		float rev_ang = ang - guide.y * 0.34;
		float petals = abs(sin(rot_ang * 4.0));
		float oct_r = 0.628 + 0.048 * cos(rot_ang * 8.0);
		float hex_r = 0.715 + 0.036 * cos(rev_ang * 6.0);
		float filigree = (1.0 - smoothstep(0.005, 0.017, abs(r - oct_r))) * (0.35 + 0.65 * focus);
		float filigree2 = (1.0 - smoothstep(0.004, 0.015, abs(r - hex_r))) * (0.18 + 0.56 * focus);

		// 12 shimmering star-node pearls spaced around the near-ring (3.60 m)
		float node_wave = pow(max(0.0, cos((ang + guide.y * 0.24) * 6.0)), 22.0)
			+ pow(max(0.0, sin((ang + guide.y * 0.24) * 6.0)), 22.0);
		float star_nodes = node_wave * (1.0 - smoothstep(0.008, 0.038, abs(r - 0.800))) * (0.35 + 0.65 * focus);

		// Cardinal crosshair ticks (horizontal & vertical dodge ruler)
		float axis_x = (1.0 - smoothstep(0.004, 0.013, abs(q.y))) * smoothstep(0.14, 0.22, abs(q.x)) * (1.0 - smoothstep(0.82, 0.97, abs(q.x)));
		float axis_y = (1.0 - smoothstep(0.004, 0.013, abs(q.x))) * smoothstep(0.14, 0.22, abs(q.y)) * (1.0 - smoothstep(0.82, 0.97, abs(q.y)));
		float ticks = max(axis_x, axis_y) * (0.28 + 0.42 * focus);

		// Delicate rotating ticks around graze ring
		float dial = step(0.85, abs(cos((ang - guide.y * 0.7) * 12.0))) * (1.0 - smoothstep(0.008, 0.028, abs(r - 0.456)));

		// Expanding golden-cyan starlight ripple whenever Marisa grazes a bullet!
		float gp = clamp(graze_pulse, 0.0, 1.0);
		float gr_r = mix(0.456, 0.960, 1.0 - gp);
		float graze_wave = (1.0 - smoothstep(0.006, 0.044, abs(r - gr_r))) * gp;

		// Ultra-soft translucent disc wash inside graze/near area for spatial plane grounding
		float wash = (1.0 - smoothstep(0.12, 0.96, r)) * mix(0.032, 0.088, focus);

		vec3 gold = vec3(1.0, 0.90, 0.54);
		vec3 cyan = vec3(0.52, 0.94, 1.0);
		vec3 lilac = vec3(0.80, 0.72, 1.0);
		vec3 ring_col = mix(cyan, gold, 0.42 + 0.38 * focus);

		float line_alpha = ring_inner * 0.38
			+ ring_graze * (0.60 + 0.34 * focus)
			+ ring_near * (0.30 + 0.28 * focus)
			+ ring_outer * (0.18 + 0.22 * focus)
			+ filigree * 0.34
			+ filigree2 * 0.24
			+ star_nodes * 0.78
			+ ticks * 0.35
			+ dial * (0.34 + 0.32 * focus)
			+ graze_wave * 0.85
			+ wash;
		col = mix(tint, ring_col, clamp(ring_graze + dial * 0.6 + filigree * 0.5, 0.0, 1.0));
		col = mix(col, lilac, clamp(filigree2 * 0.65, 0.0, 1.0));
		col = mix(col, vec3(1.45, 1.38, 1.12), clamp(star_nodes * 0.85 + graze_wave * 0.90, 0.0, 1.0));
		col += vec3(0.28, 0.24, 0.16) * (ring_graze * focus + petals * filigree * 0.32);
		a = clamp(line_alpha, 0.0, 1.0) * guide.w;
	} else if (mode < 1.5) {
		// Mode 1: Bullet Interception Reticle on Dodging Plane.
		// Quad spans 2.65 * bullet_impact_radius so the contracting timing halo fits cleanly inside r <= 1.0.
		float ttc_norm = clamp(guide.y, 0.0, 1.0);
		float threat = clamp(guide.z, 0.0, 1.0);
		float direct = smoothstep(0.70, 0.85, threat);

		// Exact impact radius sits at r = 0.38 in UV space.
		float target_r = 0.38;
		float timing_r = mix(target_r, 0.94, pow(ttc_norm, 0.82));

		// Crisp dark ink backing halo so reticles pop cleanly against bright clouds/lake AND dark forest!
		float core_ring = 1.0 - smoothstep(0.030, 0.072, abs(r - target_r));
		float core_dark = (1.0 - smoothstep(0.072, 0.138, abs(r - target_r))) * (1.0 - core_ring);
		float timing_ring = 1.0 - smoothstep(0.022, 0.058, abs(r - timing_r));
		float center_dot = 1.0 - smoothstep(0.085, 0.165, r);
		float inner_fill = (1.0 - smoothstep(target_r - 0.04, target_r + 0.02, r)) * (0.14 + 0.24 * direct * (1.0 - ttc_norm));

		// 4 orbiting starlight beads riding the contracting timing halo inward to the crossing beat
		float bead_ang = atan(q.y, q.x) + t * 3.8 + ttc_norm * 4.4;
		float timing_beads = (pow(max(0.0, cos(bead_ang * 2.0)), 18.0) + pow(max(0.0, sin(bead_ang * 2.0)), 18.0))
			* (1.0 - smoothstep(0.018, 0.085, abs(r - timing_r))) * (0.55 + 0.45 * (1.0 - ttc_norm));

		// Crisp crossing beat sparkle right as the bullet reaches Marisa's dodging plane (ttc_norm -> 0)
		float arrival_spark = (1.0 - smoothstep(0.0, 0.18, ttc_norm))
			* (1.0 - smoothstep(0.02, 0.10, abs(r - target_r))) * 0.72;

		// Urgent counter-rotating Touhou double-diamond spell-lock crosshair on direct collision course!
		float rot = t * 4.5 + ttc_norm * 3.14159;
		vec2 qr = mat2(vec2(cos(rot), sin(rot)), vec2(-sin(rot), cos(rot))) * q;
		float diamond_d = abs(qr.x) + abs(qr.y);
		float diamond = (1.0 - smoothstep(0.028, 0.076, abs(diamond_d - mix(0.46, 0.78, ttc_norm)))) * direct;
		float rot2 = -t * 3.2 - ttc_norm * 2.1;
		vec2 qr2 = mat2(vec2(cos(rot2), sin(rot2)), vec2(-sin(rot2), cos(rot2))) * q;
		float diamond2_d = abs(qr2.x) + abs(qr2.y);
		float diamond2 = (1.0 - smoothstep(0.024, 0.064, abs(diamond2_d - mix(0.38, 0.62, ttc_norm)))) * direct * 0.72;
		float cross_arms = max(
			(1.0 - smoothstep(0.020, 0.052, abs(qr.x))) * smoothstep(0.22, 0.34, abs(qr.y)) * (1.0 - smoothstep(0.68, 0.86, abs(qr.y))),
			(1.0 - smoothstep(0.020, 0.052, abs(qr.y))) * smoothstep(0.22, 0.34, abs(qr.x)) * (1.0 - smoothstep(0.68, 0.86, abs(qr.x)))
		) * direct;

		vec3 alert_col = mix(vec3(1.0, 0.22, 0.32), vec3(1.0, 0.90, 0.42), 0.38 + 0.32 * sin(t * 16.0));
		vec3 base_col = mix(tint, alert_col, direct * 0.78);
		vec3 bright_col = mix(base_col, vec3(1.55, 1.50, 1.42), clamp(center_dot * 0.85 + core_ring * 0.45 + timing_beads * 0.85 + arrival_spark * 0.80, 0.0, 1.0));

		float ink_mix = core_dark * 0.74;
		col = mix(bright_col, vec3(0.04, 0.05, 0.11), ink_mix);

		float body_a = max(core_ring * (0.74 + 0.26 * (1.0 - ttc_norm)), timing_ring * (0.50 + 0.44 * (1.0 - ttc_norm)));
		body_a = max(body_a, timing_beads * 0.92);
		body_a = max(body_a, arrival_spark);
		body_a = max(body_a, center_dot * (0.70 + 0.30 * direct));
		body_a = max(body_a, max(max(diamond * 0.90, diamond2 * 0.76), cross_arms * 0.78));
		body_a = max(body_a, max(inner_fill, core_dark * 0.48));
		a = body_a * guide.w;
	} else if (mode < 2.5) {
		// Mode 2: Double-layered Luminous Starlight Sightline / Overhead Drop Ribbon.
		// QuadMesh +Y points toward impact point on dodging plane (UV.y = 0), -Y is bullet origin (UV.y = 1).
		float prog = 1.0 - UV.y;
		float ttc_norm = clamp(guide.y, 0.0, 1.0);
		float threat = clamp(guide.z, 0.0, 1.0);
		float w = abs(q.x);
		float core_line = 1.0 - smoothstep(0.07, 0.30, w);
		float mid_ribbon = 1.0 - smoothstep(0.18, 0.62, w);
		float soft_glow = 1.0 - smoothstep(0.28, 1.0, w);
		// Animated starlight beads streaming from bullet (prog=0) toward impact reticle (prog=1)
		float flow = fract(prog * 7.5 - t * 4.4);
		float dash = 0.46 + 0.54 * smoothstep(0.12, 0.42, flow) * (1.0 - smoothstep(0.72, 0.96, flow));
		float bead = exp(-pow((flow - 0.55) * 6.5, 2.0)) * (1.0 - smoothstep(0.05, 0.48, w));
		// Impact-knot glow right where the thread anchors to the dodging plane
		float knot = smoothstep(0.80, 0.96, prog) * (1.0 - smoothstep(0.96, 1.0, prog)) * (1.0 - smoothstep(0.08, 0.72, w));
		// Taper gently near ends; intensify near impact end (prog -> 1.0)
		float ends = smoothstep(0.0, 0.08, prog) * (1.0 - smoothstep(0.94, 1.0, prog));
		float impact_boost = mix(0.45, 1.0, smoothstep(0.12, 0.92, prog));
		vec3 alert_col = mix(tint, vec3(1.0, 0.28, 0.38), smoothstep(0.65, 0.90, threat) * 0.68);
		vec3 ribbon_col = mix(alert_col, vec3(1.0, 0.92, 0.64), clamp(mid_ribbon * 0.35 + knot * 0.55, 0.0, 1.0));
		col = mix(ribbon_col, vec3(1.60, 1.54, 1.44), clamp(core_line * 0.70 + bead * 0.85 + knot * 0.75, 0.0, 1.0));
		float body = (core_line * 0.78 + mid_ribbon * 0.28 + soft_glow * 0.20) * dash + bead * 0.58 + knot * 0.65;
		a = body * ends * impact_boost * (0.65 + 0.35 * (1.0 - ttc_norm)) * guide.w;
	} else {
		// Mode 3: Rotating Double-Ring Touhou Beam / Hazard Warning Sigil on Dodging Plane.
		float hot = clamp(guide.y, 0.0, 1.0);
		float ang = atan(q.y, q.x);
		float ring = 1.0 - smoothstep(0.028, 0.085, abs(r - 0.86));
		float inner_ring = (1.0 - smoothstep(0.020, 0.062, abs(r - 0.62))) * step(0.15, sin((ang - t * 3.2) * 6.0));
		float chevrons = pow(max(0.0, cos((ang + t * 2.6) * 3.0)), 12.0)
			* (1.0 - smoothstep(0.04, 0.16, abs(r - 0.74)));
		float fill = (1.0 - smoothstep(0.0, 0.86, r)) * mix(0.14, 0.34, hot);
		float pulse = 0.78 + 0.22 * sin(t * 18.0);
		vec3 warn_col = mix(tint, vec3(1.0, 0.88, 0.48), hot * 0.35 + chevrons * 0.45);
		col = mix(warn_col, vec3(1.62, 1.56, 1.48), clamp(ring * 0.68 + chevrons * 0.55, 0.0, 1.0));
		a = (ring * 0.94 + inner_ring * 0.58 + chevrons * 0.72 + fill) * pulse * guide.w;
	}

	if (a < 0.004) { discard; }
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
