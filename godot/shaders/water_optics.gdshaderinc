#include "res://shaders/summer_sky.gdshaderinc"

// RG encodes a periodic slope normal; B encodes distance to a periodic Voronoi edge.
uniform sampler2D ripple_data : filter_linear_mipmap, repeat_enable;
uniform sampler2D mirror_color : filter_linear, repeat_disable;
uniform mat4 mirror_projection;
uniform float mirror_strength : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D shore_probes : filter_linear, repeat_disable;
uniform sampler2D ridge_skyline : filter_linear, repeat_disable;
uniform sampler2D depth_field : filter_linear, repeat_disable;
uniform vec2 center = vec2(0.0);
uniform vec2 radius = vec2(700.0, 820.0);
uniform bool main_water = true;
uniform float wave_strength : hint_range(0.0, 2.0) = 1.0;
uniform float clarity : hint_range(0.3, 2.0) = 1.12;
// elapsed seconds, wind gain, body in water, camera submerged
uniform vec4 sea_state = vec4(0.,.7,0.,0.);
uniform vec3 wave_patch = vec3(0.);
varying vec3 gravity_wave;
varying flat float near_mesh;

#include "res://shaders/rider_contact.gdshaderinc"
global uniform float genso_water_contact;
global uniform float genso_visual_quality;

const float WATER_ETA = 0.7502;

float water_baked_depth(vec2 p) {
	if (!main_water) {
		float basin = length((p - center) / radius);
		return max(0.0, 1.3 * (1.0 - smoothstep(0.6, 1.15, basin)) - 0.215);
	}
	vec2 uv = ((p - vec2(-8500.0, -5700.0)) / vec2(12000.0, 10000.0) * 2048.0 + 0.5) / 2049.0;
	return texture(depth_field, uv).r * 12.0;
}

#include "res://shaders/surface_waves.gdshaderinc"

vec3 swim_ripples(vec2 p, float footprint) {
	vec2 offset=p-genso_rider_position.xz;
	float dist=length(offset);
	if (sea_state.z<.5 || dist>5. || footprint>.19) { return vec3(0.); }
	float edge=1.-smoothstep(.3,4.8,dist);
	float motion=length(genso_flight_velocity);
	vec2 skew=offset*vec2(.74,1.21)+vec2(-.18,.12)*sea_state.x;
	vec3 noise=texture(ripple_data,skew).rgb;
	float pulse=dist*10.8-sea_state.x*7.6+(noise.r-.5)*2.6+dot(offset,genso_flight_velocity.xz)*1.15;
	float weight=edge*(1.-smoothstep(1.25,2.6,-genso_rider_position.y));
	float crest=smoothstep(.63,.996,sin(pulse))*weight;
	return vec3(offset/max(.09,dist)*cos(pulse)*weight*.037,
		crest*(.095+.17*motion)*smoothstep(.12,.52,noise.b)*(1.-smoothstep(.34,2.1,dist)));
}

// Snell's window opens onto the sky. Angles beyond the critical angle show
// diffuse reflection from inside the lake, not the top-side landscape.
vec3 water_ceiling(vec3 eye,vec3 n,float dist) {
	float facing=clamp(dot(-eye,n),0.,1.);
	float window=smoothstep(.635,.694,facing);
	vec3 refraction=refract(-eye,-n,1./WATER_ETA);
	float sun=pow(max(0.,dot(refraction,genso_sun_direction)),18.);
	vec3 zenith=mix(vec3(.055,.21,.33),vec3(.55,.91,1.),genso_daylight);
	zenith+=vec3(.81,.74,.53)*sun*genso_sun_visibility;
	vec3 dark=mix(vec3(.02,.07,.12),vec3(.105,.40,.49),genso_daylight);
	float glimmer=smoothstep(.56,.74,facing)*(1.-smoothstep(.71,.79,facing));
	float folds=dot(n.xz,vec2(.56,.43));
	vec3 inside=dark*(.77+.86*folds+smoothstep(.18,.73,facing)*.51);
	vec3 haze=mix(vec3(.036,.116,.138),vec3(.115,.382,.451),genso_daylight);
	return mix(mix(inside,zenith,window)+glimmer*vec3(.11,.23,.23),haze,1.-exp(-dist*.072));
}

