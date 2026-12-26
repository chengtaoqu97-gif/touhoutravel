// Receiver-space horizon tracing baked by tools/bake_light.py. The left
// half stores E, SE, S and sky obstruction, the right SW, W, N and the
// pre-existing trail stamp. Two vertex reads, no per-light texture loop.
uniform sampler2D sun_paths : filter_linear_mipmap, repeat_disable;

vec2 ridge_visibility(vec2 p) {
	vec2 uv=(p+vec2(8500.,5700.))/vec2(12000.,10000.);
	vec2 at=clamp(uv,vec2(.5/512.),vec2(511.5/512.))*vec2(.5,1.);
	vec4 east=textureLod(sun_paths,at,0.);
	vec3 west=textureLod(sun_paths,at+vec2(.5,0.),0.).rgb;
	// Periodic triangular interpolation. The clock provides a fractional
	// sector so no per-vertex atan or unstable dynamic indexing is needed.
	float a=genso_key_path.x;
	vec3 de=abs(vec3(0.,1.,2.)-a);
	vec3 dw=abs(vec3(3.,4.,5.)-a);
	float horizon=dot(east.rgb,max(vec3(0.),1.-min(de,6.-de)))
		+dot(west,max(vec3(0.),1.-dw));
	float obscured=smoothstep(-.038,.072,horizon-genso_key_path.y)*genso_key_path.z;
	vec2 border=min(uv,1.-uv);
	float fade=smoothstep(0.,.014,min(border.x,border.y));
	return vec2(obscured,min(east.a*1.65,1.))*fade;
}

vec3 ridge_tint(vec2 shade) {
	return (1.-vec3(.62,.49,.29)*shade.x)*(1.-vec3(.39,.31,.19)*shade.y);
}
