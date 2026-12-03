shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never, skip_vertex_transform;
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
	float kind=round(ice.r*5.);
	float size=min(max(.025,-centre.z*.09),max(.31,min(.68,-centre.z*.0045)));
	if(kind==0. || kind==4. || kind==5.){
		centre.xy+=size*(side*VERTEX.x*.76+forward*VERTEX.y*(1.15+speed*.9));
	}else{centre.xy+=size*VERTEX.xy*1.6;}
	VERTEX=centre;
}
void fragment(){
	vec2 p=(UV-.5)*2.;
	float kind=round(ice.r*5.);
	float r=length(p);
	float a=atan(p.y,p.x)+ice.g*6.28+TIME*.55;
	float d=abs(p.x)+abs(p.y);
	vec3 tint=vec3(.23,.76,1.);
	if(kind==1.){d=max(r,abs(sin(a*3.))*r*3.6); tint=vec3(.61,.86,1.);}
	if(kind==2. || kind==3.){d=r; tint=kind==3.?vec3(.97):.65+.32*cos(ice.g*6.28+vec3(0.,2.1,4.2));}
	if(kind==4.){tint=vec3(.66,.88,1.);}
	float tail=(kind==4. || kind==5.) ? smoothstep(.03,.88,p.y)*(1.-smoothstep(.03,.48,abs(p.x))) : 0.;
	if(d>.98 && tail<.03){discard;}
	vec3 facet=mix(tint,vec3(1.6),1.-smoothstep(.05,.62,d+.19*p.x));
	ALBEDO=mix(mix(facet,vec3(.085,.18,.38),smoothstep(.69,.89,d)),tint,tail);
	ALPHA=max(1.-smoothstep(.87,.98,d),.32*tail);
}
