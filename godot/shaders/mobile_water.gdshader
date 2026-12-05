shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;

#include "res://shaders/water_optics.gdshaderinc"
#include "res://shaders/combat/spark_field.gdshaderinc"

uniform sampler2D bed_tile : source_color, filter_linear_mipmap, repeat_enable;

varying vec3 surface_world;

void vertex() {
	surface_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = surface_world.xz;
	vec3 to_eye = CAMERA_POSITION_WORLD - surface_world;
	vec3 eye = normalize(to_eye);
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float depth = water_baked_depth(p);
	// Screen-door coverage only in the last centimetres of water. Deep water
	// stays in the opaque pass, so the bottom and covered objects can be culled.
	float shore_width=.115+min(.13,fwidth(depth));
	if (depth<shore_width) {
		ivec2 pixel=ivec2(FRAGCOORD.xy);
		ivec2 a=pixel & ivec2(1);
		ivec2 b=(pixel >> ivec2(1)) & ivec2(1);
		float threshold=(4.*float(((a.x^a.y)<<1)+a.y)+float(((b.x^b.y)<<1)+b.y)+.5)/16.;
		if (smoothstep(.003,shore_width,depth)<threshold) { discard; }
	}
	vec3 wake = water_flight_wake(p, footprint, depth);
	vec4 spell = spark_water_wave(surface_world, footprint, depth);
	vec2 slope = water_slope(p - center, footprint) + wake.xy + spell.xy;
	vec3 normal = normalize(vec3(-slope.x, 1.0, -slope.y));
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
		vec2 bottom = p + refracted_ray.xz * (depth/max(.49,-refracted_ray.y));
		vec3 texture_color = texture(bed_tile,bottom*.423).rgb;
		float grass = smoothstep(.39,.83,.50+.5*sin(bottom.x*.12 + bottom.y*.083 + sin(bottom.y*.21)));
		vec3 detail = mix(texture_color * vec3(1.17,1.15,1.11), texture_color * vec3(.73,.91,.77),
			smoothstep(.26,3.3,depth) * grass * .74);
		bed = mix(bed, detail, 1.0 - smoothstep(4.1,5.7,depth));
		caustic = water_caustic(bottom,depth,footprint) * genso_daylight;
	}
	bed *= mix(vec3(.39,.55,.72),vec3(1.05,.98,.91),genso_daylight);
	bed += vec3(.16,.18,.15) * caustic;
	vec3 body = bed * transmission + water_volume(p,depth)*(1.0-transmission);
	vec3 color = mix(body,reflection,water_fresnel(eye,normal,depth));
	color += water_glints(ray,p,footprint,open_sky);
	float wash = water_wash(p,depth,footprint);
	color = mix(color,mix(vec3(.46,.59,.69),vec3(.94,.96,.94),genso_daylight),wash*.77);
	color = water_wake_color(color,wake.z);
	color = mix(color, vec3(1.14, 1.12, 1.04), spell.z * .86) + vec3(.37, .255, .135) * spell.w;
	color*=1.-rider_contact(surface_world);
	ALBEDO = lake_veil(water_air(color,length(to_eye)),surface_world,CAMERA_POSITION_WORLD,TIME);
}