// Two travelling normals sampled at different rotations and wavelengths.
// The tiny far-field slope keeps painted silhouettes intact across the lake.
vec2 water_slope(vec2 p, float metres_per_pixel) {
	const mat2 turn = mat2(vec2(.80, .60), vec2(-.60, .80));
	float wind_t = main_water ? sea_state.x : TIME;
	vec2 broad = texture(ripple_data, p*vec2(.098,.154) - vec2(.038, .019)*wind_t).rg*2.0-1.0;
	vec2 slope=broad*.044;
	float fine_visibility=1.-smoothstep(.12,.86,metres_per_pixel);
	// Preserve travelling wave shape with one tap on the low tier. The
	// crossed capillary ripples do not exist below their pixel footprint.
	if (genso_visual_quality>.32 && fine_visibility>.004) {
		vec2 short_axis = mat2(vec2(.52,.85),vec2(-.85,.52)) * p;
		vec2 fine=texture(ripple_data,short_axis*vec2(.35,.68)+broad*.13-vec2(.061,.083)*wind_t).rg*2.-1.;
		slope+=transpose(turn)*fine*(.049*fine_visibility);
	}
	return slope*wave_strength*(main_water ? sea_state.y : .39)
		*mix(1.,.16,smoothstep(.18,5.5,metres_per_pixel));
}

// The air pressure footprint feeds two divergent wave fronts and a short,
// broken foam crest. This runs only in a ribbon underneath the flying rider.
vec3 water_flight_wake(vec2 p, float footprint, float depth) {
	vec2 rel = p - genso_rider_position.xz;
	float contact = genso_water_contact * genso_flight_active;
	if (!main_water || contact < .002 || dot(rel, rel) > 5184.0 || footprint > 1.8) {
		return vec3(0.0);
	}
	vec2 horizontal = genso_flight_velocity.xz;
	float velocity = length(horizontal);
	if (velocity < 4.0) {
		return vec3(0.0);
	}
	vec2 forward = horizontal / velocity;
	vec2 across = vec2(-forward.y, forward.x);
	float aft = -dot(rel, forward);
	float side = dot(rel, across);
	float pace = smoothstep(4.0, 48.0, velocity);
	float reach = mix(9.0, 62.0, smoothstep(4.0, 160.0, velocity));
	float wake_length = max(0.0, aft);
	float outer = (1.0 - smoothstep(reach * .31, reach, wake_length))
		* smoothstep(-1.4, .9, aft);
	float split = .49 + wake_length * mix(.30, .23, pace);
	float band = abs(side) - split;
	float width = .73 + wake_length * .067;
	float front = 1.0 - smoothstep(.02, 1.0, abs(band) / width);
	float pressure = contact * smoothstep(.055, .48, depth) * mix(.54, 1.0, pace);
	float resolvable = 1.0 - smoothstep(.18, 1.8, footprint);
	float ripple = cos(band * mix(5.25, 2.9, pace) + TIME * 4.3);
	float sides = sign(side);
	vec2 gradient = across * sides + forward * mix(.30, .23, pace);
	vec2 slope = gradient * (ripple * front * outer * pressure * resolvable * .19);

	float head = length(vec2(aft * .91, side));
	float bow = (1.0 - smoothstep(.10, .62, abs(head - 1.08)))
		* (1.0 - smoothstep(-.55, 1.02, aft));
	slope += rel / max(.15, length(rel)) * (bow * pressure * resolvable * .086);

	float center_drift = sin(aft * 1.77 - TIME * 2.6) * .27;
	float churn = 1.0 - smoothstep(.19, .96 + .07 * wake_length, abs(side - center_drift));
	float knots = .5 + .34 * sin(aft * 3.12 + side * 1.93 + TIME * .49)
		+ .16 * sin(aft * 6.15 - side * 8.17 + TIME * 1.32);
	float edge_aa = max(.055,footprint*.70);
	float V_crest = 1.0-smoothstep(edge_aa,edge_aa+.10+.014*wake_length,abs(band + .14*sin(aft*1.37-TIME*1.5)));
	float ripple_crest = smoothstep(.70,.96,ripple)*front*.37;
	float crest = V_crest*(.47+.53*smoothstep(.16,.68,knots)) + ripple_crest
		+ smoothstep(.44,.85,knots)*churn*(1.0-smoothstep(1.0,9.0,wake_length))*.53;
	// Pack a short train of circles in phase with travel time behind the broom.
	// Successive virtual drops alternate sideways so the rings break the V crest.
	float spacing=clamp(velocity*.16,1.4,4.8);
	float cycle=TIME/.16;
	float ring_foam=0.;
	for(int i=0;i<2;i++) {
		if (i>0 && genso_visual_quality<.36) break;
		float order=max(0.,floor(aft/spacing-fract(cycle)) + float(i));
		float travel=(fract(cycle)+order)*spacing;
		float age=travel/max(velocity,4.);
		float lateral=.36*sin((floor(cycle)-order)*2.399);
		float ring_radius=.12+age*2.45;
		float dist=length(vec2(aft-travel,side-lateral));
		float ring=1.-smoothstep(.045,.14+edge_aa,abs(dist-ring_radius));
		ring_foam=max(ring_foam,ring*(1.-smoothstep(.15,1.05,age))*smoothstep(.01,.10,age));
	}
	crest+=ring_foam*.72;
	float foam = clamp(crest * outer * pressure * resolvable * 1.45,0.0,1.0);
	return vec3(slope,foam);
}

