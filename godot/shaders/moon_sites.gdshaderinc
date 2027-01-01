// Match MoonSites. The original bamboo height mesh sits in a recessed bed.
vec2 moon_local(vec2 world) {
	vec2 d=world-vec2(-145.,2386.);
	return vec2(-.866025404*d.x+.5*d.y,-.5*d.x-.866025404*d.y);
}
float precinct_height(vec2 p,float base) {
	if (p.y>3200.) {
		vec2 edge=abs(p-vec2(-1590.,3668.))-vec2(204.,168.);
		float rim=max(edge.x,edge.y);
		float bed=mix(243.,267.-.065*(p.y-3668.),smoothstep(-10.,-.1,rim));
		return mix(bed,base,smoothstep(12.,270.,rim));
	}
	vec2 t=abs(p-vec2(-2295.,-1410.))-vec2(57.,80.);
	if(max(t.x,t.y)<90.) return mix(29.927,base,smoothstep(0.,90.,max(t.x,t.y)));
	vec2 q=abs(moon_local(p)-vec2(0.,27.))-vec2(90.,97.);
	float edge=max(q.x,q.y);
	float bank=mix(148.,156.,smoothstep(-13.,-1.,edge));
	return mix(bank,base,smoothstep(12.,148.,edge));
}
float bamboo_path(float z) {
	float t=clamp((z-1095.)/707.,0.,1.);
	if(z>1095.)return mix(5.315,-305.,t)+29.*sin(6.283185*t);
	if(z>=124.)return -14.+42.*sin((z-124.)*.014)+22.*sin((z-124.)*.025);
	if(z>110.)return mix(-9.,-14.,(z-110.)/14.);
	if(z>92.)return mix(1.,-9.,(z-92.)/18.);
	if(z>75.)return mix(-4.,1.,(z-75.)/17.);
	if(z>62.)return mix(-7.,-4.,(z-62.)/13.);
	if(z>51.)return mix(-4.,-7.,(z-51.)/11.);
	if(z>38.)return mix(6.,-4.,(z-38.)/13.);
	return mix(11.,6.,clamp((z-27.)/11.,0.,1.));
}
