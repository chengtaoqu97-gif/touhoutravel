shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_disabled;

#include "res://shaders/foliage_lighting.gdshaderinc"
#include "res://shaders/woodland_wind.gdshaderinc"

#include "res://shaders/hemisphere.gdshaderinc"
global uniform float genso_daylight;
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
		vec3 leaf_ink = mix(vec3(.57,.71,.75),vec3(1.35,1.35,1.16),leaves.rgb);
		pigment *= mix(leaf_ink,vec3(dot(leaf_ink,vec3(.26,.60,.14))),smoothstep(.27,.65,canopy_pigment));
	} else if (detail_level == 0) {
		float bend = sin(local_p.y * 19. + local_p.z * 23.) * .10;
		vec2 wood_uv = vec2(world_p.x * .8 + world_p.z * .56 + bend, local_p.y * 2.7);
		vec3 grain = texture(bark, wood_uv).rgb;
		if (!compact_profile) {
			vec2 cross_grain = vec2(world_p.z * .87 - world_p.x * .26 - bend, local_p.y * 2.5);
			grain = mix(grain, texture(bark, cross_grain).rgb, .35);
		}
		pigment = mix(pigment, grain, .65);
		float lichen = smoothstep(.19, .47, grain.g + grain.b * .57);
		float moss = (.70 + .25 * sin(dot(local_p, vec3(65., 37., 51.)))) * (1. - smoothstep(-.02, .17, local_p.y));
		pigment = mix(pigment, vec3(.232,.324,.196), moss * lichen * .54);
	}
	float ridge = smoothstep(1800.,3200.,-world_p.z)*smoothstep(1100.,3200.,-world_p.x);
	if (surface_type>.15) {
		float tips = smoothstep(.38,.96,local_p.y);
		pigment *= mix(vec3(.82,.91,.99),vec3(1.11,1.07,.93),tips);
		vec3 alpine = pigment*mix(vec3(.82,.93,1.03),vec3(1.12,1.08,.88),tips);
		pigment = mix(pigment,alpine,ridge);
	}
	ALBEDO = pigment;
	EMISSION=bounce_tint*pigment;
	ROUGHNESS = .96;
}

void light() {
	float side = dot(NORMAL, LIGHT);
	float leaves = step(.15,surface_type);
	float lit = mix(.1 + .78 * smoothstep(-.04, .57, side), woodland_diffuse(side), leaves);
	vec3 transmission = vec3(0.);
	if (detail_level == 0 && leaves > .5) {
		float rim = 1. - abs(dot(NORMAL, VIEW));
		transmission = woodland_transmission(side, dot(-LIGHT, VIEW), rim);
	}
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (vec3(lit) + transmission) / 3.141593;
}
