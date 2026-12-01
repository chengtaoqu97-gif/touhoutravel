// Master Spark's finite world-space footprint. xyz = offset from the closest
// point on the beam; w = travel in metres along the beam. The Y component
// keeps an airborne spell from disturbing distant ground beneath it.
global uniform vec3 genso_spell_start;
global uniform vec3 genso_spell_end;
global uniform float genso_spell_power;

bool spark_near_segment(vec3 world_pos, float extent) {
	return all(greaterThanEqual(world_pos, min(genso_spell_start, genso_spell_end) - extent))
		&& all(lessThanEqual(world_pos, max(genso_spell_start, genso_spell_end) + extent));
}

vec4 spark_segment_offset(vec3 world_pos) {
	vec3 line = genso_spell_end - genso_spell_start;
	float length_sq = dot(line, line);
	float t = clamp(dot(world_pos - genso_spell_start, line) / max(length_sq, .001), 0.0, 1.0);
	return vec4(world_pos - genso_spell_start - t * line, t * sqrt(length_sq));
}

// XZ slope for both refraction and reflection; breaking whitecaps and the
// local warm-white contact reflection occupy Z and W. No simulation texture.
vec4 spark_water_wave(vec3 point, float footprint, float depth) {
	if (genso_spell_power <= .001 || footprint > 2.8 || !spark_near_segment(point, 14.0)) {
		return vec4(0.0);
	}
	vec4 field = spark_segment_offset(point);
	float radial_metres = length(field.xz);
	float pressure = genso_spell_power * (1.0 - smoothstep(2.0, 7.5, abs(field.y)))
		* (1.0 - smoothstep(3.2, 13.0, radial_metres))
		* smoothstep(.005, .25, depth) * (1.0 - smoothstep(1.4, 2.8, footprint));
	if (pressure <= .002) {
		return vec4(0.0);
	}
	// Expanding paired crests break up along the tube, with a pale churned
	// centre and an intermittent finer spray at the leading crest.
	float shear = sin(field.w * .54 - TIME * 4.3 + dot(field.xz, vec2(.34, -.26)));
	float phase = radial_metres * 2.28 - TIME * 9.8 + shear * .58;
	float swell = sin(phase);
	float bank = smoothstep(-.20, .90, swell);
	float crest = smoothstep(.70, .96, swell);
	float detail = .5 + .5 * sin(radial_metres * 4.12 + field.w * 1.28 - TIME * 11.6);
	float foam = bank * (.35 + .60 * crest) * (.48 + .52 * detail)
		+ .36 * (1.0 - smoothstep(.65, 2.4, radial_metres));
	vec2 gradient = field.xz / max(radial_metres, .15);
	vec2 slope = gradient * (cos(phase) * .28 + .065 * shear) * pressure;
	return vec4(slope, min(1.0, pressure * foam), pressure * (1.0 - smoothstep(.3, 6.0, radial_metres)));
}
