shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform vec4 travel;
uniform bool submerged;
global uniform vec3 genso_rider_position;
global uniform float genso_daylight;
varying float opacity;
varying flat float bubble;

void vertex() {
	vec4 rnd=INSTANCE_CUSTOM;
	vec2 xy=VERTEX.xy;
	float span=submerged ? 13. : 29.;
	vec3 centre=CAMERA_POSITION_WORLD;
	// Positions wrap at the far edge of the volume, beyond the alpha fade.
	vec3 point=mod((rnd.xyz-.5)*span-centre+span*.5,span)-span*.5+centre;
	bubble=0.;
	float size=.012+rnd.w*.018;
	float gain=travel.w;
	if (submerged) {
		bubble=step(.74,rnd.w);
		gain=.6;
		size=.009+.02*rnd.z;
		point.y+=.24*sin(TIME*.8+rnd.y*16.);
		if (bubble>.5) {
			float age=fract(TIME*(.46+rnd.z*.22)+rnd.y);
			point=genso_rider_position+vec3(.24*(rnd.x-.5),1.18+age*2.4,.21*(rnd.y-.5));
			point+=vec3(.12*sin(age*9.+rnd.z*17.),0.,.095*cos(rnd.y*9.+age*8.));
			point-=travel.xyz*age*1.44;
			size=.017+.068*rnd.x*age;
			gain=sin(age*PI)*.91;
		}
		gain*=1.-smoothstep(-.26,0.,point.y);
	}
	vec3 local=(VIEW_MATRIX*vec4(point,1.)).xyz;
	float dist=length(local);
	vec3 offset=vec3(xy*size,0.);
	if (!submerged) {
		vec3 flow=normalize((VIEW_MATRIX*vec4(travel.xyz,0.)).xyz+vec3(.00001));
		vec2 edge=normalize(vec2(-flow.y,flow.x)+vec2(.00001));
		offset=vec3(edge*xy.x*size,0.)+flow*xy.y*(.35+rnd.w*2.1)*(.48+travel.w);
		gain*=smoothstep(.13,.42,length(local.xy)/max(.2,-local.z));
	}
	opacity=gain*smoothstep(.37,1.5,dist)*(1.-smoothstep(.26*span,.48*span,dist));
	POSITION=PROJECTION_MATRIX*vec4(local+offset,1.);
}

void fragment() {
	vec2 d=UV*2.-1.;
	float r=dot(d,d);
	float shape=1.-smoothstep(.04,1.,r);
	if (bubble>.5) {
		shape=.76*(1.-smoothstep(.06,.44,abs(r-.62)))+smoothstep(.48,.86,-d.x*.48-d.y*.76)*(1.-smoothstep(.5,1.,r));
	}
	ALBEDO=mix(vec3(.51,.76,.99),vec3(.94,.99,1.),genso_daylight);
	ALPHA=shape*opacity*(submerged ? .89 : .39);
}