// Short ripples turn towards the skylight at the wave shoulder. A silver
// crest also reads when there is no planar reflection (mobile/Web).
vec3 wave_faces(vec3 color,vec2 p,vec2 slope,vec3 eye,float depth,float footprint) {
	float rim=1.-smoothstep(.012,.38,footprint);
	if (rim<.003 || !main_water) { return color; }
	float grazing=1.-smoothstep(.14,.82,eye.y);
	float side=dot(slope,normalize(eye.xz+vec2(.00001)));
	float sparkle=dot(slope,normalize(genso_sun_direction.xz+vec2(.001)));
	float diffuse=clamp(side*2.6+sparkle*.6+gravity_wave.z*.43,-.42,.42);
	float scale=rim*smoothstep(.2,3.8,depth);
	vec3 sky=mix(vec3(.15,.29,.51),vec3(.64,.88,.95),genso_daylight);
	vec3 scatter=sky*smoothstep(.018,.16,side)*(.125+.135*grazing);
	if (genso_visual_quality>.32 && footprint<.117) {
		vec2 detail_uv=vec2(p.x*.87+p.y*1.13,p.x*1.27-p.y*.93)-sea_state.x*vec2(.10,.21);
		detail_uv+=.15*sin(p.yx*3.41+sea_state.x*.31);
		vec2 fine=texture(ripple_data,detail_uv+slope*.48).rg-.5;
		float raking=dot(fine,vec2(.61,.79));
		float scale_detail=1.-smoothstep(.013,.117,footprint);
		scatter+=sky*(.062*raking+.059*smoothstep(.155,.38,raking))*scale_detail;
	}
	scatter+=sky*smoothstep(.096,.158,sparkle)*.16*genso_sun_visibility;
	return color*(1.+.57*scale*diffuse)+scatter*scale;
}

vec3 water_wake_color(vec3 color, float foam) {
	if (foam < .002) {
		return color;
	}
	vec3 spray = mix(vec3(.49,.69,.85), vec3(.91,.98,1.0), genso_daylight);
	spray = mix(spray, vec3(.94,.79,.71), genso_dusk * .52);
	return mix(color, spray, foam * .92);
}

#include "res://shaders/canopy_raytrace.gdshaderinc"

