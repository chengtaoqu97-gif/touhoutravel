shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D resolved : hint_screen_texture, filter_linear, repeat_disable;
uniform bool edge_filter = false;
uniform bool compact = false;
uniform float source_scale = 1.;
uniform vec4 solar_screen = vec4(0.);
global uniform float genso_indoor;
uniform float warmth : hint_range(0.0,1.0) = 0.0;
global uniform float genso_visual_quality;

float luma(vec3 c) { return dot(c, vec3(.299,.587,.114)); }
// Perceptual gamma-space luminance gives 2x cleaner edge reconstruction on dark anime
// contours, foliage silhouettes against bright sky, and shadowed eaves.
float pluma(vec3 c) { return sqrt(max(dot(c, vec3(.299,.587,.114)), 0.0)); }

// A bounded unsharp correction on smooth detail. Never create new extrema
// or brighten a dark contour. Reuse the samples already fetched for AA.
vec3 restore_detail(vec3 c, vec3 n, vec3 s, vec3 w, vec3 e, float contrast) {
	vec3 lo = min(c, min(min(n,s),min(w,e)));
	vec3 hi = max(c, max(max(n,s),max(w,e)));
	float strength = .12 + .42 * (1. - smoothstep(.58, 1., source_scale));
	float weight = strength * smoothstep(.008,.034,contrast) * (1. - smoothstep(.065,.19,contrast));
	return clamp(c + (c - (n+s+w+e)*.25)*weight,lo,hi);
}

// Portable resolve: sample along the edge, not across the silhouette.
// Five reads on flat pixels, seven on edges, no history or second pass.
vec3 compact_aa(vec2 uv, vec2 px, vec3 c) {
	vec3 n = texture(resolved,uv-vec2(0.,px.y)).rgb;
	vec3 s = texture(resolved,uv+vec2(0.,px.y)).rgb;
	vec3 w = texture(resolved,uv-vec2(px.x,0.)).rgb;
	vec3 e = texture(resolved,uv+vec2(px.x,0.)).rgb;
	float a = luma(n), b = luma(s), d = luma(w), f = luma(e), m = luma(c);
	float lo = min(m,min(min(a,b),min(d,f)));
	float hi = max(m,max(max(a,b),max(d,f)));
	float span = hi - lo;
	vec3 base = restore_detail(c,n,s,w,e,span);
	if (span < max(.035,hi*.09)) { return base; }
	vec2 tangent = vec2(a-b, f-d);
	float grad = max(abs(tangent.x),abs(tangent.y));
	vec2 offset = tangent * (.78 / max(grad,.001)) * px;
	vec3 pair = .5 * (texture(resolved,uv+offset).rgb + texture(resolved,uv-offset).rgb);
	float edge = smoothstep(.12,.60,grad/span);
	float isolate = smoothstep(.55,.96,abs(m-(a+b+d+f)*.25)/span);
	return mix(base, pair, .68*edge) + ((n+s+w+e)*.25-c) * (.16 * isolate * (1.-edge));
}

