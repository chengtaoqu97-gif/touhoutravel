global uniform float genso_indoor;
global uniform vec4 genso_key_path;
vec3 hemisphere_fill(vec3 n, vec3 p, float day, vec3 pigment) {
	float facing=clamp(n.y,-1.,1.);
	vec3 sky=mix(vec3(.042,.072,.152),vec3(.068,.148,.278),day);
	vec3 horizon=mix(vec3(.064,.076,.128),vec3(.118,.132,.148),day);
	vec2 south=p.xz/vec2(750.,890.);
	vec2 north=(p.xz-vec2(-135.,-1180.))/vec2(615.,740.);
	float waterside=(1.-smoothstep(4.,40.,abs(p.y)))*(1.-smoothstep(.7744,1.7424,
		min(dot(south,south),dot(north,north))))*(1.-genso_indoor);
	vec3 ground=mix(vec3(.108,.088,.048),vec3(.042,.118,.132),waterside);
	ground=mix(ground*vec3(.48,.60,.96),ground,day);
	vec3 irradiance=mix(horizon,sky,smoothstep(0.,1.,facing));
	vec3 fill=mix(irradiance,ground,smoothstep(0.,1.,-facing));
	float up=smoothstep(-.42,.94,facing);
	float gold=genso_key_path.w*genso_key_path.z*day;
	vec3 sky_return=mix(vec3(.024,.052,.118),vec3(.058,.128,.235),day);
	vec3 earth_return=mix(vec3(.115,.072,.030)+gold*vec3(.24,.095,.018),
		vec3(.028,.168,.182),waterside);
	vec3 returned=mix(earth_return*(.36+.64*day),sky_return,up);
	// The lower hemisphere picks up warm ground light; upward-facing
	// planes retain a blue sky component even as the key crosses a ridge.
	vec3 vault=mix(vec3(.060,.087,.166),vec3(.162,.208,.223),day);
	vec3 bounce=mix(vec3(.178,.106,.060),vec3(.056,.181,.194),waterside);
	vec3 diffuse=mix(bounce*(.32+.68*day),vault,.39+.61*up);
	diffuse+=gold*vec3(.137,.072,.024)*(1.-.79*up);
	return pigment*(fill+(returned+diffuse*.71)*(1.-genso_indoor));
}
