shader_type spatial;
render_mode unshaded, fog_disabled, depth_prepass_alpha, cull_back, world_vertex_coords;
global uniform float genso_daylight;
global uniform float genso_dusk;
global uniform float genso_dawn;
global uniform vec3 genso_sun_direction;
global uniform vec3 genso_moon_direction;
uniform float reach;
uniform float coverage;
uniform vec2 drift;
varying vec3 light_color;
varying float alpha_fade;

void vertex(){
	vec3 center=MODEL_MATRIX[3].xyz;
	vec2 delta=mod(center.xz+drift*(.72+.48*INSTANCE_CUSTOM.r)-CAMERA_POSITION_WORLD.xz+reach,2.*reach)-reach;
	VERTEX.y+=(VERTEX.y-center.y)*(.61*INSTANCE_CUSTOM.r-.19);
	VERTEX.xz+=delta+CAMERA_POSITION_WORLD.xz-center.xz;
	vec3 direction=VERTEX-CAMERA_POSITION_WORLD;
	float d=length(direction);
	alpha_fade=(1.-smoothstep(.66,1.,d/reach))*smoothstep(35.,170.,d)
		*smoothstep(0.,.045,coverage-INSTANCE_CUSTOM.g);
	vec3 light=normalize(mix(genso_moon_direction,genso_sun_direction,genso_daylight)+vec3(0,.08,0));
	vec3 normal=normalize(NORMAL);
	float lit=dot(normal,light);
	float shade=.25+.48*smoothstep(-.35,.59,lit)+.22*normal.y;
	vec3 cool=mix(vec3(.085,.115,.207),vec3(.46,.552,.695),genso_daylight);
	vec3 warm=mix(vec3(.45,.55,.77),vec3(.994,.97,.908),genso_daylight);
	cool=mix(cool,vec3(.415,.315,.455),genso_dusk*.88);
	warm=mix(warm,vec3(1.20,.54,.24),genso_dusk);
	warm=mix(warm,vec3(1.,.83,.67),genso_dawn*.68);
	float silver=pow(max(0.,1.-abs(dot(normal,normalize(direction)))),2.)*pow(max(0.,dot(light,normalize(direction))),6.);
	light_color=mix(cool,warm,clamp(shade,0.,1.))+silver*warm*.82;
}
void fragment(){
	ALBEDO=light_color;
	ALPHA=alpha_fade;
}
