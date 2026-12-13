shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform vec4 albedo_color : source_color = vec4(0.055, 0.058, 0.078, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.52, 0.36, 1.0);
uniform float flap_amp : hint_range(0.0, 1.5) = 0.34;

varying float wing_w;

void vertex() {
	wing_w = COLOR.g;
	float phase = INSTANCE_CUSTOM.x;
	float speed = max(2.5, INSTANCE_CUSTOM.y);
	float flap = sin(TIME * speed + phase);
	float span = abs(VERTEX.x);
	VERTEX.y += flap * wing_w * flap_amp * span;
	VERTEX.z += cos(TIME * speed + phase) * 0.04 * wing_w;
	// Subtle forward-glide pitch
	VERTEX.y += -VERTEX.z * 0.10;
}

void fragment() {
	float ndotv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.8);
	ALBEDO = albedo_color.rgb;
	ROUGHNESS = 0.78;
	SPECULAR = 0.25;
	EMISSION = rim_color.rgb * fresnel * 0.42;
}
