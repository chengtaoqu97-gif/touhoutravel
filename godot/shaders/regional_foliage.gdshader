shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, ambient_light_disabled;

#include "res://shaders/foliage_lighting.gdshaderinc"
#include "res://shaders/woodland_wind.gdshaderinc"
#include "res://shaders/hemisphere.gdshaderinc"
#include "res://shaders/pbr_common.gdshaderinc"
global uniform float genso_daylight;
global uniform float genso_visual_quality;
varying vec3 bounce_tint;
// Each of the three meshes has its own distance band. The transition for an
// individual tree is offset from its neighbours, using a stable world-space key.
uniform vec4 range_m = vec4(0., 0., 85., 100.);
uniform int detail_level = 0;
uniform bool compact_profile = false;
uniform sampler2D sprigs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world_p;
varying vec3 local_p;
varying float surface_type;
varying flat float canopy_pigment;

#include "res://shaders/weather_light.gdshaderinc"
#include "res://shaders/ridge_light.gdshaderinc"
#include "res://shaders/canopy_raytrace.gdshaderinc"
varying flat vec2 terrain_shadow;
varying flat float root_ao;
global uniform vec3 genso_sun_direction;
varying float crown_light;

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
	// but avoids the extra lookups on each foliage vertex.
	terrain_shadow=vec2(0.);
	root_ao = 1.0;
	crown_light=1.;
	if (keep>0. && genso_visual_quality>.01) {
		terrain_shadow=ridge_visibility(base.xz);
		if (detail_level < 2) {
			root_ao = canopy_gi_local(base.xz).y;
			if (detail_level==0 && genso_visual_quality>.42) {
				vec3 receiver=vec3(world_p.x,world_p.y-base.y,world_p.z);
				crown_light=mix(1.,crown_transmission(receiver,genso_sun_direction),1.-smoothstep(47.,94.,d));
			}
		}
	}
	if (surface_type > .15 && keep>0.) {
		vec3 dome=normalize(vec3(VERTEX.x,(VERTEX.y-.58)*1.22+.04,VERTEX.z)+vec3(.0001));
		vec3 sway=bough_motion(world_p,base,VERTEX.y,UV2.y,TIME,float(detail_level));
		VERTEX+=to_branch_space(MODEL_MATRIX,sway);
		world_p+=sway;
		NORMAL=normalize(NORMAL*.62+dome*.38+vec3(.16*sway.x,.17+.6*sway.y,.16*sway.z));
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
		float tone = smoothstep(.10,.64,dot(pigment,vec3(.28,.62,.10)));
		if (canopy_pigment > .82) {
			pigment = mix(vec3(.265,.178,.138),vec3(.565,.365,.248),tone);
		} else if (canopy_pigment > .62) {
			pigment = mix(vec3(.215,.258,.152),vec3(.485,.512,.315),tone);
		} else if (canopy_pigment > .32) {
			pigment = mix(vec3(.135,.215,.162),vec3(.365,.465,.325),tone);
		} else {
			// Natural rich woodland Japanese oak/zelkova green (avoids cartoon lime washout).
			pigment = mix(vec3(.128,.225,.124),vec3(.345,.462,.232),tone);
		}
	}
	ALPHA = 1.0;
	ALPHA_SCISSOR_THRESHOLD = detail_level == 2 ? .24 : .34;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	if (surface_type > .75) {
		vec4 leaves = texture(sprigs, UV);
		ALPHA = leaves.a;
		float paper = dot(leaves.rgb, vec3(.29,.59,.12));
		vec3 leaf_ink = mix(vec3(.56,.66,.64), vec3(1.26,1.25,1.06), paper);
		leaf_ink += vec3(.055,.046,.010) * smoothstep(.62,.88,paper);
		pigment *= mix(leaf_ink, vec3(dot(leaf_ink, vec3(.25,.59,.16))), smoothstep(.36,.74,canopy_pigment)*.75);
		pigment = woodland_leaf(pigment, paper, local_p.y, genso_daylight);
		if (detail_level == 0 && genso_visual_quality > 0.45 && -VERTEX.z < 36.0) {
			NORMAL = bark_normal(NORMAL, VERTEX, paper * 0.012 * (1.0 - smoothstep(14.0, 36.0, -VERTEX.z)));
		}
	} else if (detail_level == 0) {
		float bend = sin(local_p.y * 19. + local_p.z * 23.) * .038;
		vec2 wood_uv = UV + vec2(bend, local_p.y * .26);
		vec3 grain = texture(bark, wood_uv).rgb;
		if (genso_visual_quality > .57 && -VERTEX.z < (compact_profile ? 22. : 44.)) {
			vec2 cross_grain = vec2(world_p.z * .87 - world_p.x * .26 - bend, local_p.y * 2.4);
			grain = mix(grain, texture(bark, cross_grain).rgb, .32);
		}
		float fissure = dot(grain, vec3(.32,.56,.12));
		pigment = mix(pigment * 0.72, grain, .80) * (.58 + .82 * smoothstep(.14,.64,fissure));
		if (genso_visual_quality > .36) {
			float lift = (1. - smoothstep(10., 36., -VERTEX.z)) * .044;
			NORMAL = bark_normal(NORMAL, VERTEX, fissure * lift);
		}
		float lichen = smoothstep(.19, .47, grain.g + grain.b * .57);
		float moss = (.70 + .25 * sin(dot(local_p, vec3(65., 37., 51.)))) * (1. - smoothstep(-.02, .19, local_p.y));
		pigment = mix(pigment, vec3(.19,.31,.13), moss * lichen * .80);
		pigment *= mix(vec3(.36,.44,.48), vec3(1.), smoothstep(-.01,.11,local_p.y));
		pigment *= mix(0.46, 1.0, root_ao);
	}
	float ridge = smoothstep(1800.,3200.,-world_p.z)*smoothstep(1100.,3200.,-world_p.x);
	float crown_ao = 1.0;
	if (surface_type>.15) {
		float tips = smoothstep(.34,.94,local_p.y);
		float rim = smoothstep(.18,.82,dot(local_p.xz,local_p.xz));
		float crown_depth = clamp(tips*.62+rim*.38,0.,1.);
		crown_ao = mix(.52,1.,crown_depth);
		pigment *= mix(vec3(.56,.68,.68), vec3(1.06,1.04,.90), crown_depth);
		pigment += vec3(.026,.028,.010) * tips * rim;
		vec3 alpine = pigment * mix(vec3(.78,.90,.98), vec3(1.10,1.06,.88), tips);
		pigment = mix(pigment, alpine, ridge);
		pigment *= mix(vec3(.66,.78,.80), vec3(1.0,1.01,.96), crown_depth);
	}
	ALBEDO = pigment;
	ALBEDO = sky_shade(ALBEDO,cloud_penumbra)*ridge_tint(terrain_shadow)*mix(1.,crown_light,.83*genso_daylight);
	ROUGHNESS = pbr_spec_aa(NORMAL, (surface_type > .75) ? .42 : .86);
	METALLIC = 0.0;
	vec3 wn_f = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 wv_f = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
	vec3 ibl_f = (detail_level < 2) ? pbr_ibl_specular(wn_f, wv_f, genso_sun_direction, ALBEDO, ROUGHNESS, 0.0, 0.04, genso_daylight, 0.0, root_ao * crown_ao) * 0.72 : vec3(0.0);
	EMISSION = bounce_tint*pigment*(1.-.36*terrain_shadow.y)*mix(.54,.92,root_ao)*crown_ao + ibl_f;
}

