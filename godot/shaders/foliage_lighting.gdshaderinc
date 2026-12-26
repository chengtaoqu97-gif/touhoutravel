// Three broad paint values preserve silhouettes. Thin leaf margins scatter
// the actual directional light, so they follow the sun and moon automatically.
float woodland_diffuse(float facing) {
	return .16 + .46 * smoothstep(-.21, .21, facing)
		+ .26 * smoothstep(.32, .70, facing);
}

vec3 woodland_transmission(float facing, float back_view, float rim) {
	float through = smoothstep(.06, .70, -facing);
	float edge = smoothstep(.05, .63, rim);
	float glow = through * (.36+.64*edge) * smoothstep(-.24, .72, back_view);
	float silver = smoothstep(.62,.95,rim)*smoothstep(.12,.92,back_view);
	return vec3(1.18, 1.00, .35) * glow * .76 + vec3(.53,.41,.16)*silver;
}

// Follow the height of the spray, not the viewer. Darker inner layers stay
// cool while young outer leaves pick up the colour of the sun.
vec3 woodland_leaf(vec3 pigment, float pulp, float height, float day) {
	float opening=smoothstep(.20,.87,height*.72+pulp*.43);
	float vein=smoothstep(.49,.82,pulp);
	vec3 stain=mix(vec3(.55,.74,.78),vec3(.96,1.02,.77),opening);
	vec3 tips=vec3(.094,.078,.012)*vein*opening*day;
	vec3 leaf=pigment*stain+tips;
	float y=dot(leaf,vec3(.24,.65,.11));
	return mix(leaf,vec3(y),.115)*mix(vec3(.76,.88,.96),vec3(.895,.895,.85),opening);
}

// Relief from the same filtered bark sample. The bounded slope avoids
// sparkling on grazing silhouettes when the camera flies past a branch.
vec3 bark_normal(vec3 n, vec3 p, float h) {
	vec3 dx=dFdx(p), dy=dFdy(p);
	vec3 u=cross(dy,n), v=cross(n,dx);
	float det=dot(dx,u);
	vec3 slope=(dFdx(h)*u+dFdy(h)*v)*sign(det)/max(abs(det),.000001);
	return normalize(n-slope*inversesqrt(1.+dot(slope,slope)*6.));
}
