shader_type spatial;
render_mode specular_disabled;
uniform vec4 coat : source_color = vec4(.98,.91,.74,1.);
uniform vec4 tips : source_color = vec4(.84,.72,.49,1.);
uniform vec4 blush : source_color = vec4(.94,.58,.54,1.);
uniform float hit_flash = 0.0;
uniform float eyes_open = 1.0;
varying vec3 fur_pos;
varying vec3 details;

float ellipse(vec2 p, vec2 radii) {
	float d = length(p / radii);
	float edge = clamp(fwidth(d), .015, .50);
	return 1.0 - smoothstep(1.0-edge, 1.0+edge, d);
}

void vertex() {
	fur_pos = VERTEX;
	details = COLOR.rgb;
}

void fragment() {
	vec3 pigment = mix(coat.rgb, tips.rgb, details.g * .65);
	pigment *= mix(.82, 1.04, details.r);
	float front = smoothstep(.16, .31, fur_pos.z) * details.b;
	vec2 p = fur_pos.xy;
	// Two ink eyes, a crescent mouth, tiny watercolour cheeks and offset glints.
	vec2 eyes = vec2(abs(p.x)-.142, p.y-.012);
	eyes.y += .12 * eyes.x;
	float squint = mix(.22, 1.0, eyes_open) * (1.-.57*hit_flash);
	vec3 ink = vec3(.071,.045,.059);
	float cheek = ellipse(vec2(abs(p.x)-.232,p.y+.074), vec2(.069,.028));
	pigment = mix(pigment, blush.rgb, .53 * front * cheek);
	float socket = ellipse(eyes, vec2(.045, .065*squint));
	pigment = mix(pigment, ink, socket*front);
	float iris = ellipse(eyes-vec2(.001,-.021*squint), vec2(.026,.033*squint));
	pigment = mix(pigment, vec3(.35,.16,.059), iris*front);
	float glint = ellipse(vec2(p.x-sign(p.x)*.142+.012,eyes.y-.025*squint), vec2(.013,.016*squint));
	pigment = mix(pigment, vec3(1.,.96,.82), glint*front);
	float mouth = ellipse(vec2(p.x,p.y+.081-5.8*p.x*p.x), vec2(.047,.008));
	pigment = mix(pigment, ink, front*mouth);
	ALBEDO = mix(pigment, vec3(1.), hit_flash);
	EMISSION = pigment * .11 + vec3(1.0,.92,.78)*hit_flash*.85;
	ROUGHNESS = 1.;
}

void light() {
	float incidence = dot(NORMAL, LIGHT);
	float wrap = smoothstep(-.44, .39, incidence);
	DIFFUSE_LIGHT += (.19 + .72*wrap) * LIGHT_COLOR * ATTENUATION / PI;
}
