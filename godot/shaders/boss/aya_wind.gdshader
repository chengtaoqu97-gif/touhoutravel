shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;
global uniform vec3 genso_player_core;
global uniform vec3 genso_battle_axis;
global uniform float genso_focus_weight;
// Each batch shares one mesh and material. x = motif, y = phase, z = opacity.
varying flat vec4 style;
varying flat float read_focus;
varying flat float passed_plane;
void vertex(){
	style=INSTANCE_CUSTOM;
	vec3 world_center = MODEL_MATRIX[3].xyz;
	vec3 rel = world_center - genso_player_core;
	float signed_depth = dot(rel, genso_battle_axis);
	float lateral = length(rel - genso_battle_axis * signed_depth);
	read_focus = (1.0 - smoothstep(2.2, 7.8, lateral)) * smoothstep(-0.7, 1.4, signed_depth) * (1.0 - smoothstep(18.0, 34.0, signed_depth));
	passed_plane = smoothstep(-0.4, -3.4, signed_depth);
	// Round bullets, leaves and distant crows face the spectator. Blades and rails
	// keep their world-space basis so the visible arc stays on the hit segments.
	if(style.x<0.5 || (style.x>1.5 && style.x<8.5 && abs(style.x-7.)>.5)){
		vec3 x=MODEL_MATRIX[0].xyz;
		vec3 y=MODEL_MATRIX[1].xyz;
		float a=style.y;
		vec2 p=VERTEX.xy*vec2(length(x),length(y));
		p=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*p;
		POSITION=PROJECTION_MATRIX*(VIEW_MATRIX*vec4(MODEL_MATRIX[3].xyz,1.)+vec4(p,0.,0.));
	} else {
		POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.);
	}
}
void fragment(){
	vec2 q=(UV-0.5)*vec2(2.,-2.);
	float t=TIME;
	float id=style.x;
	float a=1.;
	vec3 ink=vec3(0.06,0.12,0.20);
	vec3 ice=vec3(0.25,0.96,1.);
	vec3 gold=vec3(1.,0.68,0.20);
	vec3 c=ice;
	float r=length(q);
	float d=r;
	if(id>12.5){
		// A band of moving vapour on the inside of the circular airspace.
		float h=UV.y;
		float u=UV.x*6.2831853;
		float e=sin(u*4.+h*10.+t)*0.18+sin(u*8.-t*1.25)*0.11;
		float w=fract(6.*h+e+t*.17);
		float f=1.-smoothstep(.0,.042,abs(w-.53));
		float filigree=pow(max(0.,cos(u*24.+h*13.-t*2.)),14.);
		c=mix(vec3(.17,.65,.74),vec3(.85,1.,1.),f+filigree*.3);
		a=(.065+f*.43+filigree*.08+.10*w*w)*smoothstep(0.,.08,h)*smoothstep(0.,.14,1.-h);
	} else if(id>11.5){
		float u=UV.x*6.2831853;
		float v=UV.y;
		float swirl=u*3.+t*10.+v*22.+style.y;
		float jet=pow(max(cos(swirl+sin(v*19.+t)*.7),0.),6.);
		float band=pow(max(cos(u*2.+v*58.+t*13.),0.),9.);
		c=mix(vec3(.02,.62,.70),vec3(.90,1.35,1.44),jet+.6*band);
		float wisp=pow(max(0.,cos(u*5.+v*92.+t*18.)),18.);
		a=(.048+.55*jet+.19*band+.27*wisp)*smoothstep(0.,.11,min(v,1.-v));
		a*=.8+.2*sin(41.*v+style.y+t*5.);
	} else if(id>10.5){
		float w=abs(q.x);
		float streak=fract(UV.y*10.-t*4.);
		c=mix(gold,vec3(1.4,1.4,1.),1.-w);
		a=(1.-smoothstep(.3,1.,w))*(.72+.28*streak);
	} else if(id>9.5){
		float w=abs(q.x);
		float f=fract(UV.y*12.-t*5.-w*.28);
		c=mix(ice,vec3(1.6,1.33,.5),smoothstep(.45,.85,w));
		a=.12+(.86-.64*smoothstep(.0,.13,w))*(1.-smoothstep(.05,.13,w))+.69*smoothstep(.63,.8,w)+.38*smoothstep(.75,.93,f);
		a*=1.-smoothstep(.83,1.,w);
	} else if(id>8.5){
		d=abs(r-.81);
		c=mix(ice,gold,step(.55,fract(atan(q.y,q.x)*1.91+t*1.8)));
		a=(1.-smoothstep(.02,.1,d))+.19*(1.-smoothstep(.0,.8,d));
	} else if(id>7.5){
		c=mix(ice,gold,style.w);
		a=(1.-smoothstep(.02,.15,abs(r-.72)))*.85+.22*(1.-smoothstep(0.,.7,r));
	} else if(id>6.5){
		float x=abs(q.x);
		float spine=.08+.6*x-.68*pow(x,5.);
		float wing=abs(q.y-spine)-.3*(1.-x)+.12*sin(35.*x+q.y*4.);
		float body=length((q+vec2(0.,.08))*vec2(3.7,1.))-.74;
		float edge=min(wing,body);
		c=mix(vec3(.07,.42,.54),ice, smoothstep(-.18,0.,edge));
		a=1.-smoothstep(-.03,.065,edge);
	} else if(id>5.5 || id<.5){
		float theta=atan(q.x,q.y);
		float tips=pow(max(0.,.5+.5*cos(theta*8.)),1.7);
		tips*=1.-smoothstep(1.70,2.73,abs(theta));
		float s=abs(theta);
		float edge=.41+.55*tips-.32*smoothstep(.15,2.9,s)+.034*sin(38.*s);
		float stem=max(abs(q.x)-.025,abs(q.y+.45)-.46);
		float leaf=min(r-edge,stem);
		c=mix(vec3(.61,.008,.03),vec3(1.32,.19,.026),.5+.48*q.y);
		c=mix(c,vec3(1.3,1.,.55),max(0.,1.-r*2.6)+tips*.09);
		a=1.-smoothstep(-.025,.02,leaf);
		if(id<.5){
			c=mix(ink,c,1.-smoothstep(-.075,-.035,leaf));
			a=max(a,.35*max(0.,1.-r));
		}
	} else if(id>3.5 && id<4.5){
		float x=abs(q.x);
		float wing=abs(q.y-.23*sin(4.*x)-x*.26*sin(17.*t))-.26*(1.-x);
		d=min(length(q*vec2(4.,1.9))-.7,wing);
		a=1.-smoothstep(.01,.075,d);
		c=mix(vec3(.055,.035,.15),ice,smoothstep(-.075,.045,d));
		c+=gold*(1.-smoothstep(.04,.14,r));
	} else {
		if(id<1.5){
			float x=abs(q.x);
			float curve=.42-.60*(max(0.,x-.5)*1.5+min(.5,x)*.5);
			d=abs(q.y-curve)/(.39-.22*x)+pow(x,12.);
		} else if(id<2.5){
			d=abs(q.x)*1.7+abs(q.y)*1.08;
		}
		vec3 tint=id<1.5?ice:(id<2.5?vec3(.25,.88,1.):(id<3.5?vec3(.14,.93,.55):gold));
		c=mix(tint,vec3(1.6 + 0.25 * read_focus),1.-smoothstep(.03,.54,d));
		c=mix(c,ink,smoothstep(.58,.75,d));
		a=1.-smoothstep(.79,.9,d);
	}
	if(id<5.5){
		float clarify = mix(0.88, 1.15 + 0.15 * genso_focus_weight, read_focus);
		c *= clarify * mix(1.0, 0.78, passed_plane);
		a *= mix(1.0, 0.68, passed_plane);
	}
	ALBEDO=c;
	ALPHA=clamp(a*style.z,0.,1.);
}
