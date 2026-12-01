shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float clock_time = 0.0;
uniform float reach = 20.0;
uniform float energy = 1.0;
varying float fade;
void vertex(){
	// A new crest leaves the furnace every 0.19 s and grows along the shaft.
	float axial = mod(clock_time*31.0 - INSTANCE_CUSTOM.x*41.3 + 2.0*41.3, 41.3);
	float radius = (1.0-exp(-axial/2.1))*(1.95 + 0.026*axial);
	VERTEX.xy *= max(0.05,radius);
	VERTEX.z = VERTEX.z*0.65 - axial;
	fade = smoothstep(0.1,1.4,axial)*(1.0-smoothstep(32.0,41.3,axial))*
		(1.0-smoothstep(reach-1.4,reach,axial));
}
void fragment(){
	ALBEDO = vec3(2.1,1.62,0.73);
	ALPHA = energy*fade*0.42;
}
