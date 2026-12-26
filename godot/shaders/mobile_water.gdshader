shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, fog_disabled;

#include "res://shaders/water_optics.gdshaderinc"
#include "res://shaders/combat/spark_field.gdshaderinc"

uniform sampler2D bed_tile : source_color, filter_linear_mipmap, repeat_enable;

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

void fragment() {
	// Submit the displaced grid once, with depth writes. The GLES opaque
	// prepass can otherwise reject individual crest pixels on the second pass.
	ALPHA = 1.;
	vec2 p = surface_world.xz;
	vec2 zone=abs(p-wave_patch.xy);
	if (main_water && near_mesh<.5 && wave_patch.z>0. && max(zone.x,zone.y)<47.993) { discard; }
	if (near_mesh>.5 && wave_patch.z<=0.) { discard; }
	vec3 to_eye = CAMERA_POSITION_WORLD - surface_world;
	vec3 eye = normalize(to_eye);
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float depth = max(0.,water_baked_depth(p)+gravity_wave.z);
	// Screen-door coverage only in the last centimetres of water. The near surface
	// writes depth before spray and transparent effects, with no screen copy.
	float shore_width=.115+min(.13,fwidth(depth));
	if (depth<shore_width) {
		float threshold=fract(dot(floor(p*18.),vec2(.75487766,.56984029)));
		if (smoothstep(.003,shore_width,depth)<threshold) { discard; }
	}
	vec3 wake = water_flight_wake(p, footprint, depth);
	wake += swim_ripples(p,footprint);
	vec4 spell = spark_water_wave(surface_world, footprint, depth);
	vec2 slope = water_slope(p, footprint) + gravity_wave.xy + wake.xy + spell.xy;
	vec3 normal = normalize(vec3(-slope.x, 1.0, -slope.y));
	if (sea_state.w>.5 && main_water) {
		ALBEDO=water_ceiling(eye,normal,length(to_eye));
	} else {
		vec3 ray = reflect(-eye, normal);
		vec3 refracted_ray = refract(-eye, normal, WATER_ETA);
		vec3 transmission = water_transmission(depth, refracted_ray);
		float open_sky;
		vec3 reflection = water_reflection(surface_world,eye,ray,open_sky);

		// The submerged terrain is drawn from its baked height and the same sand
		// detail used above ground. The compact profile avoids copying scene depth and color.
		vec3 bed = vec3(.59,.50,.36);
		float caustic = 0.0;
		if (depth < 5.7) {
			vec2 bottom = p - slope * min(depth,.65);
			vec3 texture_color = texture(bed_tile,bottom*.423).rgb;
			float ribbons=.50+.50*sin(dot(bottom,vec2(.12,.083))+.76*sin(bottom.y*.21));
			float plants=smoothstep(.38,.91,ribbons*.56+texture_color.g*.44);
			plants*=smoothstep(.46,2.7,depth)*(1.-smoothstep(3.7,5.5,depth));
			vec3 detail=texture_color*mix(vec3(1.17,1.15,1.11),vec3(.70,.99,.81),plants*.93);
			bed = mix(bed, detail, 1.0 - smoothstep(4.1,5.7,depth));
			caustic = water_caustic(p,depth,footprint) * genso_daylight;
		}
		vec2 shore_sh = water_shore_canopy(p);
		bed *= mix(vec3(.39,.55,.72),vec3(1.05,.98,.91),genso_daylight) * mix(0.42, 1.0, shore_sh.x);
		bed += vec3(.16,.18,.15) * caustic * shore_sh.x;
		vec3 body = bed * transmission + water_volume(p,depth)*(1.0-transmission);
		body = mix(body, body * vec3(0.58, 0.88, 0.78), (1.0 - shore_sh.x) * 0.45 + shore_sh.y * 0.20);
		vec3 color = mix(body,reflection,water_fresnel(eye,normal,depth));
		color=wave_faces(color,p,slope,eye,depth,footprint);
		color += water_glints(ray,p,footprint,open_sky * mix(0.18, 1.0, shore_sh.x));
		float wash = water_wash(p,depth,footprint);
		color = mix(color,mix(vec3(.46,.59,.69),vec3(.94,.96,.94),genso_daylight),wash*.77);
		float crest=smoothstep(.068,.164,gravity_wave.z)*smoothstep(.78,1.31,sea_state.y);
		float cap=crest*smoothstep(.031,.117,length(slope))*(1.-smoothstep(.04,.21,footprint));
		color = water_wake_color(color,min(1.,wake.z+cap*.57));
		color = mix(color, vec3(1.14, 1.12, 1.04), spell.z * .86) + vec3(.37, .255, .135) * spell.w;
		color*=1.-rider_contact(surface_world);
		ALBEDO = lake_veil(water_air(color,length(to_eye)),surface_world,CAMERA_POSITION_WORLD,TIME);
	}
}
