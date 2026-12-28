shader_type spatial;
render_mode cull_disabled, diffuse_toon, ambient_light_disabled;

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
		vec3 leaf_ink=mix(vec3(.52,.69,.79),vec3(1.40,1.38,1.08),paper);
		leaf_ink+=vec3(.078,.060,.008)*smoothstep(.60,.86,paper);
		pigment*=mix(leaf_ink,vec3(dot(leaf_ink,vec3(.25,.59,.16))),smoothstep(.36,.74,canopy_pigment)*.8);
		pigment=woodland_leaf(pigment,paper,local_p.y,genso_daylight);
	} else if (detail_level == 0) {
		float bend = sin(local_p.y * 19. + local_p.z * 23.) * .049;
		vec2 wood_uv = UV + vec2(bend,local_p.y*.24);
		vec3 grain = texture(bark, wood_uv).rgb;
		if (genso_visual_quality>.57 && -VERTEX.z<(compact_profile ? 22. : 42.)) {
			vec2 cross_grain = vec2(world_p.z * .87 - world_p.x * .26 - bend, local_p.y * 2.5);
			grain = mix(grain, texture(bark, cross_grain).rgb, .35);
		}
		float fissure=dot(grain,vec3(.32,.56,.12));
		pigment = mix(pigment, grain, .72)*(.62+.74*smoothstep(.19,.61,fissure));
		if (genso_visual_quality>.40) {
			float lift=(1.-smoothstep(9.,32.,-VERTEX.z))*.026;
			NORMAL=bark_normal(NORMAL,VERTEX,fissure*lift);
		}
		float lichen = smoothstep(.19, .47, grain.g + grain.b * .57);
		float moss = (.70 + .25 * sin(dot(local_p, vec3(65., 37., 51.)))) * (1. - smoothstep(-.02, .17, local_p.y));
		pigment = mix(pigment, vec3(.21,.34,.14), moss * lichen * .77);
		pigment *= mix(vec3(.38,.49,.60), vec3(1.), smoothstep(-.01,.095,local_p.y));
		pigment *= mix(0.46, 1.0, root_ao);
	}
	float ridge = smoothstep(1800.,3200.,-world_p.z)*smoothstep(1100.,3200.,-world_p.x);
	float crown_ao = 1.0;
	if (surface_type>.15) {
		float tips=smoothstep(.36,.95,local_p.y);
		float rim=smoothstep(.18,.82,dot(local_p.xz,local_p.xz));
		float crown_depth=clamp(tips*.64+rim*.36,0.,1.);
		crown_ao = mix(.60,1.,crown_depth);
		pigment*=mix(vec3(.52,.72,.84),vec3(1.08,1.044,.89),crown_depth);
		pigment+=vec3(.036,.038,.012)*tips*rim;
		vec3 alpine = pigment*mix(vec3(.78,.92,1.04),vec3(1.14,1.09,.86),tips);
		pigment = mix(pigment,alpine,ridge);
		// Deep cool Prussian-teal lower canopy, warm golden sun-facing tips.
		pigment*=mix(vec3(.62,.80,.90),vec3(1.0,1.01,.95),crown_depth);
	}
	ALBEDO = pigment;
	ALBEDO=sky_shade(ALBEDO,cloud_penumbra)*ridge_tint(terrain_shadow)*mix(1.,crown_light,.83*genso_daylight);
	EMISSION=bounce_tint*pigment*(1.-.36*terrain_shadow.y)*mix(.56,.94,root_ao)*crown_ao;
	ROUGHNESS = (surface_type > .75) ? .48 : .86;
}

void light() {
	float side = dot(NORMAL, LIGHT);
	float leaves = step(.15,surface_type);
	float lit = mix(.1 + .78 * smoothstep(-.04, .57, side), woodland_diffuse(side), leaves);
	vec3 transmission = vec3(0.);
	if (detail_level<2 && leaves>.5) {
		// Bilateral leaf silhouettes remain luminous on both Android High and Desktop.
		float skyward=smoothstep(.04,.66,-side);
		transmission=vec3(.135,.142,.054)*skyward;
		if (detail_level==0 && genso_visual_quality>(compact_profile ? .45 : .38)) {
			float rim=1.-abs(dot(NORMAL,VIEW));
			transmission+=woodland_transmission(side,dot(-LIGHT,VIEW),rim)*.82;
		}
	}
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (vec3(lit) + transmission) / 3.141593;
	// Endfield waxy leaf-cuticle GGX sky/sun specular highlight.
	if (leaves > .5 && detail_level < 2 && side > 0.02 && genso_visual_quality > 0.42) {
		vec3 h = normalize(VIEW + LIGHT);
		float ndh = max(0.0, dot(NORMAL, h));
		float spec = pow(ndh, 22.0) * side * 0.22;
		float f = 0.04 + 0.26 * pow(1.0 - max(0.0, dot(h, VIEW)), 4.0);
		SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * vec3(1.0, 0.96, 0.80) * (spec * f * 2.4);
	}
}
