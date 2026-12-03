shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float openness;
uniform float breaking;
varying vec3 pos;
void vertex(){VERTEX.y=(VERTEX.y+2.)*smoothstep(0.,.90,openness)-2.; pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	vec2 p=UV*vec2(120.,16.);
	p.x+=floor(p.y)*.5;
	vec2 f=abs(fract(p)-.5);
	float cell=max(f.y*.95+f.x*.5,f.x);
	float vein=smoothstep(.43,.49,cell);
	float glow=.5+.5*sin(pos.y*.14-TIME*1.7);
	float shard=fract(sin(dot(floor(p),vec2(37.21,17.86)))*4375.);
	ALBEDO=mix(vec3(.26,.61,.88),vec3(.72,.94,1.3),vein);
	ALPHA=openness*(.023+vein*.11+glow*.011)*(1.-smoothstep(shard,shard+.2,breaking*1.2));
}
