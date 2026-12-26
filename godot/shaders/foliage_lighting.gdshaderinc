// Three-zone Endfield botanical shading: deep cool Prussian-teal core occlusion,
// vibrant jade midtone, and warm golden-chartreuse sunlit rim & subsurface leaf glow.
float woodland_diffuse(float facing) {
	return .07 + .48 * smoothstep(-.18, .20, facing)
		+ .42 * smoothstep(.28, .68, facing);
}

vec3 woodland_transmission(float facing, float back_view, float rim) {
	float through = smoothstep(.02, .72, -facing);
	float edge = smoothstep(.04, .62, rim);
	float glow = through * (.38+.62*edge) * smoothstep(-.26, .74, back_view);
	float silver = smoothstep(.56,.94,rim)*smoothstep(.08,.92,back_view);
	return vec3(1.52, 1.24, .36) * glow * .96 + vec3(.72,.56,.24)*silver;
}

// Follow the height of the spray, not the viewer. Darker inner layers stay
// cool Prussian-teal while young outer leaves pick up warm golden sunlight.
vec3 woodland_leaf(vec3 pigment, float pulp, float height, float day) {
	float opening=smoothstep(.18,.86,height*.72+pulp*.44);
	float vein=smoothstep(.46,.82,pulp);
	vec3 stain=mix(vec3(.32,.58,.72),vec3(1.08,1.12,.72),opening);
	vec3 tips=vec3(.148,.116,.018)*vein*opening*day;
	vec3 leaf=pigment*stain+tips;
	float y=dot(leaf,vec3(.24,.65,.11));
	return mix(leaf,vec3(y),.06)*mix(vec3(.64,.82,.96),vec3(.98,.96,.84),opening);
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
