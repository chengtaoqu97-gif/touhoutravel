// Three gravity-wave trains with omega^2=g*k. Their analytical derivatives
// drive specular light and refraction, even on a low-resolution near grid.
vec3 wind_wave(vec2 p, float depth, float fade) {
	vec2 k0=vec2(.54,.31), k1=vec2(.41,.99), k2=vec2(1.48,-.38);
	vec3 phase=vec3(dot(p,k0),dot(p,k1),dot(p,k2))-sea_state.x*vec3(2.47,3.25,3.87)+vec3(0.,.8,1.5);
	vec3 amp=vec3(.099,.047,.023)*sea_state.y*smoothstep(.04,1.65,depth)*fade;
	vec3 deriv=cos(phase)*amp;
	return vec3(deriv.x*k0+deriv.y*k1+deriv.z*k2,dot(sin(phase),amp));
}
