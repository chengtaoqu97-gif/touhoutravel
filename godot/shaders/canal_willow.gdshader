shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled, ambient_light_disabled;
global uniform float genso_daylight;
global uniform float genso_dusk;
uniform sampler2D strand:repeat_disable,filter_linear_mipmap;
varying float sun;
void vertex(){
	float wind=TIME*1.57+VERTEX.x*.55+VERTEX.z*.31;
	VERTEX.x+=(.056*sin(wind)+.037*sin(2.43*wind+VERTEX.z))*UV.y;
	VERTEX.z+=.048*cos(wind*.81+VERTEX.y*.59)*UV.y;
	NORMAL=normalize(vec3(.22*sin(wind),1.,.41));
	sun=smoothstep(1.75,8.8,VERTEX.y);
}
void fragment(){
	vec4 blade=texture(strand,UV);
	float fade=smoothstep(5.,32.,-VERTEX.z);
	if (blade.a<mix(.28,.086,fade)) discard;
	vec3 tint=COLOR.rgb*mix(.835,1.14,blade.g)*mix(.75,1.09,sun);
	ALBEDO=tint*.52;
	EMISSION=tint*(vec3(.105,.138,.162)+vec3(.35,.32,.25)*genso_daylight+genso_dusk*vec3(.28,.17,.13));
}
