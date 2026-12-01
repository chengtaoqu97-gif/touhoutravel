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
	float soft=max(0.,1.-d);
	ALBEDO=vec3(.075,.087,.105);
	ALPHA=soft*soft*(.22+.15*soft)*near_weight;
}
