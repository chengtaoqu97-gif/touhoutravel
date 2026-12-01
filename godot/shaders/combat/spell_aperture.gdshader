shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float energy = 0.0;
uniform float clock_time = 0.0;
uniform float radius = 0.15;
void vertex() {
	vec3 center = (VIEW_MATRIX*MODEL_MATRIX*vec4(0.,0.,0.,1.)).xyz;
	POSITION = PROJECTION_MATRIX*vec4(center+vec3(VERTEX.xy*radius,0.),1.);
}
void fragment() {
	vec2 p = UV*2.0-1.0;
	float r = length(p);
	float a = atan(p.y,p.x) + 0.15*sin(clock_time*3.2);
	float spokes = pow(abs(cos(a*2.0)),14.0);
	float short_spokes = pow(abs(sin(a*2.0)),20.0);
	float star = exp(-r*(13.0-9.1*spokes-0.9*short_spokes))*(1.0-smoothstep(0.3,1.0,r));
	float mask = star + 0.21*exp(-r*7.0);
	ALBEDO = mix(vec3(1.7,0.74,0.18),vec3(3.0,2.7,1.91),exp(-r*5.0));
	ALPHA = clamp(energy*mask,0.0,1.0);
}
