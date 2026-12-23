shader_type canvas_item;
uniform float remaining : hint_range(0., 1.) = 0.;
uniform float charged = 0.;
uniform bool paper = false;
void fragment() {
	// The restored skill art uses one complete texture per button.
	vec2 p = UV - .5;
	float radius = paper ? max(abs(p.x),abs(p.y)) : length(p);
	float turn = fract(atan(p.x, -p.y + .00001) / 6.2831853 + 1.);
	float mask = 1. - smoothstep(.46, .49, radius);
	float swept = (1. - step(remaining, turn)) * mask;
	float rim = 1. - smoothstep(.006, .022, abs(radius - .461));
	float lit = rim * (charged * (.65 + .3 * sin(TIME * 3.)) + swept);
	COLOR.rgb = mix(COLOR.rgb, vec3(.065, .105, .18), .72 * swept);
	COLOR.rgb += lit * vec3(.95, .71, .33);
	COLOR.a = max(COLOR.a, lit);
}
