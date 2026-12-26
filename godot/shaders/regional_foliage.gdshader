shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_disabled;

#include "res://shaders/foliage_lighting.gdshaderinc"
#include "res://shaders/woodland_wind.gdshaderinc"

#include "res://shaders/hemisphere.gdshaderinc"
global uniform float genso_daylight;
global uniform float genso_visual_quality;
varying vec3 bounce_tint;
// Each of the three meshes has its own distance band. The transition for an
// individual tree is offset from its neighbours, using a stable world-space key.
uniform vec4 range_m = vec4(0., 0., 85., 100.);
uniform int detail_level = 0;
uniform bool compact_profile = false;
uniform sampler2D sprigs : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D bark : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 world_p;
varying vec3 local_p;
varying float surface_type;
varying flat float canopy_pigment;

#include "res://shaders/weather_light.gdshaderinc"
#include "res://shaders/ridge_light.gdshaderinc"
varying flat vec2 terrain_shadow;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float d = distance(base, CAMERA_POSITION_WORLD);
	float seed = fract(dot(base.xz, vec2(.03137, .05319)));
	float far_edge = mix(range_m.z, range_m.w, seed);
	float near_edge = mix(range_m.x, range_m.y, seed);
	float keep = step(near_edge, d) * (1.0 - step(far_edge, d));
	if (detail_level == 2) {
		keep = smoothstep(near_edge - 40., near_edge + 80., d)
			* (1.0 - smoothstep(far_edge - 350., far_edge, d));
	}
	surface_type = UV2.x;
	canopy_pigment = COLOR.a;
	local_p = VERTEX;
	world_p=(MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	cloud_penumbra=sky_occlusion(world_p);
	// Skip collapsed instances. The lowest tier keeps the ground trace,
	// but avoids the two extra lookups on each foliage vertex.
	terrain_shadow=vec2(0.);
	if (keep>0. && genso_visual_quality>.01) {
		terrain_shadow=ridge_visibility(base.xz);
	}
	if (surface_type > .15 && keep>0.) {
		vec3 dome=normalize(vec3(VERTEX.x,(VERTEX.y-.58)*1.22+.04,VERTEX.z)+vec3(.0001));
		vec3 sway=bough_motion(world_p,base,VERTEX.y,UV2.y,TIME,float(detail_level));
		VERTEX+=to_branch_space(MODEL_MATRIX,sway);
		world_p+=sway;
		NORMAL=normalize(NORMAL*.67+dome*.33+vec3(.16*sway.x,.17+.6*sway.y,.16*sway.z));
	}
	bounce_tint=hemisphere_fill(normalize(MODEL_NORMAL_MATRIX*NORMAL),world_p,genso_daylight,vec3(1.));
	VERTEX *= keep;
}

