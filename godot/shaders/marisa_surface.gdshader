shader_type spatial;
render_mode cull_disabled, specular_disabled;

global uniform vec3 genso_sun_direction;
global uniform vec3 genso_moon_direction;
global uniform float genso_daylight;
global uniform float genso_dawn;
global uniform float genso_dusk;
global uniform float genso_visual_quality;
#include "res://shaders/hemisphere.gdshaderinc"

// Matches MarisaAppearance.Finish. All finishes use one mip-filtered look-up.
const int HAIR = 1;
const int SKIN = 2;
const int CLOTH = 3;
const int POLISH = 4;
const int BROOM = 5;
uniform int finish = 0;
uniform sampler2D paint : source_color, filter_linear_mipmap;
varying vec3 paint_world;
varying vec3 strand_axis;
varying float strand_height;

void vertex() {
	paint_world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	strand_axis = vec3(0., -1., 0.);
	strand_height = 0.;
	if (finish == HAIR) {
		// Comb the curved locks without a tangent map. Avoid zero-length
		// tangents at a crown facing exactly along the comb direction.
		vec3 axis = vec3(0., -1., .13);
		vec3 flow = axis - NORMAL * dot(NORMAL, axis);
		strand_axis = mat3(MODELVIEW_MATRIX) * flow * inversesqrt(max(dot(flow, flow), .001));
		strand_height = smoothstep(1.05, 1.53, VERTEX.y);
	} else if (finish == BROOM) {
		// Shaft at local -Z, bound straw at +Z in the original broom mesh.
		strand_height = smoothstep(.41, .72, VERTEX.z);
	}
}

// Close-up twill, locked to the UVs. Fade before a thread spans fewer than
// three pixels: no shimmer on a moving skirt, no noise texture or normal map.
float twill(vec2 uv) {
	vec2 weave = vec2(uv.x + uv.y, uv.y - uv.x) * 144.;
	vec2 footprint = fwidth(weave);
	float visible = 1. - smoothstep(.15, .34, max(footprint.x, footprint.y));
	vec2 thread = abs(fract(weave) - .5) * 4. - 1.;
	return dot(thread, vec2(.64, .36)) * visible;
}

void fragment() {
	vec3 pigment = texture(paint, UV).rgb;
	float value = dot(pigment, vec3(.25, .60, .15));
	vec3 color = pigment;
	float rim_strength = .12;
	float rough = .96;
	if (finish == HAIR) {
		color = mix(vec3(value), pigment, .74);
		color *= mix(vec3(1., .99, .91), vec3(.91, .84, .74), strand_height);
		color += vec3(.014, .017, .029) * (1. - value);
		rim_strength = .53;
		rough = .56;
	} else if (finish == CLOTH) {
		// Preserve white lace, tint black felt inky instead of crushing it.
		float felt = 1. - smoothstep(.16, .47, value);
		color += vec3(.008, .012, .028) * felt;
		if (genso_visual_quality > .85) {
			color *= 1. + twill(UV) * .037;
		}
		rim_strength = mix(.24, .41, felt);
		rough = .90;
	} else if (finish == POLISH) {
		rough = .34;
		rim_strength = .35;
	} else if (finish == BROOM) {
		rough = mix(.45, .94, strand_height);
		rim_strength = mix(.23, .40, strand_height);
	} else if (finish == SKIN) {
		rim_strength = .17;
	}
	ALBEDO = color;
	ROUGHNESS = rough;

	vec3 n = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 eye = mat3(INV_VIEW_MATRIX) * VIEW;
	float edge = 1. - clamp(abs(dot(n, eye)), 0., 1.);
	// Evaluate each rim separately so the two keys cannot cancel at twilight.
	float solar = smoothstep(-.24, .77, dot(n, genso_sun_direction))
			* (.48 + .52 * max(0., -dot(eye, genso_sun_direction)));
	float lunar = smoothstep(-.24, .77, dot(n, genso_moon_direction))
			* (.48 + .52 * max(0., -dot(eye, genso_moon_direction)));
	vec3 gold = mix(vec3(.97, .89, .70), vec3(1., .58, .34), max(genso_dusk, genso_dawn * .64));
	vec3 rim = mix(vec3(.41, .57, .86) * lunar, gold * solar, genso_daylight);
	vec3 bounce = hemisphere_fill(n, paint_world, genso_daylight, color);
	if (finish == SKIN) {
		// Subtle warm return under the hat brim, strongest after dark.
		bounce += color * vec3(.076, .054, .049) * (1. - .58 * genso_daylight);
	}
	EMISSION = bounce + rim * (edge * edge * edge * rim_strength);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float bend = finish == SKIN ? .10 : 0.;
	float lit = smoothstep(-.17, .14, ndl + bend);
	float broad = smoothstep(.39, .72, ndl);
	float terminator = 1. - smoothstep(.025, .16, abs(ndl + bend + .045));
	vec3 shade = mix(vec3(.14, .16, .225), vec3(.67, .66, .65), lit);
	shade += vec3(.27, .27, .255) * broad + vec3(.115, .044, .029) * terminator;
	vec3 incident = LIGHT_COLOR * ATTENUATION / PI;
	// Roll off strong keys on pale material before GLES clips the
	// lace, apron folds and cheek. Keep shadow attenuation linear.
	float pale = smoothstep(.40, .78, dot(ALBEDO, vec3(.25, .60, .15)));
	float key = max(LIGHT_COLOR.x, max(LIGHT_COLOR.y, LIGHT_COLOR.z)) / PI;
	float shoulder = 1. / (1. + 1.06 * pale * max(key - .33, 0.));
	DIFFUSE_LIGHT += incident * shade * shoulder;

	if (finish == HAIR || (genso_visual_quality > .0 && (finish == BROOM || finish == POLISH))) {
		vec3 h = VIEW + LIGHT;
		h *= inversesqrt(max(dot(h, h), .0001));
		float front = smoothstep(-.05, .50, ndl);
		vec3 gloss;
		if (finish == HAIR) {
			// Broad satin ribbon plus a softer, displaced reflection. The low
			// tier only needs the primary ribbon, without a pow() per light.
			float tilt = dot(strand_axis, h);
			float ribbon = 1. - smoothstep(.045, .16, abs(tilt - .14));
			float echo = 0.;
			if (genso_visual_quality > .0) {
				echo = (1. - smoothstep(.02, .12, abs(tilt + .16))) * genso_visual_quality;
			}
			gloss = vec3(.30, .224, .116) * ribbon + vec3(.088, .072, .053) * echo;
		} else {
			float peak = smoothstep(.88, .995, max(0., dot(NORMAL, h)));
			gloss = vec3(.19, .145, .096) * peak * peak * (1. - ROUGHNESS) * genso_visual_quality;
		}
		SPECULAR_LIGHT += incident * gloss * front;
	}
}
