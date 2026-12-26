shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, fog_disabled;

#include "res://shaders/water_optics.gdshaderinc"
#include "res://shaders/combat/spark_field.gdshaderinc"

uniform sampler2D scene_color : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform float distortion : hint_range(0.0, 2.0) = 0.88;

varying vec3 surface_world;

void vertex() {
	surface_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	near_mesh=main_water && MODEL_MATRIX[3].y>.25 ? 1. : 0.;
	gravity_wave=vec3(0.);
	if (near_mesh>.5) {
		vec2 edge=abs(surface_world.xz-wave_patch.xy);
		float flatten_waves=1.-smoothstep(29.,47.,max(edge.x,edge.y));
		gravity_wave=wind_wave(surface_world.xz,water_baked_depth(surface_world.xz),flatten_waves*wave_patch.z);
		VERTEX.y += gravity_wave.z-surface_world.y;
		surface_world.y=gravity_wave.z;
	}
}

vec3 reconstructed_world(vec2 uv, float depth, mat4 inv_projection, mat4 inv_view) {
	// Godot Compatibility/WebGL has an OpenGL NDC depth interval of [-1,+1].
	vec4 view = inv_projection * vec4(vec3(uv, depth) * 2.0 - 1.0, 1.0);
	return (inv_view * vec4(view.xyz / max(view.w, .000001), 1.0)).xyz;
}

void fragment() {
	vec2 p = surface_world.xz;
	vec2 zone=abs(p-wave_patch.xy);
	if (main_water && near_mesh<.5 && wave_patch.z>0. && max(zone.x,zone.y)<47.993) { discard; }
	if (near_mesh>.5 && wave_patch.z<=0.) { discard; }
	vec3 to_eye = CAMERA_POSITION_WORLD - surface_world;
	vec3 eye = normalize(to_eye);
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float terrain_depth = max(0.,water_baked_depth(p)+gravity_wave.z);
	vec3 wake = water_flight_wake(p, footprint, terrain_depth);
	wake += swim_ripples(p,footprint);
	vec4 spell = spark_water_wave(surface_world, footprint, terrain_depth);
	vec2 slope = water_slope(p, footprint) + gravity_wave.xy + wake.xy + spell.xy;
	vec3 normal = normalize(vec3(-slope.x, 1.0, -slope.y));
	if (sea_state.w>.5 && main_water) {
		ALBEDO=water_ceiling(eye,normal,length(to_eye));
	} else {
		vec3 ray = reflect(-eye, normal);
		float open_sky;
		vec3 reflection = water_reflection(surface_world,eye,ray,open_sky);

		float sampled_depth = texture(scene_depth, SCREEN_UV).r;
		vec3 bottom = reconstructed_world(SCREEN_UV, sampled_depth, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX);
		float geometry_depth = surface_world.y - bottom.y;
		// A far sky texel contains clear depth, not a bottom surface. Preserve
		// optical depth of river/pond edges even at steep angles and long views.
		float depth = sampled_depth > .000001 && geometry_depth >= -.045
			? clamp(geometry_depth, .0,32.0) : terrain_depth;
		vec3 refracted_ray = refract(-eye, normal, WATER_ETA);
		vec2 bed_uv=SCREEN_UV;
		// Probe the shifted depth only where a bottom can actually be seen.
		// Water in the opaque blue basin does not pay for a second depth read.
		float visible=1.-smoothstep(4.8,9.0,depth);
		if (sampled_depth>.000001 && geometry_depth>.035 && visible>.001 && footprint<2.5) {
			vec3 flat_refraction=refract(-eye,vec3(0.,1.,0.),WATER_ETA);
			vec2 refraction_offset=(refracted_ray.xz/max(.38,-refracted_ray.y)
				-flat_refraction.xz/max(.38,-flat_refraction.y))*min(depth,2.9)*distortion;
			vec3 shifted_bottom=bottom+vec3(refraction_offset.x,0.,refraction_offset.y);
			vec4 refracted_clip=PROJECTION_MATRIX*(VIEW_MATRIX*vec4(shifted_bottom,1.));
			vec2 uv=clamp(refracted_clip.xy/max(refracted_clip.w,.001)*.5+.5,vec2(.001),vec2(.999));
			float candidate_depth=texture(scene_depth,uv).r;
			vec3 candidate=reconstructed_world(uv,candidate_depth,INV_PROJECTION_MATRIX,INV_VIEW_MATRIX);
			float candidate_thickness=surface_world.y-candidate.y;
			// Discontinuous depth (dry banks/reeds) keeps the original ray.
			float submerged=smoothstep(.025,.15,candidate_thickness)*step(.000001,candidate_depth);
			float agreement=1.-smoothstep(.29,1.35,abs(candidate_thickness-depth));
			bed_uv=mix(SCREEN_UV,uv,submerged*agreement*smoothstep(.035,.32,depth)*visible);
		}
		vec3 volume=water_volume(p,depth);
		vec3 bed=volume;
		float bed_visibility=1.-smoothstep(9.,14.,depth);
		if (bed_visibility>.001) {
			bed=mix(volume,texture(scene_color,bed_uv).rgb,bed_visibility);
		}
		vec3 transmission = water_transmission(depth, refracted_ray);
		vec2 shore_sh = water_shore_canopy(p);
		float caustic = water_caustic(p, depth, footprint) * genso_daylight * shore_sh.x;
		vec3 dry_edge=bed;
		bed = bed * mix(0.45, 1.0, shore_sh.x) + vec3(.16,.18,.15) * caustic;
		vec3 body = bed * transmission + volume * (1.0 - transmission);
		body = mix(body, body * vec3(0.58, 0.88, 0.78), (1.0 - shore_sh.x) * 0.42 + shore_sh.y * 0.18);
		vec3 color = mix(body, reflection, water_fresnel(eye, normal, depth));
		color=wave_faces(color,p,slope,eye,depth,footprint);
		color += water_glints(ray, p, footprint, open_sky * mix(0.18, 1.0, shore_sh.x));
		float wash = water_wash(p, depth, footprint);
		vec3 shore_silver = mix(vec3(.46,.60,.73),vec3(.94,.96,.94),genso_daylight);
		color = mix(color,shore_silver,wash*.77);
		float crest=smoothstep(.068,.164,gravity_wave.z)*smoothstep(.78,1.31,sea_state.y);
		float cap=crest*smoothstep(.031,.117,length(slope))*(1.-smoothstep(.04,.21,footprint));
		color = water_wake_color(color,min(1.,wake.z+cap*.57));
		color = mix(color, vec3(1.14, 1.12, 1.04), spell.z * .86) + vec3(.37, .255, .135) * spell.w;
		color *= 1.-rider_contact(surface_world);
		float coverage=smoothstep(.006,.14+min(.18,fwidth(depth)),depth);
		ALBEDO = mix(dry_edge,lake_veil(water_air(color,length(to_eye)),surface_world,CAMERA_POSITION_WORLD,TIME),coverage);
	}
}
