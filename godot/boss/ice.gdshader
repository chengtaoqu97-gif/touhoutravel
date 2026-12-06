shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, skip_vertex_transform;
// Touhou-style danmaku. Every bullet is a white core, a coloured body, a deeper rim
// and a soft halo, so it stays legible against both bright sky and dark water.
// kind: 0 rice(Cirno) 1 crystal(Cirno) 2 medium orb(rainbow) 3 frozen orb 4 hail rice
//       5 player ice needle 6-12 small orbs (red blue green gold purple pearl indigo)
//       13 large orb 14 player moon bolt
uniform int family;
varying flat vec4 ice;

void vertex(){
	ice=INSTANCE_CUSTOM;
	vec3 centre=(VIEW_MATRIX*MODEL_MATRIX[3]).xyz;
	vec2 axis=(VIEW_MATRIX*vec4(MODEL_MATRIX[2].xyz,0.)).xy;
	float speed=length(axis);
	vec2 forward=axis/max(speed,.001);
	if(speed<.01){forward=vec2(0.,1.);}
	vec2 side=vec2(forward.y,-forward.x);
	float kind=round(ice.r*15.);
	float size=min(max(.025,-centre.z*.09),max(.31,min(.68,-centre.z*.0045)));
	if(kind==14.){centre.xy+=size*(side*VERTEX.x*2.1+forward*VERTEX.y*3.8);}
	else if(kind==0. || kind==4. || kind==5.){
		// Rice grains lengthen a little with screen-space speed, never below 2.1:1.
		float len=2.1+speed*.55;
		centre.xy+=size*1.05*(side*VERTEX.x+forward*VERTEX.y*len);
	}else if(kind==1.){
		centre.xy+=size*1.2*(side*VERTEX.x+forward*VERTEX.y*1.8);
	}else if(kind==13.){centre.xy+=size*VERTEX.xy*3.6;}
	else if(kind==2. || kind==3.){centre.xy+=size*VERTEX.xy*2.15;}
	else{centre.xy+=size*VERTEX.xy*1.55;}
	VERTEX=centre;
}

vec3 palette(float kind, float seed){
	if(kind==0. || kind==4.) return vec3(.20,.62,1.);
	if(kind==1.) return vec3(.36,.80,1.);
	if(kind==2.){
		// Perfect Freeze: the seven danmaku colours, picked per bullet.
		float k=floor(seed*7.);
		if(k<1.) return vec3(1.,.16,.20);
		if(k<2.) return vec3(1.,.55,.10);
		if(k<3.) return vec3(1.,.86,.12);
		if(k<4.) return vec3(.20,.90,.35);
		if(k<5.) return vec3(.20,.78,1.);
		if(k<6.) return vec3(.22,.36,1.);
		return vec3(.72,.26,1.);
	}
	if(kind==3.) return vec3(.80,.88,.96);
	if(kind==5.) return vec3(.42,.95,1.);
	if(kind==6.) return vec3(1.,.14,.18);
	if(kind==7.) return vec3(.18,.48,1.);
	if(kind==8.) return vec3(.18,.92,.42);
	if(kind==9.) return vec3(1.,.78,.12);
	if(kind==10.) return vec3(.70,.24,1.);
	if(kind==11.) return vec3(.78,.86,1.);
	if(kind==12.) return vec3(.30,.26,.92);
	if(kind==13.) return vec3(.22,.44,1.);
	return vec3(.62,.32,1.);
}

void fragment(){
	vec2 p=(UV-.5)*2.;
	float kind=round(ice.r*15.);
	vec3 tint=palette(kind,ice.g);
	// d: 0 centre, .72 body edge, 1 end of halo.
	float d=length(p);
	float core=.34;
	float tail=0.;
	if(kind==0. || kind==4. || kind==5.){
		// Rice: a pointed ellipse along the direction of travel.
		d=length(vec2(p.x*1.55,p.y))*(1.+.22*abs(p.y));
		core=.30;
	}else if(kind==1.){
		// Crystal bullet: a long rhombus pointing along its travel.
		d=(abs(p.x)*1.55+abs(p.y)*.86)*1.02;
		core=.30;
	}else if(kind==13.){
		core=.52;
	}else if(kind==2. || kind==3.){
		core=.46;
	}else if(kind==14.){
		vec2 orb=vec2(p.x,(p.y+.44)*1.65);
		d=length(orb)*1.37;
		tail=.78*smoothstep(-.28,.05,p.y)*(1.-smoothstep(.0,.37,abs(p.x)))*(1.-smoothstep(.23,.95,p.y))*(.52+.48*cos(p.y*25.-TIME*19.));
		core=.40;
	}
	float edge=.72;
	float aa=max(fwidth(d),.01);
	float body=1.-smoothstep(edge-aa,edge+aa,d);
	float halo=(1.-smoothstep(edge,.94,d))*((kind==2.||kind==3.)?.30:.45);
	float white=1.-smoothstep(core-.06,core+.10,d);
	// The rim darkens towards the outline for contrast on white clouds.
	float rim=smoothstep(edge-.16,edge,d);
	vec3 body_col=mix(mix(tint*1.05,tint*.58,rim),vec3(1.25),white);
	if(kind==3.) body_col=mix(mix(vec3(.70,.82,.95),vec3(.30,.48,.72),rim),vec3(1.3),white);
	vec3 col=mix(tint*1.25,body_col,body);
	float a=max(body,halo*(1.-body));
	if(tail>.03){col=mix(col,tint*1.4,tail*(1.-body)); a=max(a,.45*tail);}
	if(a<.02){discard;}
	ALBEDO=col;
	ALPHA=a;
}
