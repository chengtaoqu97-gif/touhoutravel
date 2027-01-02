// Same local bounds and encoding as tools/sun/field.py. R: ground, G: blocker
// height, B: occluded fraction of the sky, A: flowering canopy coverage.
uniform sampler2D sun_probes : filter_linear_mipmap, repeat_disable;
const vec2 FIELD_SPAN = vec2(408.,336.);
const vec3 FIELD_MIN = vec3(-1794.,246.,3500.);

float garden_hit(vec3 ray, float width, float mip) {
	vec4 cell = textureLod(sun_probes,ray.xz/FIELD_SPAN,mip);
	float top = dot(cell.rg,vec2(44.,14.));
	return smoothstep(-width,width,top-ray.y);
}

// Return directional visibility, sky visibility and warm flower bounce.
// Widen the footprint with distance for penumbrae rather than binary steps.
vec3 trace_garden(vec3 p, vec3 sun) {
	vec3 q = p-FIELD_MIN;
	vec2 border = min(q.xz,FIELD_SPAN-q.xz);
	if (min(border.x,border.y)<0. || q.y>56. || q.y<0.) return vec3(1.,1.,0.);
	vec4 cell = textureLod(sun_probes,q.xz/FIELD_SPAN,0.);
	float h = max(0.,q.y-44.*cell.r);
	float ao = cell.b*(1.-smoothstep(.1,max(2.2,cell.g*14.),h));
	float warm = textureLod(sun_probes,q.xz/FIELD_SPAN,3.).a*(1.-smoothstep(1.6,4.,h));
	float blocked = 0.;
	if (sun.y>.015 && h<14.) {
		q.y += .115;
		blocked = garden_hit(q+sun*.42,.16,0.);
		blocked = max(blocked,garden_hit(q+sun*.93,.23,0.));
		blocked = max(blocked,garden_hit(q+sun*1.73,.31,.4));
		blocked = max(blocked,garden_hit(q+sun*3.21,.49,.8));
		blocked = max(blocked,garden_hit(q+sun*6.15,.77,1.35));
	}
	return vec3(1.-blocked*.78,1.-ao*.51,warm);
}