void fragment() {
	if (surface_type > .15 && -VERTEX.z < 15.) {
		float stipple = fract(dot(floor(FRAGCOORD.xy),vec2(.754877666,.569840296)));
		if (leaf_visibility(world_p,CAMERA_POSITION_WORLD) <= stipple) discard;
	}
	vec3 pigment = COLOR.rgb;
	if (surface_type > .15) {
		float tone = smoothstep(.10,.60,dot(pigment,vec3(.28,.62,.10)));
		if (canopy_pigment > .82) {
			pigment = mix(vec3(.278,.192,.158),vec3(.592,.391,.282),tone);
		} else if (canopy_pigment > .62) {
			pigment = mix(vec3(.264,.269,.187),vec3(.574,.579,.420),tone);
		} else if (canopy_pigment > .32) {
			pigment = mix(vec3(.179,.230,.212),vec3(.476,.536,.464),tone);
		}
	}
	if (surface_type > .75) {
		vec4 leaves = texture(sprigs, UV);
		if (leaves.a < (detail_level==2 ? .24 : .335)) { discard; }
		// Existing leaf paint also describes ridges and creases: no extra
		// texture or transparent pass. Keep the cool blue depth under leaves.
		float paper=dot(leaves.rgb,vec3(.29,.59,.12));
		vec3 leaf_ink=mix(vec3(.58,.70,.78),vec3(1.36,1.35,1.09),paper);
		leaf_ink+=vec3(.069,.054,.007)*smoothstep(.62,.86,paper);
		pigment*=mix(leaf_ink,vec3(dot(leaf_ink,vec3(.25,.59,.16))),smoothstep(.36,.74,canopy_pigment)*.8);
		pigment=woodland_leaf(pigment,paper,local_p.y,genso_daylight);
	} else if (detail_level == 0) {
		float bend = sin(local_p.y * 19. + local_p.z * 23.) * .049;
		vec2 wood_uv = UV + vec2(bend,local_p.y*.24);
		vec3 grain = texture(bark, wood_uv).rgb;
		if (genso_visual_quality>.57 && -VERTEX.z<(compact_profile ? 17. : 42.)) {
			vec2 cross_grain = vec2(world_p.z * .87 - world_p.x * .26 - bend, local_p.y * 2.5);
			grain = mix(grain, texture(bark, cross_grain).rgb, .35);
		}
		float fissure=dot(grain,vec3(.32,.56,.12));
		pigment = mix(pigment, grain, .72)*(.64+.71*smoothstep(.19,.61,fissure));
		if (genso_visual_quality>.40) {
			float lift=(1.-smoothstep(9.,29.,-VERTEX.z))*.024;
			NORMAL=bark_normal(NORMAL,VERTEX,fissure*lift);
		}
		float lichen = smoothstep(.19, .47, grain.g + grain.b * .57);
		float moss = (.70 + .25 * sin(dot(local_p, vec3(65., 37., 51.)))) * (1. - smoothstep(-.02, .17, local_p.y));
		pigment = mix(pigment, vec3(.23,.33,.15), moss * lichen * .77);
		pigment*=mix(vec3(.48,.57,.65),vec3(1.),smoothstep(-.01,.082,local_p.y));
	}
	float ridge = smoothstep(1800.,3200.,-world_p.z)*smoothstep(1100.,3200.,-world_p.x);
	if (surface_type>.15) {
		float tips=smoothstep(.38,.96,local_p.y);
		float rim=smoothstep(.18,.82,dot(local_p.xz,local_p.xz));
		float crown_depth=clamp(tips*.64+rim*.36,0.,1.);
		pigment*=mix(vec3(.71,.81,.86),vec3(1.14,1.08,.91),crown_depth);
		pigment+=vec3(.029,.031,.011)*tips*rim;
		vec3 alpine = pigment*mix(vec3(.82,.93,1.03),vec3(1.12,1.08,.88),tips);
		pigment = mix(pigment,alpine,ridge);
		// Cooler, denser lower canopy, with warm sun-facing tips.
		pigment*=mix(vec3(.76,.88,.90),vec3(.97,1.,.96),crown_depth);
	}
	ALBEDO = pigment;
	ALBEDO=sky_shade(ALBEDO,cloud_penumbra)*ridge_tint(terrain_shadow);
	EMISSION=bounce_tint*pigment*(1.-.36*terrain_shadow.y);
	ROUGHNESS = .96;
}

void light() {
	float side = dot(NORMAL, LIGHT);
	float leaves = step(.15,surface_type);
	float lit = mix(.1 + .78 * smoothstep(-.04, .57, side), woodland_diffuse(side), leaves);
	vec3 transmission = vec3(0.);
	if (detail_level<2 && leaves>.5 && side<.22) {
		// Bilateral leaf silhouettes remain bright even with polished
		// transmission disabled; use one smoothstep on compact profiles.
		float skyward=smoothstep(.06,.64,-side);
		transmission=vec3(.115,.125,.050)*skyward;
		if (detail_level==0 && genso_visual_quality>(compact_profile ? .92 : .42)) {
			float rim=1.-abs(dot(NORMAL,VIEW));
			transmission+=woodland_transmission(side,dot(-LIGHT,VIEW),rim)*.66;
		}
	}
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (vec3(lit) + transmission) / 3.141593;
}
