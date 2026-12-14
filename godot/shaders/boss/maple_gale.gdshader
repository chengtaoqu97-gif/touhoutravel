shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled;
varying flat vec2 motif;
void vertex(){ motif=INSTANCE_CUSTOM.xy; }
void fragment(){
	vec2 q=(UV-.5)*vec2(2.,-2.);
	float r=length(q);
	vec3 mint=vec3(.14,1.16,1.03);
	vec3 snow=vec3(1.38,1.54,1.55);
	vec3 red=vec3(1.42,.13,.035);
	vec3 gold=vec3(1.4,.91,.27);
	vec3 c=mint;
	float a=0.;
	if(motif.x<.5){
		float y=q.y-.49+1.10*q.x*q.x;
		float taper=max(.03,1.-q.x*q.x);
		float e=abs(y)/taper;
		float filament=sin(19.*q.x-22.*TIME+8.*y)*.5+.5;
		c=mix(red,mint,smoothstep(-.065,.065,y));
		c=mix(c,snow,1.-smoothstep(.015,.092,e));
		a=1.-smoothstep(.07,.17,e)+.40*(1.-smoothstep(.08,.51,e));
		a+=.51*(1.-smoothstep(.006,.048,abs(e-.205-filament*.05)));
		a*=smoothstep(.0,.16,taper);
	} else if(motif.x<1.5){
		float theta=atan(q.x,q.y);
		float tips=pow(.5+.5*cos(8.*theta),1.6)*(1.-smoothstep(1.72,2.68,abs(theta)));
		float edge=.4+.57*tips-.3*smoothstep(.18,2.8,abs(theta));
		float d=min(r-edge,max(abs(q.x)-.035,abs(q.y+.45)-.46));
		c=mix(red,gold,1.-smoothstep(.0,.48,r));
		a=1.-smoothstep(-.035,.02,d);
	} else if(motif.x<2.5){
		float x=q.x-.24*q.y*q.y;
		float w=.65*sqrt(max(0.,1.-pow(abs((q.y-.11)/.86),2.)))*(.86-.28*q.y);
		float stripe=fract((q.y-abs(x)*.52)*10.);
		float dist=abs(x)-w+smoothstep(.82,1.,stripe)*.17;
		float spine=max(abs(x)-.026,abs(q.y)-.95);
		c=mix(vec3(.035,.04,.11),vec3(.13,.34,.40),stripe*.54+max(x,0.));
		c=mix(c,mint,smoothstep(-.08,.0,dist));
		c=mix(c,gold,1.-smoothstep(-.01,.015,spine));
		a=(1.-smoothstep(-.025,.002,dist))*step(.01,w);
		a=max(a,1.-smoothstep(-.01,.01,spine));
		if(a<.1){ c=mint; a=.35*(1.-smoothstep(0.,.36,max(0.,abs(x)-w)))*(1.-smoothstep(.63,1.,abs(q.y))); }
	} else {
		float arc=cos(atan(q.y,q.x)*8.);
		c=mix(mint,gold,smoothstep(.1,.93,arc));
		a=.23*(1.-r)+1.-smoothstep(.008,.04,abs(r-.82));
		a+=.64*(1.-smoothstep(.012,.03,abs(r-.58-.18*arc)));
	}
	ALBEDO=c;
	ALPHA=clamp(a,0.,1.)*motif.y;
}