// Ray against the lake's 2.5D relief (RGBA: reach, bed, canopy/structure top, material tag).
// Material tag A: ~0.15 bank/rock, ~0.45 tree canopy, ~0.78 Scarlet Mansion brick, ~0.96 Mansion roof/spire.
// Performs up to 16 adaptive sphere-trace steps up to 2.75 km, then tests line of sight to the sun at the hit.
vec3 shore_reflection(vec3 sky, vec3 ray, vec2 origin, inout float aperture) {
	if (genso_visual_quality<.15 || ray.y>.66 || ray.y<-.08) {return sky;}
	vec2 dir=normalize(ray.xz);
	float slope=max(.002,ray.y)/length(ray.xz);
	float t=1.35;
	float reach=mix(1250.,2750.,clamp(genso_visual_quality,0.25,1.0));
	int max_steps = (genso_visual_quality > 0.75) ? 16 : ((genso_visual_quality > 0.45) ? 12 : 8);
	float cover=0.;
	vec4 hit=vec4(0.);
	float gap=0.;
	float range_m=0.;
	vec2 hit_pos=origin;
	for(int i=0;i<16;i++) {
		if (i>=max_steps) {break;}
		vec2 sample_xz=origin+dir*t;
		vec2 uv=(sample_xz+vec2(1024.,2048.))/vec2(2048.,3072.);
		if (any(lessThan(uv,vec2(0.))) || any(greaterThan(uv,vec2(1.)))) {break;}
		vec4 probe=textureLod(shore_probes,uv,0.);
		float h=t*slope+.15;
		float free_run=probe.r*512.;
		float margin=probe.b*64.-4.-h;
		float footprint=.42+.0055*t;
		float solid=smoothstep(-footprint,footprint,margin)*smoothstep(0.,.95,probe.b*64.-4.);
		if (solid>cover) {
			cover=solid;
			hit=probe;
			gap=margin;
			range_m=t;
			hit_pos=sample_xz;
		}
		if (cover>.98) {break;}
		t+=max(free_run-2.0,3.2+t*.026);
		if (t>reach || t*slope>96.) {break;}
	}
	if (cover<.001) {return sky;}
	// Trace back from the reflected bank. A height-dependent cone blurs
	// long shadows, while leafy cover transmits more light than masonry.
	float sun_lit=1.;
	if(genso_sun_visibility>.02 && genso_visual_quality>.30){
		float h=range_m*slope+.15;
		int steps=genso_visual_quality>.74 ? 3 : 1;
		for(int i=0;i<3;i++){
			if(i>=steps)break;
			float dist=steps==1 ? 14. : 6.5+float(i*i)*7.5;
			vec2 uv=(hit_pos+genso_sun_direction.xz*dist+vec2(1024.,2048.))/vec2(2048.,3072.);
			if(any(lessThan(uv,vec2(0.)))||any(greaterThan(uv,vec2(1.))))break;
			vec4 blocker=textureLod(shore_probes,uv,0.);
			float overlap=blocker.b*64.-4.-h-dist*genso_sun_direction.y;
			float foliage=smoothstep(.015,.094,blocker.b-blocker.g);
			sun_lit=min(sun_lit,1.-mix(.64,.44,foliage)*smoothstep(-.75,1.8+.09*dist,overlap));
		}
	}
	float mat_tag=hit.a;
	float hit_h=range_m*slope+.15;
	float rel_ground=hit_h-(hit.g*64.-4.);
	float tip=1.-smoothstep(.0,8.,gap);
	float back=smoothstep(-.5,.78,dot(dir,genso_sun_direction.xz));
	vec3 shade;
	if (mat_tag > 0.65) {
		// Reflected Scarlet Devil Mansion: rich ox-blood crimson brick, cobalt-slate spire roofs & warm dusk/night windows!
		float is_roof=smoothstep(0.84, 0.94, mat_tag);
		vec3 brick=mix(vec3(.28,.065,.075), vec3(.64,.13,.12), 0.32 + 0.68 * tip);
		vec3 roof=mix(vec3(.09,.13,.26), vec3(.22,.28,.48), 0.28 + 0.72 * tip);
		shade=mix(brick, roof, is_roof);
		float win_band=step(0.58, fract(rel_ground * 0.24)) * step(0.45, fract((hit_pos.x + hit_pos.y) * 0.14));
		float night_win=clamp(genso_dusk * 0.9 + (1.0 - genso_daylight), 0.0, 1.0);
		shade += vec3(1.22, 0.52, 0.18) * win_band * (1.0 - is_roof) * night_win * 0.92;
	} else {
		float leaf=smoothstep(1.,4.,(hit.b-hit.g)*64.);
		float opening=smoothstep(.0,3.5,rel_ground);
		vec3 rock=mix(vec3(.14,.19,.22),vec3(.34,.36,.32),tip);
		vec3 canopy=mix(vec3(.036,.126,.138),vec3(.28,.42,.18),tip);
		shade=mix(rock,canopy,leaf*mix(.31,1.,opening));
	}
	shade*=mix(vec3(.26,.41,.74),vec3(.88,.97,1.02),genso_daylight) * mix(0.58, 1.16, sun_lit);
	shade+=vec3(.26,.15,.050)*tip*back*genso_sun_visibility*sun_lit;
	float amber=back*genso_daylight*(1.-smoothstep(.05,.54,genso_sun_direction.y));
	vec3 mist=mix(vec3(.44,.64,.82),vec3(1.,.78,.50),amber);
	shade=mix(shade,mist*(.28+.72*genso_daylight),min(.46,range_m*(.00028+.00038*amber)));
	cover*=mix(.96,.56,smoothstep(180.,2100.,range_m));
	cover*=(1.-smoothstep(reach*.80,reach,range_m))*(1.-smoothstep(.46,.66,ray.y))*smoothstep(-.08,-.01,ray.y);
	aperture*=1.-cover;
	return mix(sky,shade,cover);
}

