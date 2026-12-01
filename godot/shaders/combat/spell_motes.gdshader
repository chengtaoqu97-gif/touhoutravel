shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float clock_time = 0.0;
uniform float energy = 0.0;
varying float fade;
void vertex() {
	float life = fract(INSTANCE_CUSTOM.x + clock_time*(1.5+INSTANCE_CUSTOM.z*0.65));
	float travel = 1.0-life;
	float theta = INSTANCE_CUSTOM.y*TAU + travel*1.8;
	float ring = travel*(1.25 + INSTANCE_CUSTOM.w*0.85);
	vec3 center = vec3(cos(theta)*ring,sin(theta)*ring,-travel*(0.25+INSTANCE_CUSTOM.z*1.65));
	VERTEX = center + VERTEX*(0.008+0.017*INSTANCE_CUSTOM.y)*(0.5+0.5*travel);
	fade = sin(life*PI);
}
void fragment() {
	ALBEDO = vec3(2.3,1.63,0.55);
	ALPHA = energy * fade;
}
