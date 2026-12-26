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
	float envelope=1.-smoothstep(.004,.412,dot(delta,delta));
	if (envelope<=.0) {return color;}
	float radiance=0.;
	float transmittance=1.;
	for (int i=0;i<8;i++) {
		vec2 p=uv+ray*(.995-(float(i)+.12+.67*noise)*.122);
		vec3 sample_rgb=textureLod(resolved,p,0.).rgb;
		float lit=smoothstep(.47,.91,luma(sample_rgb));
		transmittance*=.59+.41*lit;
		radiance+=lit*transmittance;
	}
	vec3 sunlight=mix(vec3(1.,.87,.62),vec3(1.,.59,.31),warmth);
	float amount=solar_screen.w*envelope*radiance*.028;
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
	// Subtle split-tone in the existing post pass, washed out toward white.
	// Avoid adding a second copy of the screen or affecting the canvas HUD.
	float y=luma(color);
	// Shape the shoulder in display space. Keep the bright core of the sun
	// and separate adjacent values in white clouds, hair and painted fabric.
	float key=smoothstep(.08,.93,y);
	vec3 stock=mix(vec3(y),color,.90+.08*key);
	stock=stock*(.964+.089*key)+vec3(.003,.008,.016)*(1.-key);
	stock-=max(stock-.74,vec3(0.))*.14;
	color=mix(color,stock,genso_visual_quality);
	float shadow_grade=(1.0-smoothstep(.10,.56,y))*smoothstep(.015,.12,y);
	float highlight_grade=smoothstep(.44,.84,y)*(1.0-smoothstep(.91,1.0,y));
	color+=genso_visual_quality*(shadow_grade*vec3(-.011,.006,.020)
		+highlight_grade*warmth*vec3(.026,.010,-.012));
	COLOR=vec4(clamp(color*(1.-.066*corner)+(threshold-.5)/255.0,0.0,1.0),1.0);
}
