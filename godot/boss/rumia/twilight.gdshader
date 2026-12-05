shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform float strength=0.;
void fragment(){
 float fringe=pow(1.-abs(dot(normalize(NORMAL),VIEW)),2.);
 float weave=abs(sin(UV.x*94.25+UV.y*50.)*sin(UV.x*94.25-UV.y*50.));
 ALBEDO=mix(vec3(.034,.019,.086),vec3(.47,.25,.69),fringe+(.15+.17*fringe)*(1.-smoothstep(.0,.08,weave)));
 ALPHA=strength*(.083+.32*fringe+.07*(1.-smoothstep(.0,.07,weave)));
}
