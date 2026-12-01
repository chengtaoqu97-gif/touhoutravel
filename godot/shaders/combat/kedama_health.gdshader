shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float hp_fraction : hint_range(0.0,1.0) = 1.0;
uniform float after_hit : hint_range(0.0,1.0) = 1.0;

float capsule(vec2 p, float width, float radius) {
	p.x -= clamp(p.x, -width, width);
	float d = length(p)-radius;
	return 1.-smoothstep(-fwidth(d),fwidth(d),d);
}

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV-.5)*vec2(12.,1.);
	float contour = capsule(p,5.45,.46);
	float fill = capsule(p,5.42,.30);
	float marker = 1.-smoothstep(.04,.14,abs(fract(UV.x*4.0+.5)-.5));
	vec3 color = mix(vec3(.76,.61,.39),vec3(.085,.060,.074),fill);
	color = mix(color,vec3(.93,.79,.54), fill*(1.-smoothstep(after_hit-.005,after_hit+.006,UV.x)));
	vec3 life = mix(vec3(.77,.18,.19), vec3(1.,.42,.28), 1.-UV.y);
	color = mix(color,life,fill*(1.-smoothstep(hp_fraction-.005,hp_fraction+.006,UV.x)));
	ALBEDO = color * (1.-.20*marker*fill);
	ALPHA = contour*.96;
}
