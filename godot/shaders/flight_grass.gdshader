shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/meadow_pigment.gdshaderinc"
#include "res://shaders/combat/spark_field.gdshaderinc"

#include "res://shaders/woodland_wind.gdshaderinc"
#include "res://shaders/meadow_state.gdshaderinc"
global uniform vec3 meadow_impact;
varying flat vec2 charring;
uniform vec2 fade_distance = vec2(40., 56.);
varying flat vec3 root_pigment;
varying flat float seed;
varying flat float wind_bank;
varying flat float spell_glow;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	seed = INSTANCE_CUSTOM.r;
	root_pigment = meadow_pigment(INSTANCE_CUSTOM.b, INSTANCE_CUSTOM.a);
	float distance_to_view = distance(root, CAMERA_POSITION_WORLD);
	float fade = 1.0 - smoothstep(fade_distance.x, fade_distance.y, distance_to_view);

	vec3 wind=summer_breeze(root,TIME);
	wind_bank=wind.z;
	float flicker=sin(TIME*3.4-dot(root.xz,vec2(.49,-.29))+seed*2.);
	vec4 wake=broom_wind(root);
	vec2 flex=wind.xy*.094 + vec2(.008,.014)*flicker + wake.xz*.64;
	float lay=wind.z*.12+wake.w*.71;
	vec4 state=meadow_sample(root.xz);
	charring=state.rg;
	float hit=state.a*sin((1.-state.a)*8.2+.85);
	vec2 push=root.xz-meadow_impact.xz;
	if(dot(push,push)>5.) push=fract(root.xz)-.5;
	flex+=push/max(length(push),.05)*hit*.31;
	lay+=max(hit,0.)*.62;
	fade*=1.-state.b;
	VERTEX.y*=1.-state.g*.76;
	if(UV2.x>.45){
		float form=floor(seed*4.);
		// Tips open into daisies, yellow cups, lilac bells and blush stars.
		float tip=step(.8,UV2.y);
		VERTEX.y+=tip*(form==1.?.036:form==2.?-.048:form==3.?.018:.0);
		if(form==3.) VERTEX.xz*=1.+.08*tip;
		VERTEX.xz*=.82+.11*form;
	}
	NORMAL=normalize(NORMAL+to_branch_space(MODEL_MATRIX,vec3(-flex.x,0.,-flex.y))*UV.y*1.9);
	spell_glow = 0.0;
	if (genso_spell_power > .001 && spark_near_segment(root, 10.0)) {
		vec4 field = spark_segment_offset(root);
		float radial = length(field.xz);
		float weight = genso_spell_power * (1.0 - smoothstep(2.2, 9.0, radial))
			* (1.0 - smoothstep(1.0, 6.0, abs(field.y)));
		float pulse = .88 + .12 * sin(radial * 1.9 - TIME * 12.0 - field.w * .16);
		vec2 side = field.xz + vec2(-.13, .09) * (seed - .5);
		flex += side / max(length(side), .02) * (.26 + .14 * seed) * weight * pulse;
		lay += weight * pulse * .87;
		spell_glow = weight * (.82 + .18 * pulse);
	}

	// Roots stay anchored. Model columns convert the world-space gust into
	// the instance frame regardless of tuft azimuth or scale.
	float bend = UV.y * UV.y;
	vec2 local_flex = vec2(dot(flex, MODEL_MATRIX[0].xz) / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz),
		dot(flex, MODEL_MATRIX[2].xz) / dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz));
	VERTEX.xz += local_flex * bend * (.77 + .36 * INSTANCE_CUSTOM.g);
	VERTEX.y *= 1.0 - min(lay, .88) * bend;
	VERTEX *= fade * fade;
}

void fragment() {
	float blade = smoothstep(.08, .91, UV.y);
	vec3 sage = root_pigment * mix(vec3(1.04,1.07,.98),vec3(1.20,1.15,.98),seed);
	vec3 pigment = mix(root_pigment,sage,blade);
	float margin = smoothstep(.24,.50,abs(UV.x-.5));
	pigment *= mix(vec3(.91,.96,1.0),vec3(1.07,1.04,.91),blade);
	pigment += vec3(.06,.055,.021)*margin*blade;
	// UV2.x assigns the cream ray petals or the small ochre centre. Flower
	// heads share the tuft shader, wind, fog and opaque rendering path.
	vec3 petal=seed<.25?vec3(.94,.89,.77):seed<.5?vec3(.97,.78,.41):seed<.75?vec3(.70,.61,.86):vec3(.95,.67,.70);
	pigment = mix(pigment,petal,step(.45,UV2.x));
	pigment = mix(pigment,vec3(.616,.543,.350),step(.9,UV2.x));
	ALBEDO = mix(pigment,vec3(.167,.145,.138),charring.y)*(1.+(wind_bank-.5)*.16*blade);
	EMISSION = vec3(1.36,.119,.003)*charring.x*blade + vec3(.91, .68, .39) * (.45 + .55 * blade) * spell_glow;
	ROUGHNESS = 1.0;
}

void light() {
	float bilateral = abs(dot(NORMAL, LIGHT));
	float tone = .30 + .34 * smoothstep(.10, .55, bilateral) + .21 * smoothstep(.45, .90, bilateral);
	float glow = .065 * smoothstep(.52, .91, UV.y) * (.30+.70*smoothstep(-.1,.8,dot(-LIGHT,VIEW)));
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (tone + glow) * .31831;
}