// Overhanging shoreline canopy shadow & leaf-bounce tint over shallow water.
vec2 water_shore_canopy(vec2 p) {
	if (genso_sun_visibility <= 0.02 || genso_visual_quality <= 0.05) {
		return vec2(1.0, 0.0);
	}
	if (canopy_gi_local(p).w >= 34.0) {
		return vec2(1.0, 0.0);
	}
	vec3 rt = trace_canopy_ray(p, genso_sun_direction, 0.45, 0.5);
	return vec2(rt.x, rt.y);
}

// Use the same artistic sky palette and mountain hues as Sky, then
// mask it with the baked nearby/far ridge envelopes when no mirror is drawn.
vec3 water_sky_reflection(vec3 ray, vec2 p, float seconds, out float clear_horizon) {
	vec3 lifted = normalize(vec3(ray.x, max(.003, ray.y), ray.z));
	vec3 sky = water_sky(lifted, seconds);
	clear_horizon = 1.0;
	vec2 station = (p - vec2(-950.0, -2050.0)) / vec2(1900.0, 3000.0);
	if (main_water && all(greaterThanEqual(station, vec2(0.))) && all(lessThanEqual(station, vec2(1.)))) {
		float azimuth = fract(atan(ray.x, -ray.z) / TAU);
		float easting = min(5.9999, station.x * 6.0);
		vec2 atlas_uv = vec2((azimuth * 384.0 + .5) / 385.0,
			(floor(easting) * 18.0 + station.y * 17.0 + .5) / 126.0);
		vec4 horizon = mix(texture(ridge_skyline, atlas_uv),
			texture(ridge_skyline, atlas_uv + vec2(0.0, 1.0 / 7.0)), fract(easting));
		float ridge = smoothstep(-.015, .022, horizon.r - ray.y);
		float foothill = smoothstep(-.018, .023, horizon.g - ray.y);
		vec2 border = min(station, 1.0 - station);
		ridge *= smoothstep(0.0, .045, min(border.x, border.y));
		vec3 mountain = mix(vec3(.39,.45,.46), vec3(.49,.54,.59), horizon.b);
		mountain = mix(mountain, vec3(.31,.375,.365), foothill * .60);
		mountain *= mix(vec3(.43,.57,.76), vec3(1.0), genso_daylight);
		mountain = mix(mountain, mountain * vec3(1.32,.91,1.02), genso_dusk * .72);
		mountain *= .82 + .28 * horizon.a;
		clear_horizon = 1.0 - ridge;
		return shore_reflection(mix(sky, mountain, ridge),ray,p,clear_horizon);
	}
	return sky;
}

