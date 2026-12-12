shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float clock_time = 0.0;
uniform float reach = 20.0;
uniform float energy = 1.0;
varying float fade;
varying float angle_v;
void vertex(){
	float axial = mod(clock_time * 36.0 - INSTANCE_CUSTOM.x * 46.0 + 2.0 * 46.0, 46.0);
	float radius = (1.0 - exp(-axial / 1.8)) * (2.35 + 0.036 * axial);
	angle_v = atan(VERTEX.y, VERTEX.x);
	VERTEX.xy *= max(0.08, radius);
	VERTEX.z = VERTEX.z * 0.72 - axial;
	fade = smoothstep(0.08, 1.1, axial) * (1.0 - smoothstep(34.0, 46.0, axial)) *
		(1.0 - smoothstep(reach - 1.4, reach, axial));
}
void fragment(){
	vec3 iris = 0.62 + 0.38 * cos(angle_v * 2.0 - clock_time * 5.0 + vec3(0.0, 2.094, 4.189));
	ALBEDO = mix(vec3(2.4, 1.9, 0.85), iris * 2.1, 0.55);
	ALPHA = energy * fade * 0.62;
}
