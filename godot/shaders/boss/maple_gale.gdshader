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
		float e2=abs(y+.18*taper)/taper;
		float filament=sin(21.*q.x-28.*TIME+8.*y)*.5+.5;
		float arc2=1.-smoothstep(.02,.10,e2);
		c=mix(red*1.25,mint*1.28,smoothstep(-.065,.065,y));
		c=mix(c,gold*1.35,arc2*.52);
		c=mix(c,snow*1.22,1.-smoothstep(.016,.11,e));
		a=1.-smoothstep(.075,.20,e)+.55*(1.-smoothstep(.08,.56,e))+.48*arc2;
		a+=.62*(1.-smoothstep(.005,.055,abs(e-.21-filament*.06)));
		a*=smoothstep(.0,.16,taper);
	} else if(motif.x<1.5){
		float theta=atan(q.x,q.y);
		float tips=pow(.5+.5*cos(8.*theta),1.5)*(1.-smoothstep(1.72,2.68,abs(theta)));
		float edge=.4+.58*tips-.3*smoothstep(.18,2.8,abs(theta));
		float d=min(r-edge,max(abs(q.x)-.035,abs(q.y+.45)-.46));
		c=mix(red*1.35,gold*1.45,1.-smoothstep(.0,.52,r));
		c=mix(c,snow,exp(-max(0.,r)*5.)*.42);
		a=max(1.-smoothstep(-.035,.02,d),.32*exp(-max(0.,d)*6.));
	} else if(motif.x<2.5){
		float x=q.x-.24*q.y*q.y;
		float w=.65*sqrt(max(0.,1.-pow(abs((q.y-.11)/.86),2.)))*(.86-.28*q.y);
		float stripe=fract((q.y-abs(x)*.52)*10.);
		float dist=abs(x)-w+smoothstep(.82,1.,stripe)*.17;
		float spine=max(abs(x)-.026,abs(q.y)-.95);
		c=mix(vec3(.04,.06,.16),vec3(.16,.44,.52),stripe*.58+max(x,0.));
		c=mix(c,mint*1.25,smoothstep(-.09,.0,dist));
		c=mix(c,gold*1.35,1.-smoothstep(-.01,.018,spine));
		a=(1.-smoothstep(-.025,.002,dist))*step(.01,w);
		a=max(a,1.-smoothstep(-.01,.01,spine));
		if(a<.1){ c=mint*1.15; a=.42*(1.-smoothstep(0.,.40,max(0.,abs(x)-w)))*(1.-smoothstep(.63,1.,abs(q.y))); }
	} else {
		float arc=cos(atan(q.y,q.x)*8.);
		c=mix(mint*1.28,gold*1.35,smoothstep(.08,.90,arc));
		a=.30*(1.-r)+1.-smoothstep(.008,.052,abs(r-.82));
		a+=.72*(1.-smoothstep(.012,.042,abs(r-.58-.18*arc)));
		a+=.45*(1.-smoothstep(.010,.032,abs(r-.34+.08*arc)));
	}
	ALBEDO=c;
	ALPHA=clamp(a,0.,1.)*motif.y;
}
