shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D resolved : hint_screen_texture, filter_linear, repeat_disable;
uniform bool edge_filter = false;
uniform vec4 solar_screen = vec4(0.);
global uniform float genso_indoor;
uniform float warmth : hint_range(0.0,1.0) = 0.0;
global uniform float genso_visual_quality;

float luma(vec3 c) { return dot(c, vec3(.299,.587,.114)); }

// Quad derivatives detect high-contrast edges with the centre fetch alone.
// Only an edge pays for the two directional bilinear taps. Flat mist and
// open water stay at one scene sample and retain their display resolution.
vec3 smooth_edge(vec2 uv, vec2 px, vec3 center) {
	float c=luma(center);
	vec2 gradient=vec2(dFdx(c),dFdy(c));
	float contrast=max(abs(gradient.x),abs(gradient.y));
	if (contrast < max(.036,c*.105)) { return center; }
	vec2 along=vec2(-gradient.y,gradient.x)/max(.001,contrast);
	vec2 offset=along*px*.68;
	vec3 pair=.5*(texture(resolved,uv-offset).rgb+texture(resolved,uv+offset).rgb);
	return mix(center,pair,.65);
}

float bayer2(ivec2 v) { return float(((v.x ^ v.y) << 1) + v.y); }

// Screen-space single scattering. Only run inside the projected solar
// cone on high desktop. An occluded sample extinguishes light further
// along that ray. No additional framebuffer or mip chain.
vec3 sun_scatter(vec2 uv,vec3 color,float noise) {
	vec2 ray=solar_screen.xy-uv;
	vec2 delta=vec2(ray.x*solar_screen.z,ray.y);
	float envelope=1.-smoothstep(.003,.48,dot(delta,delta));
	if (envelope<=.0) {return color;}
	float radiance=0.;
	float transmittance=1.;
	for (int i=0;i<12;i++) {
		vec2 p=uv+ray*(.995-(float(i)+.12+.72*noise)*.082);
		vec3 sample_rgb=textureLod(resolved,clamp(p,vec2(.001),vec2(.999)),0.).rgb;
		float lit=smoothstep(.45,.90,luma(sample_rgb));
		transmittance*=.66+.34*lit;
		radiance+=lit*transmittance;
	}
	vec3 sunlight=mix(vec3(1.06,.89,.60),vec3(1.08,.59,.29),warmth);
	float amount=solar_screen.w*envelope*radiance*.026;
	return color+sunlight*amount*(1.-color);
}

void fragment() {
	vec2 uv=SCREEN_UV;
	vec3 color=texture(resolved,uv).rgb;
	if (edge_filter) { color=smooth_edge(uv,SCREEN_PIXEL_SIZE,color); }
	vec2 field=2.0*uv-1.0;
	float corner=smoothstep(.30,1.92,dot(field,field));
	ivec2 pixel=ivec2(FRAGCOORD.xy);
	float threshold=(4.0*bayer2(pixel & ivec2(1))+bayer2((pixel >> ivec2(1)) & ivec2(1))+.5)/16.0;
	if (solar_screen.w>.001 && genso_indoor<.5) {
		color=sun_scatter(uv,color,threshold);
	}
	// Crisp Endfield S-curve split-tone: deep cool-teal shadows, rich golden sunlit peaks.
	float y=luma(color);
	float key=smoothstep(.06,.92,y);
	vec3 stock=mix(vec3(y),color,.945+.04*key);
	stock=stock*(.969+.106*key)+vec3(.008,.014,.023)*(1.-key);
	vec3 shoulder=max(stock-.748,vec3(0.));
	stock=stock-shoulder+shoulder/(1.+shoulder*1.13);
	color=mix(color,stock,genso_visual_quality);
	float shadow_grade=(1.0-smoothstep(.09,.54,y))*smoothstep(.012,.11,y);
	float highlight_grade=smoothstep(.44,.86,y)*(1.0-smoothstep(.93,1.0,y));
	color+=genso_visual_quality*(shadow_grade*vec3(-.004,.008,.019)
		+highlight_grade*mix(vec3(.018,.012,-.008),vec3(.036,.014,-.014),warmth));
	COLOR=vec4(clamp(color*(1.-.072*corner)+(threshold-.5)/255.0,0.0,1.0),1.0);
}
