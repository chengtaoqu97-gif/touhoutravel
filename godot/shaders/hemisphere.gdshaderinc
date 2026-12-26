// Small irradiance fill, evaluated from the world normal. The extra tint
// occupies existing material emission, leaving direct-light shadows intact.
global uniform float genso_indoor;
global uniform vec4 genso_key_path;
vec3 hemisphere_fill(vec3 n, vec3 p, float day, vec3 pigment) {
	float facing=clamp(n.y,-1.,1.);
	vec3 sky=mix(vec3(.090,.124,.212),vec3(.121,.181,.237),day);
	vec3 horizon=mix(vec3(.104,.109,.164),vec3(.172,.157,.132),day);
	vec2 south=p.xz/vec2(750.,890.);
	vec2 north=(p.xz-vec2(-135.,-1180.))/vec2(615.,740.);
	float waterside=(1.-smoothstep(4.,40.,abs(p.y)))*(1.-smoothstep(.7744,1.7424,
		min(dot(south,south),dot(north,north))))*(1.-genso_indoor);
	vec3 ground=mix(vec3(.149,.122,.073),vec3(.075,.136,.143),waterside);
	ground=mix(ground*vec3(.55,.65,.97),ground,day);
	vec3 irradiance=mix(horizon,sky,smoothstep(0.,1.,facing));
	vec3 fill=mix(irradiance,ground,smoothstep(0.,1.,-facing));
	// Separate sky and first ground bounce. Low angles warm verticals and
	// eaves; the lake reflects blue-green onto undersides instead of ochre.
	float up=smoothstep(-.42,.94,facing);
	float gold=genso_key_path.w*genso_key_path.z*day;
	vec3 sky_return=mix(vec3(.035,.065,.128),vec3(.073,.134,.212),day);
	vec3 earth_return=mix(vec3(.151,.092,.043)+gold*vec3(.26,.096,.016),
		vec3(.039,.193,.202),waterside);
	vec3 returned=mix(earth_return*(.39+.61*day),sky_return,up);
	return pigment*(fill+returned*(1.-genso_indoor));
}
