shader_type canvas_item;
uniform float remaining : hint_range(0., 1.) = 0.;
uniform float charged = 0.;
void fragment() {
	// UV addresses the whole atlas. Polar time runs clockwise inside this cell.
	vec2 p = fract(UV * vec2(6., 5.)) - .5;
	float radius = length(p);
	float turn = fract(atan(p.x, -p.y + .00001) / 6.2831853 + 1.);
	float mask = 1. - smoothstep(.409, .43, radius);
	float swept = (1. - step(remaining, turn)) * mask;
	float rim = 1. - smoothstep(.006, .022, abs(radius - .419));
	float lit = rim * (charged * (.65 + .3 * sin(TIME * 3.)) + swept);
	COLOR.rgb = mix(COLOR.rgb, vec3(.065, .105, .18), .72 * swept);
	COLOR.rgb += lit * vec3(.95, .71, .33);
	COLOR.a = max(COLOR.a, max(.52 * swept, lit));
}