void light() {
	float side = dot(NORMAL, LIGHT);
	float leaves = step(.15, surface_type);
	float trunk_diff = 0.08 + 0.92 * clamp((side + 0.14) / 1.14, 0.0, 1.0);
	float lit = mix(trunk_diff, woodland_diffuse(side), leaves);
	vec3 transmission = vec3(0.);
	if (detail_level < 2 && leaves > .5) {
		float skyward = smoothstep(.04, .68, -side);
		transmission = vec3(.115, .132, .048) * skyward;
		if (detail_level == 0 && genso_visual_quality > (compact_profile ? .45 : .36)) {
			float rim = 1. - abs(dot(NORMAL, VIEW));
			transmission += woodland_transmission(side, dot(-LIGHT, VIEW), rim) * .80;
		}
	}
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (vec3(lit) + transmission) / 3.141593;
	// Unified Cook-Torrance GGX waxy leaf-cuticle & damp bark microfacet specular.
	if (detail_level < 2 && side > 0.02 && genso_visual_quality > 0.36) {
		vec3 diff_unused;
		vec3 spec_brdf;
		pbr_direct_brdf(NORMAL, VIEW, LIGHT, ALBEDO, ROUGHNESS, 0.0, mix(0.032, 0.048, leaves), diff_unused, spec_brdf);
		SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * spec_brdf * mix(0.38, 0.85, leaves);
	}
}
