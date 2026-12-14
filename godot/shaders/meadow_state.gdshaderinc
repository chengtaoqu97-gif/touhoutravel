global uniform vec2 meadow_origin;
uniform sampler2D meadow_state : filter_nearest, repeat_disable;
vec4 meadow_sample(vec2 metres) {
	vec2 uv=(metres-meadow_origin)/256.;
	if (any(lessThan(uv,vec2(0.)))||any(greaterThanEqual(uv,vec2(1.)))) return vec4(0.);
	return textureLod(meadow_state,uv,0.);
}