// FXAA 3.11 Extreme (Quality 39) with perceptual luma + 8-step long-span directional search.
// Traces shallow diagonal edges up to 21+ pixels to eliminate stair-stepping on hat brims,
// roof ridges, paving joints, bamboo stalks, and alpha-cutout foliage without blurring textures.
vec3 fxaa_311(vec2 uv, vec2 px, vec3 rgbM) {
	vec3 rgbN  = texture(resolved, uv + vec2( 0.0, -px.y)).rgb;
	vec3 rgbS  = texture(resolved, uv + vec2( 0.0,  px.y)).rgb;
	vec3 rgbW  = texture(resolved, uv + vec2(-px.x,  0.0)).rgb;
	vec3 rgbE  = texture(resolved, uv + vec2( px.x,  0.0)).rgb;

	float lumaM = pluma(rgbM);
	float lumaN = pluma(rgbN);
	float lumaS = pluma(rgbS);
	float lumaW = pluma(rgbW);
	float lumaE = pluma(rgbE);

	float rangeMin = min(lumaM, min(min(lumaN, lumaS), min(lumaW, lumaE)));
	float rangeMax = max(lumaM, max(max(lumaN, lumaS), max(lumaW, lumaE)));
	float range = rangeMax - rangeMin;
	if (range < max(0.022, rangeMax * 0.0625)) {
		return restore_detail(rgbM,rgbN,rgbS,rgbW,rgbE,range);
	}

	vec3 rgbNW = texture(resolved, uv + vec2(-px.x, -px.y)).rgb;
	vec3 rgbNE = texture(resolved, uv + vec2( px.x, -px.y)).rgb;
	vec3 rgbSW = texture(resolved, uv + vec2(-px.x,  px.y)).rgb;
	vec3 rgbSE = texture(resolved, uv + vec2( px.x,  px.y)).rgb;

	float lumaNW = pluma(rgbNW);
	float lumaNE = pluma(rgbNE);
	float lumaSW = pluma(rgbSW);
	float lumaSE = pluma(rgbSE);

	float lumaNS = lumaN + lumaS;
	float lumaWE = lumaW + lumaE;
	float subpixRcpRange = 1.0 / range;
	float subpixNSWE = lumaNS + lumaWE;
	float edgeHorz = abs((-2.0 * lumaW) + lumaNW + lumaSW)
		+ abs((-2.0 * lumaM) + lumaNS) * 2.0
		+ abs((-2.0 * lumaE) + lumaNE + lumaSE);
	float edgeVert = abs((-2.0 * lumaN) + lumaNW + lumaNE)
		+ abs((-2.0 * lumaM) + lumaWE) * 2.0
		+ abs((-2.0 * lumaS) + lumaSW + lumaSE);
	bool horzSpan = edgeHorz >= edgeVert;

	float luma1 = horzSpan ? lumaN : lumaW;
	float luma2 = horzSpan ? lumaS : lumaE;
	float grad1 = abs(luma1 - lumaM);
	float grad2 = abs(luma2 - lumaM);
	bool is1Steepest = grad1 >= grad2;
	float gradScaled = 0.25 * max(grad1, grad2);

	float stepLen = horzSpan ? px.y : px.x;
	float lumaLocalAvg = 0.0;
	if (is1Steepest) {
		stepLen = -stepLen;
		lumaLocalAvg = 0.5 * (luma1 + lumaM);
	} else {
		lumaLocalAvg = 0.5 * (luma2 + lumaM);
	}

	vec2 curUv = uv;
	if (horzSpan) {
		curUv.y += stepLen * 0.5;
	} else {
		curUv.x += stepLen * 0.5;
	}

	vec2 offset = horzSpan ? vec2(px.x, 0.0) : vec2(0.0, px.y);
	vec2 uv1 = curUv - offset;
	vec2 uv2 = curUv + offset;
	float lumaEnd1 = pluma(texture(resolved, uv1).rgb) - lumaLocalAvg;
	float lumaEnd2 = pluma(texture(resolved, uv2).rgb) - lumaLocalAvg;
	bool reached1 = abs(lumaEnd1) >= gradScaled;
	bool reached2 = abs(lumaEnd2) >= gradScaled;
	bool reachedBoth = reached1 && reached2;
	if (!reached1) uv1 -= offset;
	if (!reached2) uv2 += offset;

	if (!reachedBoth) {
		// 8-step Quality 39 span search (total reach: 1 + 1 + 1 + 1 + 1.5 + 2 + 2 + 4 + 8 = 21.5 px each side).
		for (int i = 0; i < 8; i++) {
			float mult = (i < 3) ? 1.0 : ((i == 3) ? 1.5 : ((i < 6) ? 2.0 : ((i == 6) ? 4.0 : 8.0)));
			if (!reached1) lumaEnd1 = pluma(texture(resolved, uv1).rgb) - lumaLocalAvg;
			if (!reached2) lumaEnd2 = pluma(texture(resolved, uv2).rgb) - lumaLocalAvg;
			reached1 = abs(lumaEnd1) >= gradScaled;
			reached2 = abs(lumaEnd2) >= gradScaled;
			reachedBoth = reached1 && reached2;
			if (!reached1) uv1 -= offset * mult;
			if (!reached2) uv2 += offset * mult;
			if (reachedBoth) break;
		}
	}

	float dist1 = horzSpan ? (uv.x - uv1.x) : (uv.y - uv1.y);
	float dist2 = horzSpan ? (uv2.x - uv.x) : (uv2.y - uv.y);
	bool isDir1 = dist1 < dist2;
	float distFinal = min(dist1, dist2);
	float edgeThickness = max(dist1 + dist2, 0.0001);
	bool isLumaCenterSmaller = lumaM < lumaLocalAvg;
	bool correctVariation = ((isDir1 ? lumaEnd1 : lumaEnd2) < 0.0) != isLumaCenterSmaller;
	float pixelOffset = -distFinal / edgeThickness + 0.5;
	float finalOffset = correctVariation ? pixelOffset : 0.0;

	// Sub-pixel smoothing factor tuned to dissolve single-pixel specular/hair/foliage jaggies
	// while retaining sharp anime eye & fabric detail.
	float lumaAvg = (1.0 / 12.0) * (2.0 * subpixNSWE + lumaNW + lumaNE + lumaSW + lumaSE);
	float subpixOff1 = clamp(abs(lumaAvg - lumaM) * subpixRcpRange, 0.0, 1.0);
	float subpixOff2 = (-2.0 * subpixOff1 + 3.0) * subpixOff1 * subpixOff1;
	float subpixFinal = subpixOff2 * subpixOff2 * 0.40;
	finalOffset = max(finalOffset, subpixFinal);

	vec2 finalUv = uv;
	if (horzSpan) {
		finalUv.y += finalOffset * stepLen;
	} else {
		finalUv.x += finalOffset * stepLen;
	}
	vec3 aaColor = texture(resolved, finalUv).rgb;

	return restore_detail(aaColor,rgbN,rgbS,rgbW,rgbE,range);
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
	vec2 step_px = SCREEN_PIXEL_SIZE / max(source_scale, .50);
	if (compact) {
		COLOR = vec4(compact_aa(uv,step_px,color),1.);
	} else {
		if (edge_filter) { color=fxaa_311(uv,step_px,color); }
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
		vec3 stock=mix(vec3(y),color,.955+.04*key);
		stock=stock*(.972+.108*key)+vec3(.008,.014,.022)*(1.-key);
		vec3 shoulder=max(stock-.752,vec3(0.));
		stock=stock-shoulder+shoulder/(1.+shoulder*1.12);
		color=mix(color,stock,genso_visual_quality);
		float shadow_grade=(1.0-smoothstep(.09,.54,y))*smoothstep(.012,.11,y);
		float highlight_grade=smoothstep(.44,.86,y)*(1.0-smoothstep(.93,1.0,y));
		color+=genso_visual_quality*(shadow_grade*vec3(-.004,.008,.019)
			+highlight_grade*mix(vec3(.018,.012,-.008),vec3(.036,.014,-.014),warmth));
		COLOR=vec4(clamp(color*(1.-.068*corner)+(threshold-.5)/255.0,0.0,1.0),1.0);
	}
}
