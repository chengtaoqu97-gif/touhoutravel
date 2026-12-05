shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never;
uniform float power=1.;
void fragment(){
 float facing=pow(abs(dot(NORMAL,VIEW)),1.6);
 float thread=.5+.5*cos(UV.x*37.7+UV.y*24.-TIME*10.);
 ALBEDO=mix(vec3(.12,.34,1.),vec3(1.45,1.75,2.1),facing);
 ALPHA=power*(.25+.61*facing+.12*thread);
}
