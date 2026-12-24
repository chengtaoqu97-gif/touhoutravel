shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

// Shared 60-face axial gemstone, morphed around the velocity axis. These
// are opaque world-space bodies: ordinary depth testing, no billboarding.
// Custom data stores the exact base radius, form, needle's axial half-length
// and the animation phase. The actual instance COLOR is its seven-color ink.
global uniform vec3 genso_player_core;
global uniform vec3 genso_battle_axis;
global uniform float genso_focus_weight;

varying flat vec4 style;
varying flat vec3 ink;
varying vec3 blank;
varying vec3 shell_normal;
varying flat float read_focus;
varying flat float passed_plane;

void vertex() {
	style = INSTANCE_CUSTOM;
	ink = COLOR.rgb;
	blank = VERTEX;
	float form = style.y;
	float r = style.x;
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	if (form > 0.5 && form < 1.5) {
		// A folded jade petal: broad crown, drawn-out stem, and vein camber.
		float taper = 0.83 + 0.25 * p.z;
		float fold = 1.0 - p.z * p.z;
		p.x *= taper;
		p.y = p.y * 0.64 + (0.26 - 0.40*abs(blank.x))*fold;
		p.z *= 1.09;
		n = normalize(vec3(n.x / taper, n.y * 1.55, n.z * 0.92));
	} else if (form > 1.5 && form < 2.5) {
		// A tapered hex-milled needle. Its axis is the same one used by the
		// analytic capsule sweep, not the camera's projected up vector.
		p.xy *= 1.0 + 0.22*abs(p.z);
		p.z *= style.z / r + 0.83;
		n.z *= (r / (style.z + 0.83*r));
	} else if (form > 2.5 && form < 3.5) {
		// The center shot carries a fluted meridian under a raised equator.
		float collar = 1.02 + 0.14*exp(-10.0*p.z*p.z);
		p.xy *= collar;
		p.z *= 0.83;
		n = normalize(vec3(n.xy * 0.95, n.z * 1.2));
	} else if (form > 3.5 && form < 4.5) {
		p.xy *= 0.85;
		p.z *= 1.09;
		n = normalize(vec3(n.xy * 1.18, n.z * 0.92));
	}
	float spin = style.w * (form > 1.5 && form < 2.5 ? 0.69 : 0.47);
	mat2 roll = mat2(vec2(cos(spin),sin(spin)),vec2(-sin(spin),cos(spin)));
	p.xy = roll * p.xy;
	n.xy = roll * n.xy;
	VERTEX = p*r;
	shell_normal = (MODELVIEW_MATRIX * vec4(n,0.0)).xyz;
	vec3 world_center = MODEL_MATRIX[3].xyz;
	vec3 rel = world_center - genso_player_core;
	float signed_depth = dot(rel, genso_battle_axis);
	float lateral = length(rel - genso_battle_axis * signed_depth);
	read_focus = (1.0 - smoothstep(2.0, 7.0, lateral)) * smoothstep(-0.7, 1.2, signed_depth) * (1.0 - smoothstep(16.0, 30.0, signed_depth));
	passed_plane = smoothstep(-0.35, -3.0, signed_depth);
}

void fragment() {
	// Reconstruct the true hard face normal after morphing, with a softer
	// inner lobe from the radial normal. Actual depth lets these shards
	// occlude each other, preserve silhouettes, and look different edge-on.
	vec3 eye = normalize(-VERTEX);
	vec3 face = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if (dot(face,eye)<0.0) { face = -face; }
	vec3 soft_normal = normalize(shell_normal);
	vec3 key = normalize((VIEW_MATRIX * vec4(-0.54,0.77,0.39,0.0)).xyz);
	vec3 half_angle = normalize(key+eye);
	float plane = dot(face,key);
	float light = mix(0.26,0.60,smoothstep(-0.48,-0.39,plane))
		+ 0.36*smoothstep(0.23,0.29,plane);
	float lobe = max(0.0,dot(soft_normal,eye));
	float lamina = pow(lobe,2.15);
	float rim = pow(1.0-clamp(lobe,0.0,1.0),2.15);
	float ink_rim = (1.0 - smoothstep(0.16, 0.38, lobe)) * smoothstep(0.04, 0.16, lobe);
	float white_core = smoothstep(0.62, 0.90, lobe) * read_focus * (1.0 - passed_plane);
	float bevel = pow(max(0.0,dot(face,half_angle)),16.0);
	float reflection = pow(max(0.0,dot(soft_normal,half_angle)),8.0);
	float grain = 0.5+0.5*sin(blank.z*10.0 + blank.x*2.8);
	float mark = 0.0;
	if (style.y > 0.5 && style.y < 1.5) {
		mark = (1.0-smoothstep(0.045,0.10,abs(blank.x))) * smoothstep(-0.89,-0.4,blank.z);
		mark *= 0.34+0.66*step(0.5,blank.y);
	} else if (style.y > 1.5 && style.y < 2.5) {
		mark = (1.0-smoothstep(0.04,0.13,abs(blank.z+0.29))) * 0.81;
		mark += smoothstep(0.64,0.91,blank.z)*0.37;
	} else if (style.y > 2.5 && style.y < 3.5) {
		mark = 1.0-smoothstep(0.055,0.15,abs(abs(blank.z)-0.31));
	}
	vec3 tint = mix(ink,vec3(0.33,0.55,0.83),0.07+0.20*rim);
	vec3 pearl = mix(ink,vec3(1.0,0.97,0.94),0.70);
	float glare_scale = mix(0.85, 1.18 + 0.20 * genso_focus_weight, read_focus) * mix(1.0, 0.65, passed_plane);
	vec3 base_albedo = tint * (light+0.26*lamina+0.095*grain)
		+ pearl * (0.62*bevel+0.19*reflection+0.23*rim+0.27*mark);
	base_albedo = mix(base_albedo, ink * 0.20, ink_rim * (0.35 + 0.45 * read_focus));
	ALBEDO = mix(base_albedo, vec3(1.35, 1.33, 1.28), white_core * 0.55);
	EMISSION = (tint * (0.26+0.48*lamina+0.19*rim+0.47*mark)
		+ pearl * (0.25*bevel+0.13*reflection) + vec3(0.52) * white_core) * glare_scale;
}
