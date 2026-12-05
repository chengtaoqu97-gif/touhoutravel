shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void vertex(){
 MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz*length(MODEL_MATRIX[0].xyz),0.),vec4(INV_VIEW_MATRIX[1].xyz*length(MODEL_MATRIX[1].xyz),0.),INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
 vec2 p=UV*2.-1.;
 float fade=1.-smoothstep(.12,1.,length(p));
 ALBEDO=mix(vec3(.16,.066,.26),vec3(.036,.025,.084),fade);
 ALPHA=.36*fade*fade;
}