vec3 water_reflection(vec3 surface, vec3 eye, vec3 ray, out float open_sky) {
	if (mirror_strength > .001) {
		// Project a small tangent-plane offset in metres, never an unscaled NDC delta.
		vec3 flat_ray = reflect(-eye,vec3(0.0,1.0,0.0));
		vec3 shift = clamp(ray-flat_ray,vec3(-.09),vec3(.09));
		vec4 clip = mirror_projection * vec4(surface + shift * 2.1,1.0);
		vec2 ndc = clip.xy / max(clip.w,.001);
		vec2 uv = ndc*vec2(.5,-.5)+.5;
		vec2 edge = min(uv,1.0-uv);
		float visibility = (1.-.68*smoothstep(.35,.85,eye.y))*mirror_strength*smoothstep(0.0,.025,min(edge.x,edge.y))*step(.001,clip.w);
		if (visibility > .001) {
			vec3 scene = texture(mirror_color,clamp(uv,vec2(.001),vec2(.999))).rgb;
			// The captured camera already draws the celestial disks and their halos.
			if (visibility > .999) {
				open_sky = .13;
				return scene;
			}
			float sky_weight;
			vec3 fallback = water_sky_reflection(ray,surface.xz,TIME,sky_weight);
			open_sky = mix(sky_weight,.13,visibility);
			return mix(fallback,scene,visibility);
		}
	}
	return water_sky_reflection(ray,surface.xz,TIME,open_sky);
}

vec3 water_transmission(float depth, vec3 refracted_ray) {
	float travel = min(depth / max(.48, -refracted_ray.y), 32.0);
	return exp(-vec3(.56,.29,.205) * travel / max(clarity,.3));
}

vec3 water_volume(vec2 p, float depth) {
	float variation = .5 + .5 * sin(p.x * .032 + p.y * .022 + sin(p.y * .010) * 1.71);
	vec3 pale = vec3(.176,.586,.545);
	vec3 deep = vec3(.032,.213,.318);
	vec3 volume = mix(pale, deep, smoothstep(.23,8.7,depth));
	volume *= mix(.93,1.08,variation);
	volume *= mix(vec3(.43,.52,.72), vec3(1.03,1.,.94), genso_daylight);
	volume += vec3(.026,.014,.006) * genso_dawn + vec3(.049,.014,.018) * genso_dusk;
	return volume;
}

float water_caustic(vec2 bottom, float depth, float footprint) {
	if (depth > 3.8 || footprint > .72) return 0.0;
	vec2 uv = bottom*.115 + vec2(.0015,-.002)*TIME;
	float edge = texture(ripple_data,uv+.005*sin(uv.yx*19.0+TIME*.32)).b;
	float line = 1.0-smoothstep(.015,.055+min(footprint*.13,.07),edge);
	// Lower profiles retain the moving primary caustic with a single tap.
	if (genso_visual_quality>.57) {
		float crest=texture(ripple_data,uv.yx*1.38+TIME*vec2(.004,-.006)).b;
		float second=1.-smoothstep(.009,.046+footprint*.08,crest);
		line=line*.75+second*.48+line*second*.84;
	}
	return line*smoothstep(.035,.42,depth)*(1.0-smoothstep(.85,3.8,depth))
		*(1.0-smoothstep(.11,.72,footprint));
}

float water_fresnel(vec3 eye, vec3 normal, float depth) {
	float oblique = 1.0-clamp(dot(eye,normal),0.0,1.0);
	const float f0=.02037; // ((1.333 - 1) / (1.333 + 1))^2
	float q=oblique*oblique;
	float sheen=f0+(1.-f0)*q*q*oblique;
	sheen += (1.-sheen)*smoothstep(.10,.79,oblique)*.187;
	return sheen*mix(.63,1.0,smoothstep(.01,.34,depth));
}

