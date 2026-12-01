shader_type spatial;
render_mode cull_disabled, specular_disabled;
global uniform vec3 genso_sun_direction;
global uniform vec3 genso_moon_direction;
global uniform float genso_daylight;
global uniform float genso_dusk;
#include "res://shaders/hemisphere.gdshaderinc"
varying float strand_height;
varying vec3 strand_axis;
varying vec3 paint_world;
void vertex() {
	strand_height=smoothstep(1.05,1.53,VERTEX.y);
	vec3 n=normalize(NORMAL);
	// Comb the tangent down the curved lock; the authored hair has no tangent stream.
	vec3 flow=vec3(0.,-1.,.13) - n*dot(n,vec3(0.,-1.,.13));
	strand_axis=normalize(mat3(MODELVIEW_MATRIX)*(flow+vec3(.001,0.,0.)));
	paint_world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
uniform sampler2D paint : source_color, filter_linear_mipmap;
uniform bool golden = false;

void fragment() {
	vec3 pigment = texture(paint,UV).rgb;
	float value = dot(pigment,vec3(.25,.60,.15));
	vec3 color = mix(vec3(value),pigment,golden ? .64 : .93);
	if (golden) {
		color *= mix(vec3(.99,.975,.899),vec3(.898,.842,.735),strand_height);
		color += vec3(.012,.018,.027) * (1.-value);
	}
	ALBEDO = color;
	ROUGHNESS = .96;
	float rim = pow(1.-clamp(abs(dot(normalize(NORMAL),VIEW)),0.,1.),3.3);
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL,0.)).xyz);
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW,0.)).xyz);
	// Evaluate each rim separately so twilight cannot cancel opposite directions.
	float sun_rim = smoothstep(-.22,.78,dot(n,genso_sun_direction)) * (.54+.46*max(0.,-dot(eye,genso_sun_direction)));
	float moon_rim = smoothstep(-.22,.78,dot(n,genso_moon_direction)) * (.54+.46*max(0.,-dot(eye,genso_moon_direction)));
	vec3 sun = mix(vec3(.88,.84,.71),vec3(1.,.68,.48),genso_dusk);
	EMISSION = rim * mix(vec3(.41,.53,.72)*moon_rim,sun*sun_rim,genso_daylight) * .38 + hemisphere_fill(n,paint_world,genso_daylight,color);
}
void light() {
	float normal_light = dot(normalize(NORMAL),LIGHT);
	float bands=.18+.50*smoothstep(-.16,.13,normal_light)+.27*smoothstep(.42,.70,normal_light);
	float terminator=1.-smoothstep(.025,.13,abs(normal_light+.045));
	vec3 warmth=vec3(.103,.039,.035)*terminator;
	DIFFUSE_LIGHT += LIGHT_COLOR*(vec3(bands)+warmth)*ATTENUATION/PI;
	if (golden) {
		vec3 h=normalize(VIEW+LIGHT);
		float tilt=dot(normalize(strand_axis),h)-.14;
		float lobe=pow(max(0.,1.-tilt*tilt),31.);
		float glint=smoothstep(.56,.88,lobe)*smoothstep(-.06,.52,normal_light);
		SPECULAR_LIGHT+=LIGHT_COLOR*ATTENUATION*vec3(.112,.087,.048)*glint;
	}
}
