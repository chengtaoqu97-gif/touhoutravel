shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

void fragment() {
	float cross_section = abs(UV.x * 2.0 - 1.0);
	float aa = clamp(fwidth(cross_section), .012, .18);
	float filament = 1.0 - smoothstep(.23-aa, .36+aa, cross_section);
	float silk = 1.0 - smoothstep(.36, .81, cross_section);
	float aureole = (1.0 - smoothstep(.40, 1.0, cross_section)) * .30;
	vec3 gold = mix(vec3(.98,.51,.29), vec3(1.,.953,.85), filament);
	ALBEDO = gold;
	EMISSION = gold * (.18 * silk + 1.75 * filament);
	ALPHA = COLOR.a * clamp(filament*.72 + silk*.48 + aureole, 0., .98);
	if (UV.y>1.5) {
		vec2 p=abs(vec2(2.*UV.x-1.,2.*(UV.y-2.5)));
		float star=1.-smoothstep(.10,.72,min(p.x*4.+p.y,p.y*4.+p.x));
		float veil=max(0.,1.-dot(p,p));
		EMISSION=vec3(2.25,1.88,1.12)*star;
		ALPHA=COLOR.a*(star+.16*veil*veil);
	}
}