vec3 water_glints(vec3 ray, vec2 p, float metres_per_pixel, float open_sky) {
	float solar = dot(ray, genso_sun_direction);
	float lunar = dot(ray, genso_moon_direction);
	vec3 warm = mix(vec3(1.0,.945,.72), vec3(1.0,.585,.265), genso_dusk * .82);
	if (solar < .975 && lunar < .982) return vec3(0.);
	// A broad Fresnel lobe survives altitude; small metallic-blue and
	// champagne glints fade before the capillaries become subpixel.
	float lens = smoothstep(.975,.9997,solar);
	float glitter = smoothstep(.9956,.99983,solar);
	float broken = smoothstep(.38,.91,.50 + .50 * sin(p.x * 2.05 + p.y * 2.36
		+ sin(p.y * .79)*.74 + TIME * 1.65));
	glitter *= broken * (1.0 - smoothstep(.42,3.35,metres_per_pixel));
	float silver = smoothstep(.982,.99985,lunar)*(.45+.55*broken);
	float sparkle = smoothstep(.78,.97,broken)*(1.-smoothstep(.06,.5,metres_per_pixel));
	glitter += sparkle*smoothstep(.983,.999,solar)*.29;
	float grazing=1.-smoothstep(.07,.66,abs(ray.y));
	lens*=.76+.48*grazing;
	glitter*=.85+.28*grazing;
	vec3 lights = warm * (lens*.285 + glitter*2.04) * genso_sun_visibility
		+ vec3(.59,.80,1.0) * silver * .82 * genso_moon_visibility * (1.0 - .74*genso_daylight);
	return lights * mix(.13,1.0,open_sky);
}

float water_wash(vec2 p, float depth, float footprint) {
	if (depth > .95 || footprint > .90) return 0.0;
	vec2 uv = p*.099 + vec2(.001,-.0018)*TIME;
	uv += .005*sin(uv.yx*29.0+TIME*.33);
	float voronoi_edge = texture(ripple_data,uv).b;
	float print_width = .037 + min(footprint,.28)*.16;
	float lace = 1.0-smoothstep(.011,print_width,voronoi_edge);
	float surge = .48 + .22*sin(dot(p,vec2(.15,.23))-TIME*.45);
	float border = 1.0-smoothstep(.09,.30+surge*.74,depth);
	float strand=1.-smoothstep(.012,.052+footprint*.08,abs(depth-.072-.039*surge));
	float broken=smoothstep(-.64,.46,sin(p.x*.83+p.y*.42-TIME*.40));
	// One broad, intermittent wet curl and a more delicate retraction line
	// follow the changing shoreline height rather than a flat overlay.
	float retreat=1.-smoothstep(.008,.049+footprint*.09,abs(depth-.180+.066*surge));
	return min(.78,lace*border*(.32+broken*.43)+strand*broken*.43+retreat*lace*.26)
		*(1.-smoothstep(.19,.90,footprint));
}

vec3 water_air(vec3 color, float distance_m) {
	float haze = 1.0 - exp(-distance_m * .000335);
	vec3 tint = mix(vec3(.24,.275,.397),vec3(.69,.73,.75),genso_daylight);
	tint = mix(tint,vec3(.45,.405,.508),genso_dusk*.71);
	return mix(color,tint,haze*.62);
}

// Integrate the camera ray through the 0.5–8 m lake layer in closed form.
// World-anchored drift keeps the veil stationary when the camera turns.
vec3 lake_veil(vec3 water, vec3 surface, vec3 camera, float time){
	vec3 delta=camera-surface;
	float dy=max(.001,delta.y);
	float a=clamp((.5-surface.y)/dy,0.,1.);
	float b=clamp((8.-surface.y)/dy,0.,1.);
	float travel=length(delta)*max(0.,b-a);
	vec2 mid=surface.xz+delta.xz*(a+b)*.5;
	float folds=.53+.27*sin(dot(mid,vec2(.020,.014))+time*.075);
	if (genso_visual_quality>.36) {
		folds+=.18*cos(dot(mid,vec2(.013,-.027))-time*.052+.62*sin(mid.y*.047));
	}
	vec3 axis=normalize(mix(genso_moon_direction,genso_sun_direction,smoothstep(.28,.68,genso_daylight))+vec3(.00001));
	float forward=pow(max(dot(-normalize(delta+vec3(.0001)),axis),0.),5.);
	vec3 mist=mix(vec3(.27,.36,.55),vec3(.75,.84,.90),genso_daylight);
	mist=mix(mist,vec3(.91,.73,.63),genso_dusk*.62);
	mist+=mix(vec3(.22,.30,.48),vec3(.45,.34,.20),genso_daylight)*forward;
	float density=.00095*(.65+folds)*(1.+.7*genso_dawn+.32*genso_night);
	return mix(water,mist,min(.16,1.-exp(-travel*density)));
}
