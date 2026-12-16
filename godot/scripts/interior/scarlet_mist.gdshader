shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
float cell(vec2 p) {
	return fract(sin(dot(p,vec2(41.177,22.173))) * 3359.479);
}
float noise2(vec2 pos) {
	vec2 grid=floor(pos),t=fract(pos);
	t=t*t*(3.0-2.0*t);
	return mix(mix(cell(grid),cell(grid+vec2(1.,0.)),t.x),
		mix(cell(grid+vec2(0.,1.)),cell(grid+vec2(1.,1.)),t.x), t.y);
}
void fragment(){
	vec2 q=vec2(UV.x-.5,1.-UV.y);
	float radial=length(vec2(q.x*2.02,max(q.y-.46,0.)*2.02));
	float edge=1.-smoothstep(.56,1.,radial);
	vec2 p=q*vec2(6.,4.2)+vec2(.19,.23)*TIME;
	float curl=noise2(p);
	float veil=.48*curl+.32*noise2(2.1*p+vec2(curl-.31*TIME,-.13*TIME))+.2*noise2(4.58*p);
	ALBEDO=mix(vec3(.21,.15,.43),vec3(.74,.85,.99),veil);
	ALPHA=edge*clamp((1.19-q.y*.71)*(.44+.89*veil),0.,.92);
}
