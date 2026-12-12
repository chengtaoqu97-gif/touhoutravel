shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/meadow_pigment.gdshaderinc"
#include "res://shaders/combat/spark_field.gdshaderinc"

global uniform vec3 genso_rider_position;
global uniform vec3 genso_flight_velocity;
global uniform vec3 genso_takeoff_position;
global uniform float genso_takeoff_impulse;
global uniform float genso_takeoff_radius;
global uniform float genso_flight_active;

uniform vec2 fade_distance = vec2(40., 56.);
varying flat vec3 root_pigment;
varying flat float seed;
varying flat float wind_bank;
varying flat float spell_glow;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	seed = INSTANCE_CUSTOM.r;
	root_pigment = meadow_pigment(INSTANCE_CUSTOM.b, INSTANCE_CUSTOM.a);
	float distance_to_view = distance(root, CAMERA_POSITION_WORLD);
	float fade = 1.0 - smoothstep(fade_distance.x, fade_distance.y, distance_to_view);

	// Slow wind banks share phase across neighbouring tufts. A higher
	// harmonic travels along the bank and breaks up the silhouette.
	float gust = sin(TIME * 1.33 + dot(root.xz, vec2(.169, .196)));
	float flicker = sin(TIME * 3.23 + dot(root.xz, vec2(.49, -.29)) + seed * 2.0);
	wind_bank=.5+.5*sin(dot(root.xz,vec2(.050,.069))-TIME*1.63+.85*sin(dot(root.xz,vec2(.036,-.023))-TIME*.47));
	vec2 flex = vec2(.82, .57) * (.009 + .038 * wind_bank + .020 * gust + .008 * flicker);
	float lay = 0.0;

	if (genso_takeoff_impulse > .001) {
		vec2 radial = root.xz - genso_takeoff_position.xz;
		float radius = genso_takeoff_radius;
		float d = length(radial);
		if (d < radius + 3.2) {
			float band = 1.0 - smoothstep(.1, 2.8, abs(d - radius));
			float trail = (1.0 - smoothstep(0.0, radius + .15, d)) * .40;
			float lift = 1.0 - smoothstep(1.0, 3.9, abs(root.y - genso_takeoff_position.y));
			float pulse = min(1.0, band + trail) * genso_takeoff_impulse * lift;
			flex += radial / max(d, .15) * pulse * (.36 + .16 * seed);
			lay += pulse * .69;
		}
	}
	if (genso_flight_active > .01) {
		vec3 relative = root - genso_rider_position;
		float altitude = -relative.y;
		if (altitude > -.22 && altitude < 5.6 && dot(relative.xz, relative.xz) < 144.0) {
			float speed = length(genso_flight_velocity.xz);
			vec2 forward = genso_flight_velocity.xz / max(speed, .05);
			float along = dot(relative.xz, forward);
			vec2 sideways = relative.xz - forward * along;
			float side2 = dot(sideways, sideways);
			float corridor = 1.0 - smoothstep(.07, 9.0, side2);
			float stream = smoothstep(-10.2, -4.2, along) * (1.0 - smoothstep(.74, 4.1, along));
			float falloff = (1.0 - smoothstep(.6, 5.6, altitude)) * smoothstep(3.0, 36.0, speed);
			float pressure = corridor * stream * falloff * genso_flight_active;
			flex += (sideways * .20 + forward * .42) * pressure;
			lay += pressure * .43;
		}
	}

	spell_glow = 0.0;
	if (genso_spell_power > .001 && spark_near_segment(root, 10.0)) {
		vec4 field = spark_segment_offset(root);
		float radial = length(field.xz);
		float weight = genso_spell_power * (1.0 - smoothstep(2.2, 9.0, radial))
			* (1.0 - smoothstep(1.0, 6.0, abs(field.y)));
		float pulse = .88 + .12 * sin(radial * 1.9 - TIME * 12.0 - field.w * .16);
		vec2 side = field.xz + vec2(-.13, .09) * (seed - .5);
		flex += side / max(length(side), .02) * (.26 + .14 * seed) * weight * pulse;
		lay += weight * pulse * .87;
		spell_glow = weight * (.82 + .18 * pulse);
	}

	// Roots stay anchored. Model columns convert the world-space gust into
	// the instance frame regardless of tuft azimuth or scale.
	float bend = UV.y * UV.y;
	vec2 local_flex = vec2(dot(flex, MODEL_MATRIX[0].xz) / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz),
		dot(flex, MODEL_MATRIX[2].xz) / dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz));
	VERTEX.xz += local_flex * bend * (.77 + .36 * INSTANCE_CUSTOM.g);
	VERTEX.y *= 1.0 - min(lay, .88) * bend;
	VERTEX *= fade * fade;
}

void fragment() {
	float blade = smoothstep(.08, .91, UV.y);
	vec3 sage = root_pigment * mix(vec3(1.04,1.07,.98),vec3(1.20,1.15,.98),seed);
	vec3 pigment = mix(root_pigment,sage,blade);
	float margin = smoothstep(.24,.50,abs(UV.x-.5));
	pigment *= mix(vec3(.91,.96,1.0),vec3(1.07,1.04,.91),blade);
	pigment += vec3(.06,.055,.021)*margin*blade;
	// UV2.x assigns the cream ray petals or the small ochre centre. Flower
	// heads share the tuft shader, wind, fog and opaque rendering path.
	vec3 petal = mix(vec3(.792,.742,.581),vec3(.875,.858,.743),seed);
	pigment = mix(pigment,petal,step(.45,UV2.x));
	pigment = mix(pigment,vec3(.616,.543,.350),step(.9,UV2.x));
	ALBEDO = pigment*(1.+(wind_bank-.5)*.16*blade);
	EMISSION = vec3(.91, .68, .39) * (.45 + .55 * blade) * spell_glow;
	ROUGHNESS = 1.0;
}

void light() {
	float bilateral = abs(dot(NORMAL, LIGHT));
	float tone = .30 + .34 * smoothstep(.10, .55, bilateral) + .21 * smoothstep(.45, .90, bilateral);
	float glow = .065 * smoothstep(.52, .91, UV.y) * (.30+.70*smoothstep(-.1,.8,dot(-LIGHT,VIEW)));
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (tone + glow) * .31831;
}
