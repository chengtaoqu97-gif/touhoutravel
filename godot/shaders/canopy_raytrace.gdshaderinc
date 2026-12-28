// Cone-traced canopy/structure soft shadows, komorebi leaf-cluster dappling,
// RTAO & chlorophyll multi-bounce GI baked by tools/bake_light.py into
// canopy_probes.png (2048x2048 RGBA linear, 3.51x2.44 m texels).
//   R: height_above_ground (0..32 m)
//   G: sky_ao (24-azimuth ray-traced hemisphere visibility, 0.18..1.0)
//   B: material_tag (0.0=open, 0.25=solid masonry/rock, 0.85=leafy canopy)
//   A: sdf_dist (Euclidean metres to blocker height > 1.1 m, 0..96 m)
uniform sampler2D canopy_probes : filter_linear_mipmap, repeat_disable;

vec2 canopy_probe_uv(vec2 xz) {
	return (xz - vec2(-4600.0, -2900.0)) / vec2(7200.0, 5000.0);
}

vec4 canopy_gi_local(vec2 xz) {
	vec2 uv = canopy_probe_uv(xz);
	vec2 border = min(uv, 1.0 - uv);
	float inside = smoothstep(0.0, 0.015, min(border.x, border.y));
	if (inside <= 0.001) {
		return vec4(0.0, 1.0, 0.0, 96.0);
	}
	vec4 s = textureLod(canopy_probes, clamp(uv, vec2(0.00025), vec2(0.99975)), 0.0);
	vec4 val = vec4(s.r * 32.0, s.g, s.b, s.a * 96.0);
	return mix(vec4(0.0, 1.0, 0.0, 96.0), val, inside);
}

// Visibility for a raised receiver (tree, shaft or nearby branch).
// The two samples follow the light axis at the foot and outer crown.
// Ambient sky visibility remains independent of the time of day.
float crown_transmission(vec3 receiver, vec3 sun) {
	if(sun.y<=.024) return 1.;
	float shade=0.;
	for(int i=0;i<2;i++){
		float t=i==0 ? 4.6 : 12.8;
		vec4 obstruction=canopy_gi_local(receiver.xz+t*sun.xz);
		float dz=obstruction.x-receiver.y-sun.y*t;
		float cut=smoothstep(-1.4,2.3,dz)*smoothstep(1.3,4.3,obstruction.x);
		shade=max(shade,cut*mix(.63,.40,smoothstep(.29,.71,obstruction.z)));
	}
	return 1.-shade*smoothstep(.024,.18,sun.y);
}

// Return sky visibility and the fraction of the blocked light returned by
// foliage. Probe both sides across the light direction at street or forest scale.
vec2 lateral_return(vec2 p,vec3 key) {
	vec2 side=normalize(vec2(-key.z,key.x)+vec2(.0002,.0003));
	vec4 a=canopy_gi_local(p+side*5.45+key.xz*1.64);
	vec4 b=canopy_gi_local(p-side*5.45+key.xz*1.64);
	vec2 blocked=smoothstep(vec2(1.),vec2(8.),vec2(a.x,b.x));
	vec2 sky=vec2(a.y,b.y);
	float foliage=dot(blocked*sky,smoothstep(vec2(.35),vec2(.81),vec2(a.z,b.z)))*.5;
	return vec2(dot(sky,vec2(.5)),foliage);
}

// Returns vec3(shadow_transmittance, chlorophyll_scatter, sky_ao).
// Zero screen-space artifacts, works identically on Android GLES 3.0, WebGL 2 & Desktop.
vec3 trace_canopy_ray(vec2 xz, vec3 key_dir, float quality, float leaf_dapple) {
	vec4 g0 = canopy_gi_local(xz);
	float sky_ao = g0.y;
	if (key_dir.y <= 0.025) {
		return vec3(1.0, 0.0, sky_ao);
	}
	vec2 horiz = key_dir.xz;
	float hlen = max(0.06, length(horiz));
	vec2 ray_xz = horiz / hlen;
	float tan_e = key_dir.y / hlen;

	bool g0_leaf = g0.z > 0.42;
	float overhead = smoothstep(1.8, 9.2, g0.x) * (g0_leaf ? 0.56 : 0.72);
	float max_hit = overhead;
	float blocker_distance = 0.;
	float chloro = g0_leaf ? smoothstep(1.6, 8.0, g0.x) * 0.52 : 0.0;

	int steps = (quality > 0.75) ? 8 : ((quality > 0.45) ? 6 : 4);
	float t = 1.05;
	for (int i = 0; i < 8; i++) {
		if (i >= steps) { break; }
		vec2 q = xz + ray_xz * t;
		vec4 p = canopy_gi_local(q);
		float ray_h = t * tan_e + 0.48;
		bool is_leaf = p.z > 0.42;
		bool is_solid = p.z > 0.12 && !is_leaf;
		float cone = is_solid ? (0.32 + t * 0.030) : (0.55 + t * 0.062);
		float hit = smoothstep(-cone, cone * 0.65, p.x - ray_h) * smoothstep(0.65, 2.0, p.x);
		if (hit > 0.001) {
			if (is_leaf) {
				// Sun-locked komorebi leaf-cluster dappling at the canopy intersection point.
				float cluster = 0.5
					+ 0.30 * sin(q.x * 0.85 + q.y * 0.62) * cos(q.x * 0.58 - q.y * 0.91)
					+ 0.20 * sin(q.x * 1.95 - q.y * 1.73);
				float fleck = smoothstep(0.24, 0.76, mix(cluster, leaf_dapple, 0.45));
				hit *= mix(0.42, 1.0, fleck);
				chloro = max(chloro, hit);
			}
			if(hit>max_hit) blocker_distance=t;
			max_hit = max(max_hit, hit);
		}
		t += max(1.65 + t * 0.135, (p.w - 1.35) * 0.56);
		if (t > 135.0 || max_hit > 0.96) { break; }
	}
	// Only penumbrae need the second footprint across the central ray.
	if(quality>.75 && blocker_distance>0. && max_hit>.08 && max_hit<.95){
		vec2 q=xz+ray_xz*blocker_distance;
		vec2 offset=vec2(-ray_xz.y,ray_xz.x)*(.68+.044*blocker_distance);
		float beam=blocker_distance*tan_e+.48;
		vec2 span=vec2(canopy_gi_local(q+offset).x,canopy_gi_local(q-offset).x);
		vec2 side_hits=smoothstep(vec2(beam-.58),vec2(beam+.68),span);
		max_hit=mix(max_hit,dot(side_hits,vec2(.5)),.23*(1.-chloro*.42));
	}
	return vec3(1.0-.88*clamp(max_hit,0.,1.),clamp(chloro,0.,1.),sky_ao);
}
