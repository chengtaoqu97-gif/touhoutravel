shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
varying flat float near_weight;
void vertex() {
	float range=distance(MODEL_MATRIX[3].xyz,CAMERA_POSITION_WORLD);
	near_weight=1.-smoothstep(INSTANCE_CUSTOM.r*1024.,INSTANCE_CUSTOM.g*1024.,range);
}
void fragment() {
	vec2 r=UV*2.-1.;
	float d=dot(r,r);
	if (d >= 1.0) { discard; }
	float soft=max(0.,1.-d);
	float core=exp(-d*5.2);
	// Deep cool-indigo contact core + broader soft ambient penumbra grounding trunks & mushrooms
	ALBEDO=mix(vec3(.055,.078,.118),vec3(.028,.042,.072),core);
	ALPHA=clamp((soft*soft*.24+core*.34)*near_weight,0.0,0.62);
}
