shader_type spatial;
render_mode cull_back, ambient_light_disabled;
#include "res://shaders/meadow_pigment.gdshaderinc"
#include "res://shaders/moon_sites.gdshaderinc"

#include "res://shaders/rider_contact.gdshaderinc"
#include "res://shaders/hemisphere.gdshaderinc"
#include "res://shaders/hakurei_lamps.gdshaderinc"
global uniform float genso_daylight;
global uniform vec3 genso_sun_direction;
global uniform float genso_visual_quality;
uniform sampler2D height_atlas : filter_nearest, repeat_disable;
uniform sampler2D slope_atlas : filter_linear, repeat_disable;
uniform sampler2D brush_atlas : repeat_enable, filter_linear_mipmap;
// Linear masks share the old grass sampler slot on GLES3.
uniform sampler2D surface_marks : repeat_enable, filter_linear_mipmap;
uniform sampler2D earth_tile : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gravel_tile : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand_tile : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D surface_relief : filter_linear_mipmap, repeat_disable;
uniform sampler2D geology_atlas : filter_linear_mipmap, repeat_enable;
uniform float shrine_floor = 38.0;
uniform sampler2D hakurei_hills : filter_nearest, repeat_disable;
uniform vec4 hakurei_region = vec4(-810.,-1050.,1680.,1414.);
uniform float hakurei_max_delta = 320.;
uniform sampler2D hakurei_approach_mask : filter_linear_mipmap, repeat_disable;
uniform vec4 hakurei_approach_region = vec4(-147.,50.,250.,239.);
uniform vec3 scarlet_terrace = vec3(370., -1880., 22.75);
uniform vec4 scarlet_deck_dimensions = vec4(58.9,27.125,50.375,4.34);
uniform vec3 scarlet_grade_profile = vec3(4.,32.,.075);
uniform vec4 scarlet_trail_region = vec4(-149.,72.,155.,125.);
#include "res://shaders/ridge_light.gdshaderinc"
#include "res://shaders/canopy_raytrace.gdshaderinc"
varying vec2 terrain_shadow;
uniform bool diving = false;
uniform bool low_cost = false;
uniform float relief_strength : hint_range(0.0, 2.0) = 1.15;
uniform float geology_strength : hint_range(0.0, 1.0) = 0.76;

varying vec3 world_point;
varying vec3 bounce_tint;
varying vec3 far_strata;
varying vec4 biome;       // signed route validity, forest, courtyard, rocky slope
varying vec2 rock_normal;
varying float horizon_distance;
varying float hakurei_canopy;

vec2 atlas_uv(vec2 world_xz) {
	return clamp((world_xz - vec2(-8500.0, -5700.0)) / vec2(12000.0, 10000.0), vec2(0.), vec2(1.));
}

vec2 field_texel(ivec2 i) {
	vec3 sample_value = texelFetch(height_atlas, min(i, ivec2(2048)), 0).rgb;
	return vec2(-64.0 + dot(sample_value.rg, vec2(65280.0, 255.0)) * (2048.0 / 65535.0), sample_value.b * 12.0);
}

vec2 height_and_band(vec2 uv) {
	vec2 grid = uv * 2048.0;
	ivec2 corner = ivec2(floor(grid));
	vec2 cell = fract(grid);
	// Decode both bytes before interpolating. This also works on low-precision
	// mobile filtering hardware at 8-bit carries in the elevation field.
	return mix(mix(field_texel(corner), field_texel(corner + ivec2(1, 0)), cell.x),
	           mix(field_texel(corner + ivec2(0, 1)), field_texel(corner + ivec2(1, 1)), cell.x), cell.y);
}

float terrace_height(vec2 p, float atlas_h) {
	vec2 q = p - vec2(2040.0, 630.0);
	float stair_cut = (1.-smoothstep(4.,10.,abs(q.x))) * (1.-smoothstep(54.,81.,q.y));
	float base = shrine_floor - clamp(q.y - 30.0, 0., 24.) * .4 * stair_cut - .085;
	float pond = length((q - vec2(11., -17.)) / vec2(5.3, 3.8));
	base -= (1.0 - smoothstep(.60, 1.15, pond)) * 1.3;
	float distance_to_edge = length(max(abs(q - vec2(3., -9.)) - vec2(49., 57.), vec2(0.)));
	float height = mix(atlas_h, base, 1.0 - smoothstep(0., 41., distance_to_edge));
	// Same 17m transition calculated by ShrineApproach.height for collision.
	if (abs(q.x)<5.1 && q.y>53.82 && q.y<70.8) {
		float center=-2.65*smoothstep(60.,70.8,q.y);
		float width=(1.-smoothstep(2.4,4.9,abs(q.x-center)))*(1.-smoothstep(3.55,5.1,abs(q.x)));
		float join=smoothstep(53.82,54.4,q.y)*(1.-smoothstep(64.,70.8,q.y));
		float t=max(0.,q.y-55.);
		height=mix(height,shrine_floor-9.535+t*.015+t*t*.014,width*join);
	}
	return height;
}

vec2 hakurei_relief_texel(ivec2 i) {
	vec3 v=texelFetch(hakurei_hills,i,0).rgb;
	return vec2(dot(v.rg,vec2(65280.,255.))*(hakurei_max_delta/65535.),v.b);
}

// Decode each corner before the interpolation, exactly as the CPU does.
vec4 hakurei_relief(vec2 uv) {
	vec2 dimensions=vec2(textureSize(hakurei_hills,0)-ivec2(1));
	vec2 at=uv*dimensions;
	ivec2 i=ivec2(min(floor(at),dimensions-1.));
	vec2 f=at-vec2(i);
	vec2 a=hakurei_relief_texel(i);
	vec2 b=hakurei_relief_texel(i+ivec2(1,0));
	vec2 c=hakurei_relief_texel(i+ivec2(0,1));
	vec2 d=hakurei_relief_texel(i+ivec2(1,1));
	vec2 total=mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
	vec2 gradient=vec2(mix(b.x-a.x,d.x-c.x,f.y),mix(c.x-a.x,d.x-b.x,f.x))*dimensions/hakurei_region.zw;
	return vec4(total.x,gradient,total.y);
}

// Match Site.height: a local lawn grade, no shoreline modification or edging.
float scarlet_edge(vec2 q) {
	vec2 box=abs(q-vec2(0.,scarlet_deck_dimensions.y))-scarlet_deck_dimensions.xz;
	return max(max(box.x,box.y),(box.x+box.y+scarlet_deck_dimensions.w)*.70710678);
}

float scarlet_height(vec2 q, float atlas_h) {
	float edge=scarlet_edge(q);
	return mix(atlas_h,scarlet_terrace.z-scarlet_grade_profile.z,
		1.-smoothstep(scarlet_grade_profile.x,scarlet_grade_profile.y,edge));

}

float village_edge(vec2 q) {
	vec2 box = abs(q) - vec2(112.0, 104.0);
	return max(max(box.x, box.y), (box.x + box.y + 18.0) * 0.70710678);
}

float village_seg_dist(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / max(0.0001, dot(ab, ab)), 0.0, 1.0);
	return length(p - (a + ab * t));
}

float village_ne_path(vec2 q) {
	return min(village_seg_dist(q, vec2(78.0, -48.0), vec2(108.0, -56.0)),
		min(village_seg_dist(q, vec2(108.0, -56.0), vec2(124.0, -73.0)),
			village_seg_dist(q, vec2(124.0, -73.0), vec2(140.0, -92.0))));
}

float village_height(vec2 q, float atlas_h) {
	float y = atlas_h;
	float d_town = village_edge(q);
	if (d_town < 44.0) {
		y = mix(y, 18.35, 1.0 - smoothstep(6.0, 44.0, d_town));
	}
	float d_iza = length(q - vec2(140.0, -92.0)) - 20.0;
	if (d_iza < 24.0) {
		y = mix(y, 14.75, 1.0 - smoothstep(0.0, 24.0, max(0.0, d_iza)));
	}
	if (q.x > 72.0 && q.x < 152.0 && q.y > -104.0 && q.y < -36.0) {
		float d_lane = village_ne_path(q);
		if (d_lane < 18.0) {
			float t_ne = clamp((q.x - 104.0) / 34.0, 0.0, 1.0);
			float lane_y = mix(18.35, 14.75, smoothstep(0.0, 1.0, t_ne));
			y = mix(y, lane_y, 1.0 - smoothstep(5.0, 18.0, d_lane));
		}
	}
	if (q.y > 96.0 && q.y < 308.0 && abs(q.x) < 28.0) {
		float t_ramp = clamp((q.y - 104.0) / 192.0, 0.0, 1.0);
		float ease_t = t_ramp * t_ramp * (3.0 - 2.0 * t_ramp);
		float ramp_y = mix(18.35, 3.40, ease_t);
		float w_x = 1.0 - smoothstep(8.5, 28.0, abs(q.x));
		float w_z = smoothstep(96.0, 112.0, q.y) * (1.0 - smoothstep(297.0, 308.0, q.y));
		y = mix(y, ramp_y, w_x * w_z);
	}
	if (q.y > 392.0 && q.y < 444.0 && abs(q.x) < 22.0) {
		float t_sb = clamp((q.y - 404.0) / 36.0, 0.0, 1.0);
		float sb_y = mix(3.40, 7.20, smoothstep(0.0, 1.0, t_sb));
		float w_sb = (1.0 - smoothstep(7.5, 22.0, abs(q.x))) * smoothstep(392.0, 401.0, q.y) * (1.0 - smoothstep(414.0, 444.0, q.y));
		y = mix(y, sb_y, w_sb);
	}
	return y;
}

// Macro strata are band-limited; distant mobile tiles evaluate exactly the
// same three world projections per vertex and interpolate the result.
vec3 slate_projections(vec3 p, vec3 n, vec2 offset, float mip) {
	vec3 weights=n*n; weights*=weights;
	weights/=max(.001,dot(weights,vec3(1.)));
	vec2 scale=vec2(1./641.,1./312.);
	return textureLod(geology_atlas,p.xz*scale+offset,mip).rgb*weights.y
		+textureLod(geology_atlas,p.zy*scale+offset+.23,mip).rgb*weights.x
		+textureLod(geology_atlas,p.xy*scale+offset-.17,mip).rgb*weights.z;
}

#include "res://shaders/weather_light.gdshaderinc"

void vertex() {
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xz;
	vec2 uv = atlas_uv(p);
	vec2 terrain = height_and_band(uv);
	vec2 local = p - vec2(2040., 630.);
	vec2 slope = textureLod(slope_atlas, (uv*1024.+.5)/1025., 0.).rg * 2. - 1.;
	vec3 normal = vec3(slope.x, sqrt(max(.0001, 1.-dot(slope,slope))), slope.y);
	float y = terrain.x;
	vec2 edge = clamp(p,vec2(-8500.,-5700.),vec2(3500.,4300.));
	horizon_distance = length(p-edge);
	if (horizon_distance > .0) {
		float relief = (sin(p.x*.0013+p.y*.0005)*sin(p.y*.0015-p.x*.00048)*.54
		             + sin(p.x*.00062-p.y*.00092)*.46);
		float grade = smoothstep(0.,2350.,horizon_distance);
		y = max(-3.,mix(y,287.+relief*378.,grade));
		normal = normalize(mix(normal,vec3(.22*cos(p.x*.0016),1.,.19*sin(p.y*.0018)),grade));
	}
	if (abs(local.x - 3.) < 91. && abs(local.y + 9.) < 99.) {
		y = terrace_height(p, terrain.x);
		vec2 step_x = vec2(.42, 0.);
		vec2 step_z = step_x.yx;
		float dx = terrace_height(p + step_x, terrain.x - normal.x/normal.y*.42);
		float dz = terrace_height(p + step_z, terrain.x - normal.z/normal.y*.42);
		normal = normalize(vec3(y-dx,.42,y-dz));
		// The old stair ditch has a 2:1-grade bank over a short span. Keep
		// that exact collision/shape and only soften its over-dark rock
		// shading; do not change the sun, the stairs, or other slopes.
		float side=abs(local.x);
		float bank=smoothstep(4.5,5.6,side)*(1.-smoothstep(8.6,11.8,side));
		bank*=smoothstep(41.,46.,local.y)*(1.-smoothstep(58.5,64.8,local.y));
		float steep=smoothstep(.54,.87,abs(normal.x));
		vec3 loam_normal=normalize(vec3(normal.x*.39,normal.y+.50,normal.z*.74));
		normal=normalize(mix(normal,loam_normal,bank*steep*.83));
	}
	hakurei_canopy=0.;
	vec2 hill_uv=(local-hakurei_region.xy)/hakurei_region.zw;
	if (all(greaterThan(hill_uv,vec2(0.))) && all(lessThan(hill_uv,vec2(1.)))) {
		vec4 ridge=hakurei_relief(hill_uv);
		y+=ridge.x;
		normal=normalize(vec3(normal.x/max(.035,normal.y)-ridge.y,1.,normal.z/max(.035,normal.y)-ridge.z));
		hakurei_canopy=ridge.w;
	}
	vec2 manor=p-scarlet_terrace.xy;
	if (abs(manor.x)<scarlet_deck_dimensions.x+scarlet_grade_profile.y+.43
			&& abs(manor.y-scarlet_deck_dimensions.y)<scarlet_deck_dimensions.z+scarlet_grade_profile.y+.43) {
		y=scarlet_height(manor,terrain.x);
		float dx=scarlet_height(manor+vec2(.42,0.),terrain.x-normal.x/normal.y*.42);
		float dz=scarlet_height(manor+vec2(0.,.42),terrain.x-normal.z/normal.y*.42);
		normal=normalize(vec3(y-dx,.42,y-dz));
	}
	vec2 vq = p - vec2(-2520.0, -900.0);
	if (vq.x > -159.0 && vq.x < 195.0 && vq.y > -153.0 && vq.y < 453.0) {
		y = village_height(vq, terrain.x);
		float ny_safe = max(0.035, normal.y);
		float dx = village_height(vq + vec2(0.42, 0.0), terrain.x - normal.x / ny_safe * 0.42);
		float dz = village_height(vq + vec2(0.0, 0.42), terrain.x - normal.z / ny_safe * 0.42);
		normal = normalize(vec3(y - dx, 0.42, y - dz));
	}
	if((abs(p.x+1590.)<475. && abs(p.y-3668.)<439.) || (abs(p.x+2295.)<149. && abs(p.y+1410.)<172.) || (abs(p.x+145.)<370. && abs(p.y-2386.)<385.)) {
		float base=y;
		y=precinct_height(p,base);
		float dx=precinct_height(p+vec2(.42,0.),base-.42*normal.x/max(.035,normal.y));
		float dz=precinct_height(p+vec2(0.,.42),base-.42*normal.z/max(.035,normal.y));
		normal=normalize(vec3(y-dx,.42,y-dz));
	}
	VERTEX.y += y;
	NORMAL = normal;
	world_point = vec3(p.x, VERTEX.y, p.y);
	cloud_penumbra=sky_occlusion(world_point);
	terrain_shadow=ridge_visibility(p);
	bounce_tint=hemisphere_fill(normal,world_point,genso_daylight,vec3(1.));
	far_strata=vec3(.5);
	if ((low_cost || genso_visual_quality < .36) && distance(world_point,CAMERA_POSITION_WORLD)>105.) {
		// A single broad oblique bed at distant vertices. Nearby cliffs blend
		// back to the fragment shading before the terrain reaches this range.
		vec2 strata_uv = vec2(p.x*.70-p.y*.45, world_point.y+p.x*.16+p.y*.09);
		far_strata = textureLod(geology_atlas,strata_uv/vec2(528.,354.),2.).rgb;
	}
	rock_normal = normal.xz;
	float forest = 1.-smoothstep(.53,1.18,length((p-vec2(-3200.,1100.))/vec2(1700.,1150.)));
	forest=max(forest,hakurei_canopy*.68);
	float yard = (1.-smoothstep(43.,49.,abs(local.x-3.)))
	            * (1.-smoothstep(49.,56.,abs(local.y+7.)));
	biome = vec4(terrain.y, forest, yard, 1.-normal.y);
}

vec3 micro_relief(vec2 uv, vec2 tile, vec2 footprint_x, vec2 footprint_y) {
	// Each 384px tile has a 64px repeat gutter in its 512px slot.
	// Take source derivatives before wrapping to avoid a seam in mip selection.
	vec2 location = vec2(.0625) + tile*.5 + fract(uv)*.375;
	return textureGrad(surface_relief, location, footprint_x*.375, footprint_y*.375).rgb;
}

// The signed path spans 80 m per byte. Interpolate the four texels in
// shader precision near the camera so road shoulders do not show 31 cm steps.
float road_offset(vec2 p, float dist) {
	vec2 grid=atlas_uv(p)*1024.;
	if (dist>=68.) { return (textureLod(slope_atlas,(grid+.5)/1025.,0.).b-.5)*80.; }
	ivec2 a=min(ivec2(grid),ivec2(1023));
	vec2 t=grid-vec2(a);
	float left=mix(texelFetch(slope_atlas,a,0).b,texelFetch(slope_atlas,a+ivec2(0,1),0).b,t.y);
	float right=mix(texelFetch(slope_atlas,a+ivec2(1,0),0).b,texelFetch(slope_atlas,a+ivec2(1,1),0).b,t.y);
	return (mix(left,right,t.x)-.5)*80.;
}

void fragment() {
	vec3 wp = world_point;
	// The reflected, below-water viewpoint only sees the exposed mountains.
	if (!diving && CAMERA_POSITION_WORLD.y < 0. && wp.y < .02) { discard; }
	vec2 p = wp.xz;
	float eye_dist = distance(wp, CAMERA_POSITION_WORLD);
	bool compact = low_cost || genso_visual_quality < .36;
	bool polished = genso_visual_quality > .57 && !low_cost;
	bool near_mobile = low_cost && genso_visual_quality > .70;
	// Calculate footprints in uniform flow, including for tiles that cross a
	// material boundary or approach the horizon.
	vec3 fw = fwidth(wp);
	float off_atlas = smoothstep(0.,2400.,horizon_distance);
	// Warp an independent kilometre-scale paint field to break repeated motifs.
	vec3 regions = texture(brush_atlas, p / 874.0 + .067*vec2(sin(p.y*.0021),sin(p.x*.0017))).rgb;
	vec3 brush = texture(brush_atlas, p / 209.0 + vec2(.27,.38)).rgb;
	float crowns = brush.g * .62 + regions.b * .38;
	float slope = biome.w;
	float woodland = biome.y*(.59+.41*smoothstep(.20,.72,regions.r*.69+brush.g*.31));
	float alpine = smoothstep(660., 1140., wp.y + brush.r * 170.);
	float crag = smoothstep(.095, .36, slope + (brush.r-.5)*.11);
	float forest_belt = smoothstep(.16,.48,regions.r*.67 + brush.r*.33)
	                    * (1.-smoothstep(645., 945., wp.y)) * (1.-smoothstep(.10,.29,slope));
	float forest_cover = max(woodland*.96, forest_belt*.82);
	float tree_cover = forest_cover * smoothstep(78., 260., eye_dist);
	// Summer herb meadows occupy warm open slopes. Cool dark cedar stands
	// sit behind them, with old purple-brown humus beneath the canopy.
	float eastern_meadow = 1.-smoothstep(.38,1.65,length((p-vec2(1250.,980.))/vec2(4700.,2500.)));
	float meadow = smoothstep(.28,.69,regions.r*.58 + brush.r*.42 + eastern_meadow*.16)
	             * (1.-smoothstep(720.,1250.,wp.y));
	float high_grass = smoothstep(250.,900.,wp.y)*(1.-alpine);
	float meadow_tone = dot(brush.rg,vec2(.48,.52));
	vec3 grass_base = meadow_pigment(meadow_tone,biome.y);
	vec3 sunbleached = mix(vec3(.195,.235,.142),vec3(.315,.335,.188),crowns);
	vec3 upland = mix(grass_base,sunbleached,clamp(meadow*.38+high_grass*.37,0.,1.));
	vec3 forest_color = mix(vec3(.105,.158,.122),vec3(.195,.248,.162),crowns);
	vec3 cover = mix(upland,forest_color,tree_cover*(1.-.45*meadow));
	float heath = 1.-smoothstep(.49,1.18,length((p-vec2(-4310.,-290.))/vec2(2200.,1130.)));
	heath *= smoothstep(.41,.72,crowns)*(1.-smoothstep(.06,.21,slope));
	heath *= smoothstep(4.,42.,wp.y)*(1.-smoothstep(350.,680.,wp.y));
	cover = mix(cover, mix(vec3(.310,.295,.268),vec3(.415,.392,.352),brush.g), heath*.48);
	float path = 0.;
	float lamp_floor=0.;
	vec2 shrine_route_uv=(p-vec2(2040.,630.)-hakurei_approach_region.xy)/hakurei_approach_region.zw;
	vec2 shrine_route_dx=dFdx(shrine_route_uv);
	vec2 shrine_route_dy=dFdy(shrine_route_uv);
	vec3 shrine_track=vec3(0.);
	if (all(greaterThan(shrine_route_uv,vec2(0.))) && all(lessThan(shrine_route_uv,vec2(1.)))) {
		shrine_track=textureGrad(hakurei_approach_mask,shrine_route_uv,shrine_route_dx,shrine_route_dy).rgb;
	}
	// Salt-free river and lake shore: the dry transition follows the same
	// absolute water datum as the mesh, independent of the camera or tide tint.
	float bank_height = wp.y + (brush.r-.5)*.46;
	float beach = 1.-smoothstep(.22, 1.35, bank_height);
	float shore_bank = (1.-smoothstep(3.,58.,wp.y))*eastern_meadow;
	float wet = (1.-smoothstep(.05, .64, wp.y + (brush.g-.5)*.43))*beach;
	vec3 sand = mix(vec3(.310,.300,.245),vec3(.440,.420,.345),brush.b);
	vec3 soil = mix(vec3(.395,.310,.215),vec3(.305,.232,.168),woodland)*(.82+.37*brush.b);
	vec2 uv = p * .33 + (brush.rg-.5)*.48;
	vec2 footprint_x = dFdx(uv);
	vec2 footprint_y = dFdy(uv);
	// Stable, metre-scale washes break the repeat between the atlas and individual blades.
	vec3 wash = brush;
	if (!compact || eye_dist < 255.) {
		vec3 near_wash = texture(brush_atlas, p * .031 + regions.rg * .09).rgb;
		wash = mix(brush,near_wash,1.-smoothstep(165.,255.,eye_dist));
	}
	float patch = smoothstep(.28,.71,wash.g*.66 + wash.b*.34);
	float nearby = 1.-smoothstep(compact ? 50. : 103., compact ? 120. : 235., eye_dist);
	// Material coordinates belong to the land. Slightly warp each repeat and
	// filter before the path/shore decisions to avoid distance-band seams.
	vec2 mark_uv = p*.213 + wash.rb*.105;
	vec2 mark_dx = dFdx(mark_uv), mark_dy = dFdy(mark_uv);
	vec4 marks = vec4(.46,.5,.5,.84);
	float underleaf = 0.;
	float sunlit = smoothstep(.04,.46,genso_sun_direction.y)*genso_daylight;
	float surface_fade = (1.-smoothstep(.014,.082,max(length(mark_dx),length(mark_dy))))*nearby;
	if (nearby > .001) {
		marks = textureGrad(surface_marks,mark_uv,mark_dx,mark_dy);
		float dry = meadow*.18 + shore_bank*.09;
		float grass_value = marks.r;
		if (polished || (near_mobile && eye_dist < 48.)) {
			mat2 tilt = mat2(vec2(.77,-.64),vec2(.64,.77));
			float broken = textureGrad(surface_marks,tilt*mark_uv*.61+.38,tilt*mark_dx*.61,tilt*mark_dy*.61).r;
			grass_value=mix(grass_value,broken,.42*patch);
		}
		// A broad soft penumbra under woodland crowns, tied to the solar
		// track. One near-field tap, no screen-space projection or new light.
		if (woodland>.03 && sunlit>.01 && eye_dist<93.) {
			vec2 light_uv=p*.046 + genso_sun_direction.xz*.43 + brush.rg*.22;
			float gaps=textureGrad(surface_marks,light_uv,footprint_x*.20,footprint_y*.20).a;
			underleaf=(1.-smoothstep(.23,.84,gaps))*woodland*sunlit
				*(1.-smoothstep(49.,93.,eye_dist))*(1.-biome.z);
		}
		float earth_value = brush.r;
		if (!compact || biome.x < 10.1 || woodland > .28) {
			vec3 earth = textureGrad(earth_tile,uv*.93+.21,footprint_x*.93,footprint_y*.93).rgb;
			earth_value = dot(earth,vec3(.29,.55,.16));
		}
		vec3 grass = grass_base * (.57 + grass_value*.88);
		grass *= mix(vec3(.68,.82,.98),vec3(1.12,1.06,.86),patch);
		grass += vec3(.018,.020,.004) * smoothstep(.57,.76,grass_value) * patch;
		grass += vec3(.024,.022,.008)*dry;
		grass = mix(grass, vec3(.24,.25,.20)*(.80+earth_value*.42),woodland*.12);
		if (beach > .002) {
			float sand_value = dot(texture(sand_tile,uv*1.29).rgb,vec3(.29,.55,.16));
			sand *= .75+.46*sand_value;
		}
		soil *= .52+1.06*earth_value;
		soil *= mix(vec3(.82,.84,.91),vec3(1.16,1.09,.94),smoothstep(.21,.76,wash.b));
		cover = mix(cover, grass, nearby);
	}
	sand = mix(sand, sand*vec3(.69,.79,.84)+vec3(.014,.027,.026), wet*.9);
	cover = mix(cover, sand, beach);
	if (biome.x < 10.1) {
		float signed_offset = road_offset(p,eye_dist);
		float range_mask = 1.-smoothstep(8.0,10.1,biome.x);
		float softness = max(.81, min(6.,eye_dist*.00095));
		// Brush-shaped margins reveal earthen streaks between moss and grass.
		float edge_wear = ((crowns-.5)*.74 + (wash.g-.5)*1.54 + (wash.b-.5)*.66)*nearby;
		edge_wear += ((marks.r-.46)*.76+(marks.a-.55)*.37)*surface_fade;
		path = (1.-smoothstep(1.8-softness,1.8+softness,abs(signed_offset)+(brush.g-.5)*.83+edge_wear))*range_mask;
	}
	cover *= mix(vec3(.92,.96,.97),vec3(1.064,1.037,.963),smoothstep(.24,.74,regions.b));
	path*=1.-shrine_track.g;
	float verge = 4.*path*(1.-path);
	cover = mix(cover, soil*mix(.91,1.12,patch)*mix(.94,1.07,regions.r), path);
	cover *= 1.-.17*verge*nearby;
	if (biome.z > .001) {
		vec3 gravel = textureGrad(gravel_tile,p*.35,shrine_route_dx*hakurei_approach_region.zw*.35,
			shrine_route_dy*hakurei_approach_region.zw*.35).rgb;
		float grains = dot(gravel,vec3(.25,.58,.17));
		vec3 courtyard = vec3(.550,.527,.479)*(.49+grains*1.08);
		courtyard = mix(courtyard,vec3(.56,.478,.402)*(.66+.91*grains),brush.r*.35);
		courtyard *= mix(vec3(.87,.91,.97),vec3(1.06,1.03,.96),patch);
		vec2 q=p-vec2(2040.,630.);
		vec2 a=abs(q);
		// A raked gravel walk rather than a rectangular field. Gardens
		// follow the old stone approaches; no new tiles or ground meshes.
		float shoulder=(wash.g-.5)*2.3+(grains-.42)*.91;
		float path_core=abs(q.x)+shoulder;
		float recess=smoothstep(25.,31.,q.y);
		float axis=1.-smoothstep(3.29,5.77,path_core+recess*2.);
		float cross_path=(1.-smoothstep(1.35,3.08,abs(q.y-11.94)+shoulder))*
			(1.-smoothstep(24.,29.,abs(q.x-4.8)));
		float hall=1.-smoothstep(5.62,7.25,max(a.x,abs(q.y+3.5))+shoulder);
		float cottage=1.-smoothstep(0.,3.36,max(abs(q.x-29.)-11.6,abs(q.y+17.)-7.3)+shoulder);
		float apron=max(hall,max(axis*(1.-smoothstep(28.,32.,q.y)),max(cross_path,cottage)));
		float moss=smoothstep(.29,.70,wash.g*.64+grains*.36);
		float flecks=smoothstep(.34,.76,grains*.85+wash.b*.15);
		courtyard=mix(courtyard*vec3(.75,.81,.92),courtyard*vec3(1.04,1.,.95),flecks);
		vec3 mulch=mix(vec3(.141,.183,.12),vec3(.251,.284,.162),moss);
		mulch*=.74+.61*grains;
		courtyard=mix(mulch,courtyard*vec3(.82,.835,.84),apron);
		float roots=smoothstep(3.25,5.55,a.x)*(1.-smoothstep(5.93,8.37,a.x));
		float base=1.-smoothstep(0.,1.21,max(a.x-5.24,abs(q.y+3.38)-4.59));
		float edge=1.-smoothstep(2.08,2.7,a.x);
		courtyard*=1.-.30*roots-.36*base-.22*edge;
		cover=mix(cover,courtyard,biome.z*.96);
		if(genso_daylight<.87) {
			lamp_floor=hakurei_footlight(vec3(q.x,wp.y-shrine_floor,q.y))*biome.z;
		}
	}
	// Oblique strata cross the high cliffs. Geological variation is tied
	// to the elevation and position, rather than a view-driven projection.
	float lake = 1.0-smoothstep(1.03,1.42,min(length(p/vec2(750.,890.)),length((p-vec2(-135.,-1180.))/vec2(615.,740.))));
	float bluff = lake * smoothstep(.8,2.8,bank_height) * (1.-smoothstep(10.,24.,wp.y));
	bluff *= smoothstep(.013,.091,slope+(brush.r-.50)*.031);
	float bare = max(max(crag, alpine*(.40+.38*brush.r)),bluff);
	if (bare > .012) {
		vec2 rock_coord = vec2(dot(p,vec2(.88,-.473))+wp.y*.58,
		                      wp.y*.80+dot(p,vec2(.067,.068))+(regions.r-.5)*55.);
		vec3 N=abs(vec3(rock_normal.x,sqrt(max(.0001,1.-dot(rock_normal,rock_normal))),rock_normal.y));
		vec3 strata=far_strata;
		float coarse=compact ? smoothstep(190.,340.,eye_dist) : 0.;
		if (coarse<.999) {
			float mip=max(0.,log2(max(1.,length(fw)*.95)));
			vec3 close_bed;
			if (compact) {
				vec2 strata_uv=vec2(p.x*.70-p.y*.45,wp.y+p.x*.16+p.y*.09);
				close_bed=textureLod(geology_atlas,strata_uv/vec2(528.,354.),mip).rgb;
			} else {
				close_bed=slate_projections(wp,N,regions.bg*.12,mip);
			}
			strata=mix(close_bed,far_strata,coarse);
		}
		float lamina = smoothstep(.20,.82,strata.r*.72+brush.r*.28);
		float mineral = mix(.49,lamina,geology_strength);
		float veins = smoothstep(.38,.87,strata.g) * .105 * geology_strength;
		float cool_face = smoothstep(-.30,.49,rock_normal.y*.6-rock_normal.x);
		vec3 stone = mix(vec3(.155,.182,.222),vec3(.345,.348,.328),mineral+veins);
		stone = mix(stone,stone*vec3(.88,.95,1.06),cool_face*.82);
		float high_rock = smoothstep(1000.,1510.,wp.y+(strata.r-.5)*215.);
		vec3 crest = mix(vec3(.225,.252,.295),vec3(.435,.428,.398),mineral);
		stone = mix(stone,crest,high_rock*.88);
		vec3 slate = mix(vec3(.142,.172,.206),vec3(.312,.338,.352),mineral);
		stone = mix(stone,slate*(.94+.1*lamina),bluff);
		float fissure = smoothstep(.48,.76,strata.b);
		float quartz = smoothstep(.56,.86,strata.g)*(1.-fissure);
		stone *= 1.-fissure*(.18+.14*cool_face)*geology_strength;
		stone += vec3(.089,.091,.085)*quartz*nearby;
		stone *= mix(vec3(.91,.96,1.04),vec3(1.09,1.04,.92),patch);
		if (!compact && eye_dist < 510.) {
			vec2 face_xz = texture(slope_atlas,(atlas_uv(p)*1024.+.5)/1025.).rg*2.-1.;
			vec3 face = vec3(face_xz.x,sqrt(max(.0001,1.-dot(face_xz,face_xz))),face_xz.y);
			NORMAL = normalize(mix(NORMAL,mat3(VIEW_MATRIX)*face,bare*.88*(1.-smoothstep(310.,510.,eye_dist))*(1.-hakurei_canopy*.84)));
		}
		if (polished && nearby>.01) {
			stone *= mix(vec3(1.), texture(gravel_tile, rock_coord*.24).rgb*.88+.64,nearby*.82);
		}
		// Weathered fans retain greener cracks and tawny deposits at the
		// lower edges of rock outcrops.
		float talus = smoothstep(.36,.74,strata.b)*(1.-smoothstep(.21,.48,slope))*(1.-high_rock);
		stone = mix(stone,mix(vec3(.41,.459,.353),vec3(.569,.526,.408),brush.b),talus*.46);
		// Wind-scoured slate, pale bedding edges and ochre lichen in the Youkai massif.
		float mountain = smoothstep(1700.,3200.,-p.y)*smoothstep(1100.,3200.,-p.x);
		float bed = (wp.y+.19*p.x-.12*p.y)*.042 + (regions.g-.5)*3.1 + (brush.b-.5)*.38;
		float layer = abs(fract(bed)-.5);
		float aa = clamp(fwidth(bed),.012,.25);
		float shelf = (1.-smoothstep(.038,.038+aa,layer))*(1.-smoothstep(.13,.42,aa));
		float seam = smoothstep(.53,.83,strata.b)*smoothstep(.29,.70,slope);
		vec3 schist = mix(stone*vec3(.78,.86,.99),stone*vec3(1.12,1.045,.92),smoothstep(.16,.84,lamina+.22*(regions.g-.5)));
		schist += vec3(.105,.095,.076)*shelf*(.3+.7*lamina);
		schist *= 1.-.17*seam;
		float lichen = smoothstep(.53,.74,brush.g*.55+strata.g*.45)*(1.-smoothstep(.26,.70,slope));
		stone = mix(stone,mix(schist,vec3(.50,.49,.345),lichen*.52),mountain);
		cover = mix(cover,stone,bare*(1.-biome.z)*(1.-.85*beach));
	}
	if (hakurei_canopy>.008) {
		// Ground understory on the new forested slopes, including in the
		// compact profile and before distant tree batches finish streaming.
		// Rocky ravines and exposed spurs still show their original strata.
		float moss_belt=clamp(hakurei_canopy*1.72,0.,1.);
		moss_belt*=1.-smoothstep(.25,.62,slope)*.58;
		float leaf_wash=smoothstep(.17,.87,regions.g*.41+brush.b*.59);
		vec3 understory=mix(vec3(.121,.219,.153),vec3(.263,.355,.217),leaf_wash);
		cover=mix(cover,understory,moss_belt*.88*(1.-biome.z));
	}
	// The wooded north ridge remains in blue-green aerial perspective
	// behind the eaves even when the far trees have not streamed in.
	// Reuse the same three scales of atlas pigment; no extra texture taps.
	vec2 ridge_local=p-vec2(2040.,630.);
	if (ridge_local.y < -63. && ridge_local.y > -930. && abs(ridge_local.x)<645.) {
		float ridge_area=smoothstep(63.,164.,-ridge_local.y)*(1.-smoothstep(669.,930.,-ridge_local.y))
			*(1.-smoothstep(411.,645.,abs(ridge_local.x)));
		float exposure=smoothstep(.32,.68,brush.r*.34+wash.g*.33+brush.g*.33);
		float crags=smoothstep(.33,.60,slope+.15*(regions.g-.5));
		vec3 cedar_bank=mix(vec3(.094,.178,.149),vec3(.24,.284,.187),exposure);
		vec3 ridge_color=mix(cedar_bank,cover*vec3(.60,.72,.80),crags*.84);
		cover=mix(cover,ridge_color,ridge_area*(.38+.53*smoothstep(60.,188.,eye_dist)));
	}
	// Packed earth on the existing forest switchback, washing into worn
	// gravel only at the foot of the original stone staircase.
	if (shrine_track.r>.003) {
		vec2 grit_uv=p*.44+vec2(.19,-.27);
		vec2 gdx=shrine_route_dx*hakurei_approach_region.zw*.44;
		vec2 gdy=shrine_route_dy*hakurei_approach_region.zw*.44;
		vec3 grit=textureGrad(gravel_tile,grit_uv,gdx,gdy).rgb;
		float grain=dot(grit,vec3(.26,.58,.16));
		vec3 warm=mix(vec3(.302,.250,.171),vec3(.485,.420,.301),grain);
		vec3 toe=mix(vec3(.335,.346,.309),vec3(.548,.530,.479),grain);
		vec3 lane=mix(warm,toe,shrine_track.b*.90);
		lane*=mix(.88,1.10,patch);
		cover=mix(cover,lane,shrine_track.r*.94);
	}
	// One local route stamp, painted onto the same continuous terrain: no
	// extra mesh, gray ring or raised edges. The stamp contains soft borders.
	float trail_weight=0.;
	vec2 q_gate=p-scarlet_terrace.xy;
	float gate_z=scarlet_deck_dimensions.y+scarlet_deck_dimensions.z;
	// The original trail stamp stops just right of the gate. The parapet
	// continues, so compute its planted shoulder independently of that stamp.
	if (abs(q_gate.x)<59. && abs(q_gate.y-gate_z)<4.6) {
		float wall_band=(1.-smoothstep(.18,4.6,abs(q_gate.y-gate_z)))*
			smoothstep(2.18,3.4,abs(q_gate.x))*(1.-smoothstep(51.,59.,abs(q_gate.x)));
		cover*=mix(vec3(1.),vec3(.48,.62,.55),wall_band);
	}
	vec2 trail_uv=(q_gate-scarlet_trail_region.xy)/scarlet_trail_region.zw;
	vec2 grad_x=dFdx(trail_uv);
	vec2 grad_y=dFdy(trail_uv);
	if (trail_uv.x>0. && trail_uv.x<1. && trail_uv.y>0. && trail_uv.y<1.) {
		vec2 packed_uv=vec2(.5+clamp(trail_uv.x,.001,.999)*.5,trail_uv.y);
		float track=textureGrad(sun_paths,packed_uv,grad_x*vec2(.5,1.),grad_y*vec2(.5,1.)).a;
		float gate_proximity=1.-smoothstep(2.,13.,abs(q_gate.y-gate_z));
		float bay=gate_proximity*(1.-smoothstep(1.79,2.46,abs(q_gate.x)));
		track=max(track,bay);
		if (track>.004) {
			vec2 gravel_uv=p*.47+vec2(.29,.41);
			vec3 grit=textureGrad(gravel_tile,gravel_uv,grad_x*scarlet_trail_region.zw*.47,
				grad_y*scarlet_trail_region.zw*.47).rgb;
			float grains=dot(grit,vec3(.24,.58,.18));
			float aggregate=smoothstep(.21,.73,grains);
			track*=mix(.61+.43*aggregate,1.,smoothstep(.19,.76,track));
			trail_weight=track;
			vec3 fines=mix(vec3(.315,.268,.203),vec3(.578,.527,.437),aggregate);
			float apron=gate_proximity;
			fines=mix(fines,vec3(.535,.476,.404)*(.72+.65*grains),apron);
			fines*=mix(vec3(.88,.89,.93),vec3(1.,.97,.95),wash.g);
			vec3 worn=fines*mix(.90,1.10,patch);
			worn=mix(worn,worn*vec3(.82,.87,.87),wet*.6+smoothstep(.90,1.,trail_uv.y)*.20);
			cover=mix(cover,worn,track*.96);
		}
	}

	// Human Village (人间之里): Edo bluestone & granite flagstone boulevards, Dragon God Plaza,
	// raked courtyard gravel, NE Night Sparrow bamboo lane & warm evening lantern pools.
	vec2 v_grit_uv = p * 0.42 + vec2(0.13, -0.21);
	vec2 v_grit_dx = dFdx(v_grit_uv);
	vec2 v_grit_dy = dFdy(v_grit_uv);
	vec2 vq_f = p - vec2(-2520.0, -900.0);
	if (vq_f.x > -156.0 && vq_f.x < 188.0 && vq_f.y > -150.0 && vq_f.y < 446.0) {
		float v_edge = village_edge(vq_f);
		float v_town = 1.0 - smoothstep(-1.5, 4.5, v_edge);
		float v_street = 0.0;
		float jitter_s = (wash.g - 0.5) * 0.55;
		if (v_edge < 5.0) {
			if(abs(vq_f.x)<72.0){
				float bank=min(abs(vq_f.y-4.5),abs(vq_f.y-24.5));
				float cross_st=min(abs(vq_f.y+60.),abs(vq_f.y-60.));
				v_street=max(v_street,1.-smoothstep(3.6,4.6,min(bank,cross_st)+jitter_s));
			}
			float plaza_d = max(max(abs(vq_f.x), abs(vq_f.y)) - 22.5, (abs(vq_f.x) + abs(vq_f.y) - 32.0) * 0.70710678);
			v_street = max(v_street, 1.0 - smoothstep(-0.3, 1.8, plaza_d + jitter_s * 0.5));
			if (vq_f.y >= -84.0 && vq_f.y <= 105.0) {
				v_street = max(v_street, 1.0 - smoothstep(6.7, 7.9, abs(vq_f.x) + jitter_s));
			}
			if (abs(vq_f.x) <= 105.0) {
				v_street = max(v_street, 1.0 - smoothstep(5.9, 7.1, abs(vq_f.y) + jitter_s));
			}
			if (abs(vq_f.x) <= 84.0) {
				v_street = max(v_street, 1.0 - smoothstep(4.3, 5.4, abs(vq_f.y - 48.0) + jitter_s));
				v_street = max(v_street, 1.0 - smoothstep(4.3, 5.4, abs(vq_f.y + 48.0) + jitter_s));
			}
			if (abs(vq_f.y) <= 80.0) {
				v_street = max(v_street, 1.0 - smoothstep(3.9, 5.0, abs(abs(vq_f.x) - 78.0) + jitter_s));
			}
		}
		if (vq_f.x > 72.0 && vq_f.x < 164.0 && vq_f.y > -116.0 && vq_f.y < -36.0) {
			v_street = max(v_street, 1.0 - smoothstep(3.0, 4.6, village_ne_path(vq_f) + jitter_s));
			v_street = max(v_street, 1.0 - smoothstep(13.0, 17.5, length(vq_f - vec2(140.0, -92.0)) + jitter_s));
		}
		if (vq_f.y >= 100.0 && vq_f.y <= 304.0) {
			v_street = max(v_street, 1.0 - smoothstep(5.6, 7.3, abs(vq_f.x) + jitter_s));
		}
		if (vq_f.y >= 398.0 && vq_f.y <= 442.0) {
			v_street = max(v_street, 1.0 - smoothstep(5.2, 7.0, abs(vq_f.x) + jitter_s));
		}
		float v_any = max(v_town, v_street);
		if (v_any > 0.004) {
			vec3 v_grit = textureGrad(gravel_tile, v_grit_uv, v_grit_dx, v_grit_dy).rgb;
			float v_grain = dot(v_grit, vec3(0.26, 0.56, 0.18));
			// Manicured compound earth, moss gardens & raked courtyard gravel
			float moss_patch = smoothstep(0.28, 0.72, wash.g * 0.65 + v_grain * 0.35);
			vec3 yard_moss = mix(vec3(0.155, 0.215, 0.132), vec3(0.285, 0.315, 0.195), moss_patch) * (0.78 + 0.48 * v_grain);
			vec3 yard_gravel = vec3(0.455, 0.432, 0.388) * (0.62 + 0.78 * v_grain);
			float hieda_court = (1.0 - smoothstep(42.0, 46.0, abs(vq_f.x))) * smoothstep(-94.0, -90.0, vq_f.y) * (1.0 - smoothstep(-61.0, -57.0, vq_f.y));
			vec3 compound_ground = mix(yard_moss, yard_gravel, clamp(0.46 + 0.42 * hieda_court + (brush.r - 0.5) * 0.3, 0.0, 1.0));
			// Cut Edo bluestone & granite flagstones with subtle mortar joints near camera
			vec2 grid = vq_f * vec2(1.06, 1.48);
			grid.x += 0.5 * mod(floor(grid.y), 2.0);
			vec2 seam = abs(fract(grid) - 0.5);
			float edge_d = 0.5 - max(seam.x, seam.y);
			float aa = max(max(length(v_grit_dx), length(v_grit_dy)) * 2.8, 0.005);
			float joint = (1.0 - smoothstep(0.003, 0.020 + aa, edge_d)) * (1.0 - smoothstep(0.025, 0.14, aa));
			float tone = fract(dot(floor(grid), vec2(0.37259, 0.61723)));
			vec3 flagstone = mix(vec3(0.32, 0.323, 0.323), vec3(0.508, 0.481, 0.453), smoothstep(0.24, 0.76, v_grain));
			flagstone *= mix(vec3(0.94, 0.96, 1.01), vec3(1.05, 1.01, 0.95), patch);
			flagstone *= 1.0 + (tone - 0.5) * 0.095 * nearby - 0.28 * joint;
			vec3 v_surface = mix(compound_ground, flagstone, v_street);
			cover = mix(cover, v_surface, v_any * 0.96);
			trail_weight = max(trail_weight, max(v_street, v_town * 0.62));
			if (genso_daylight < 0.87) {
				float d_plz = 1.0 - smoothstep(6.0, 26.0, length(vq_f));
				float d_iza_l = 1.0 - smoothstep(4.0, 22.0, length(vq_f - vec2(140.0, -92.0)));
				float d_avenue = v_street * (1.0 - smoothstep(92.0, 145.0, max(abs(vq_f.x), abs(vq_f.y) * 0.75)));
				lamp_floor = max(lamp_floor, clamp(d_plz * 0.75 + d_iza_l * 1.05 + d_avenue * 0.36, 0.0, 1.15));
			}
		}
	}

	// The green and blue channels are signed stamps. A raised centre and
	// darker outline read as gravel or a folded leaf even in diffuse shade.
	if (surface_fade>.001) {
		float tread = max(path,max(trail_weight,shrine_track.r));
		float mineral = max(max(tread,biome.z),max(beach,bare));
		float pebble = (marks.g-.5)*surface_fade*mix(.24,1.,mineral);
		cover *= 1.+pebble*1.15;
		cover += vec3(.091,.097,.110)*max(pebble,0.);
		float litter=(marks.b-.5)*surface_fade*(1.-beach)*(1.-bare)
			*max(woodland,biome.z*.57)*(.38+.62*smoothstep(.22,.70,wash.g+.24*verge));
		vec3 leaf = mix(vec3(.37,.196,.086),vec3(.78,.53,.182),smoothstep(.29,.71,wash.b));
		cover = mix(cover,leaf,clamp(litter*3.5,0.,.91));
		cover *= 1.+min(litter,0.)*1.19;
	}
	cover *= mix(vec3(1.),vec3(.73,.81,.88),underleaf);
	// Keep distant slopes clean, and fade high-frequency normals by pixel
	// coverage, not just world distance (prevents sparkle in a fast pan).
	float grain_distance = (1.-smoothstep(near_mobile ? 19. : (compact ? 11. : 24.),
			near_mobile ? 44. : (compact ? 27. : 64.),eye_dist))
		* (1.-smoothstep(.19,.96,length(fw.xz)));
	if (grain_distance > .001) {
		float trail=max(trail_weight,shrine_track.r);
		float rocky=max(max(bare,biome.z),trail);
		float soils=max(path,woodland);
		vec2 cell=vec2(0.);
		vec2 detail_uv=uv;
		float density=1.;
		float transition=0.;
		if (rocky>.30 && beach<.58) {
			cell=vec2(1.,1.);
			density=.35/.33;
			detail_uv=p*.35;
			if(trail>.30) {
				bool scarlet=trail_weight>shrine_track.r;
				density=(scarlet ? .47 : .44)/.33;
				detail_uv=scarlet ? p*.47+vec2(.29,.41) : p*.44+vec2(.19,-.27);
			}
			transition=smoothstep(.30,.73,rocky);
		} else if (beach>.24) {
			cell=vec2(0.,1.);
			density=1.29;
			detail_uv=uv*density;
			transition=smoothstep(.24,.73,beach);
		} else if (soils>.32) {
			cell=vec2(1.,0.);
			density=.93;
			detail_uv=uv*density+.21;
			transition=smoothstep(.32,.74,soils);
		}
		vec3 grain;
		// A second lookup only where polished materials meet. The portable
		// path softens relief at the edge with a single lookup.
		if (polished && transition > .001 && transition < .999) {
			grain=mix(micro_relief(uv,vec2(0.),footprint_x,footprint_y),
				micro_relief(detail_uv,cell,footprint_x*density,footprint_y*density),transition);
		} else if (transition > .50) {
			grain=micro_relief(detail_uv,cell,footprint_x*density,footprint_y*density);
		} else {
			grain=micro_relief(uv,vec2(0.),footprint_x,footprint_y);
		}
		float fade=polished ? 1. : mix(.54,1.,abs(transition-.5)*2.);
		float power=relief_strength*grain_distance*fade*mix(1.18,.48,wet)*(1.+.20*genso_visual_quality);
		vec2 gradient=(grain.rg-.5)*power;
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(gradient.x,0.,gradient.y));
		float concave=max(0.,.50-grain.b)*grain_distance;
		float crest=max(0.,grain.b-.50)*grain_distance;
		cover*=1.-concave*mix(.54,.27,wet);
		cover+=vec3(.086,.069,.039)*crest;
	}
	// Shape distant wooded foothills even when only the coarse tree LOD
	// is visible. Reuse the brush, slope and occlusion data already in hand.
	float tree_line=smoothstep(78.,340.,eye_dist)*(1.-smoothstep(550.,980.,wp.y));
	float canopy=tree_line*(1.-smoothstep(.14,.42,slope))*(1.-beach)*(1.-biome.z);
	float shield=smoothstep(.18,.78,regions.r*.46+brush.b*.34+wash.g*.20);
	cover*=mix(vec3(1.),mix(vec3(.58,.72,.71),vec3(.86,.92,.82),shield),canopy);
	vec3 valley_haze = mix(vec3(.192,.288,.354),vec3(.341,.392,.434),regions.r);
	cover = mix(cover,valley_haze,off_atlas);
	// Crossed sun caustics and depth-stratified silt. Only the swimming view
	// needs this branch. Reuse the terrain tile without another GLES sampler.
	float pool_light=0.;
	if (diving && wp.y < 0.) {
		float shade=smoothstep(0.,15.,-wp.y);
		vec2 ca=p*.143+genso_sun_direction.xz*wp.y*.092;
		vec3 sand_bed=texture(sand_tile,ca*2.9).rgb;
		float weed=smoothstep(.51,.75,wash.g*.67+brush.b*.33);
		cover=mix(sand_bed*vec3(.92,.98,.91),vec3(.13,.235,.20),weed*.81);
		cover*=mix(vec3(.84,1.,.99),vec3(.28,.59,.74),shade);
		vec2 a=ca+.09*sin(ca.yx*5.7+TIME*.79);
		float web=sin(a.x*9.+a.y*3.+TIME)+sin(a.y*11.-a.x*4.-TIME*.9);
		pool_light=(1.-smoothstep(.02,.24+fwidth(web),abs(web)))*(1.-shade)
			*(1.-smoothstep(9.,24.,eye_dist))*genso_daylight;
	}
	// Cool slate strata at altitude. Keep individual sunlit mountain
	// faces distinguishable through long-distance haze.
	float peak=smoothstep(102.,640.,wp.y)*(1.-biome.z);
	float range_ink=smoothstep(74.,690.,eye_dist)*peak;
	cover*=mix(vec3(1.),vec3(.64,.73,.81),range_ink);
	cover=mix(cover,vec3(dot(cover,vec3(.24,.66,.1))),.085+.15*peak);
	// Cone-traced canopy & structure soft shadows, komorebi leaf dappling,
	// RTAO & chlorophyll multi-bounce GI across 0..520 m with zero screen copies.
	// Passed from fragment() into light() via BACKLIGHT (never mutating a varying).
	float rt_shadow = 1.0;
	float rt_ao = 1.0;
	float rt_foliage = 0.0;
	float sun_live = smoothstep(0.02, 0.35, genso_sun_direction.y) * genso_daylight;
	if (eye_dist < 520.0 && genso_visual_quality > 0.05) {
		vec2 sun_off = genso_sun_direction.xz / max(0.22, genso_sun_direction.y);
		float dapple = textureLod(surface_marks, p * 0.055 + sun_off * 0.14 + brush.rg * 0.18, 1.0).a;
		vec3 rt = trace_canopy_ray(p, genso_sun_direction, genso_visual_quality, dapple);
		float rt_fade = 1.0 - smoothstep(420.0, 520.0, eye_dist);
		rt_shadow = mix(1.0, rt.x, rt_fade);
		rt_ao = mix(1.0, rt.z, rt_fade);
		rt_foliage = rt.y * rt_fade;
	}
	float ao_weight = mix(.50,1.,rt_ao);
	vec3 side_light=vec3(0.);
	if(genso_visual_quality>.42 && eye_dist<124. && rt_ao<.998){
		vec2 sides=lateral_return(p,genso_sun_direction);
		float blend=(1.-smoothstep(60.,124.,eye_dist))*smoothstep(.002,.31,1.-rt_ao);
		// Indirect sky and green reflected light travel into the cast shadow.
		side_light=vec3(.139,.216,.292)*sides.x+vec3(.131,.195,.071)*sides.y;
		side_light*=blend*(.35+.65*genso_daylight)*(1.-.53*rt_shadow);
	}
	float myouren_yard = 0.0;
	vec2 front = abs(p - vec2(-2295., -1410.));
	if (front.x < 265. && front.y < 420.) {
		float t = clamp((-p.y - 1004.) / 330., 0., 1.);
		float road = abs(p.x + 2498. - 203. * smoothstep(0., 1., t) + 22. * sin(t * 6.283185));
		float yard = 1. - smoothstep(28., 38., max(front.x, front.y * .48));
		myouren_yard = yard;
		float approach = (1. - smoothstep(2.45, 3.1, road)) * step(-1336., p.y) * step(p.y, -1004.);
		// Override stale pre-clearing forest canopy probe inside the open temple precinct.
		rt_shadow = mix(rt_shadow, max(rt_shadow, 0.80), yard);
		rt_ao = mix(rt_ao, max(rt_ao, 0.78), yard);
		rt_foliage *= (1.0 - yard * 0.88);
		ao_weight = mix(.50, 1., rt_ao);

		vec3 gr_s = texture(gravel_tile, p * .46).rgb;
		float gr_v = dot(gr_s, vec3(.28, .55, .17));
		// Kyoto Buddhist temple courtyard: pale raked granite gravel with soft mossy garden borders
		// under the cherry trees & around stone bases.
		vec3 fine_gravel = mix(vec3(.34, .325, .295), vec3(.62, .595, .545), smoothstep(.18, .82, gr_v));
		fine_gravel *= mix(vec3(.92, .94, .98), vec3(1.06, 1.03, .97), patch);
		float rake = 0.96 + 0.04 * sin(p.x * 16.0 + wash.g * 1.4);
		fine_gravel *= mix(1.0, rake, yard * nearby);
		float side_garden = smoothstep(3.2, 6.2, front.x) * (1.0 - smoothstep(22.0, 29.0, front.x))
			* smoothstep(6.0, 11.0, p.y + 1410.0) * (1.0 - smoothstep(30.0, 36.0, p.y + 1410.0));
		float moss_cov = smoothstep(0.32, 0.70, wash.g * 0.62 + gr_v * 0.38) * side_garden;
		vec3 temple_moss = mix(vec3(.135, .215, .118), vec3(.245, .315, .165), smoothstep(.22, .78, wash.b)) * (0.76 + 0.48 * gr_v);
		vec3 court_col = mix(fine_gravel, temple_moss, moss_cov * 0.72);
		cover = mix(cover, court_col, max(yard, approach) * .93);
		trail_weight = max(trail_weight, max(yard * (1.0 - moss_cov * 0.65), approach));
		if (genso_daylight < 0.87 && yard > 0.01) {
			vec2 mp = p - vec2(-2295., -1410.);
			float walk_lamps = (1.0 - smoothstep(2.2, 11.5, abs(abs(mp.x) - 5.2))) * smoothstep(-4.0, 5.0, mp.y) * (1.0 - smoothstep(28.0, 38.0, mp.y));
			float hall_apron = (1.0 - smoothstep(4.0, 17.0, length(mp - vec2(0.0, 5.5))));
			lamp_floor = max(lamp_floor, clamp((walk_lamps * 0.58 + hall_apron * 0.72) * yard, 0.0, 0.95));
		}
	}
	if (p.y > 500. && p.x > -1510. && p.x < 900.) {
		vec2 q = moon_local(p);
		float depth = length((q - vec2(35., 350.)) / vec2(525., 745.));
		float shade = 1. - smoothstep(.87, 1.03, depth);
		// Realistic bamboo grove floor: damp mossy dark humus + scattered golden-tan fallen bamboo leaves.
		float loam_v = texture(earth_tile, p * .42).r;
		float litter_n = smoothstep(.36, .74, wash.b * .55 + brush.r * .45);
		vec3 dark_moss = mix(vec3(.115, .175, .092), vec3(.215, .265, .135), smoothstep(.20, .80, wash.g)) * (.68 + .64 * loam_v);
		vec3 bamboo_straw = vec3(.44, .37, .22) * (.72 + .52 * loam_v);
		vec3 grove_floor = mix(dark_moss, bamboo_straw, litter_n * .48);
		cover = mix(cover, grove_floor, shade * .88);
		if (q.y > 116. && q.y < 1802. && abs(q.x) < 420.) {
			float road = abs(q.x - bamboo_path(q.y));
			float road_m = 1. - smoothstep(1.30, 2.25, road);
			vec3 trail_earth = mix(vec3(.34, .275, .195), vec3(.56, .475, .345), loam_v) * mix(.90, 1.08, patch);
			cover = mix(cover, trail_earth, road_m);
			trail_weight = max(trail_weight, road_m * 0.85);
		}
	}
	ALBEDO = max(vec3(.001), cover * (.946 + .102 * regions.r));
	ALBEDO *= 1. - rider_contact(wp);
	// Soften ridge shadow crushing inside cleared temple courtyard so dusk never turns pitch-black.
	vec2 eff_ridge = vec2(terrain_shadow.x * (1.0 - myouren_yard * 0.58), terrain_shadow.y * (1.0 - myouren_yard * 0.50));
	ALBEDO = sky_shade(ALBEDO, cloud_penumbra) * ridge_tint(eff_ridge);
	vec3 chloro_gi = vec3(0.055, 0.135, 0.048) * rt_foliage * sun_live * (1.0 - biome.z);
	EMISSION = bounce_tint * ALBEDO * (.76 + .24 * underleaf + .36 * eff_ridge.x) * ao_weight
		+ (chloro_gi * 1.21 + side_light) * ALBEDO
		+ vec3(.12, .28, .24) * pool_light;
	EMISSION += vec3(1.16, .53, .14) * (ALBEDO + .12) * lamp_floor * (1. - smoothstep(.12, .87, genso_daylight));

	// Keep cobbles and gravel legible under roof shadows and temple dusk twilight.
	EMISSION += vec3(.046, .058, .087) * ALBEDO * (1. - .52 * genso_daylight);
	EMISSION += vec3(.095, .098, .125) * myouren_yard * ALBEDO * (1. - .45 * genso_daylight);
	float town_haze = 1. - smoothstep(101., 135., max(abs(vq_f.x), abs(vq_f.y)));
	EMISSION += vec3(.121, .146, .185) * town_haze * sqrt(ALBEDO) * (.56 + .44 * genso_daylight);
	float tread_m = max(path, max(trail_weight, shrine_track.r));
	float mineral_m = clamp(max(max(tread_m, biome.z), bare), 0.0, 1.0);
	float dry_rough = mix(0.84, 0.62, mineral_m);
	dry_rough = mix(dry_rough, 0.72, clamp(tread_m, 0.0, 1.0));
	dry_rough = mix(dry_rough, 0.54 + 0.12 * wash.b, clamp(bare, 0.0, 1.0) * (1.0 - biome.z));
	ROUGHNESS = mix(dry_rough, .22 + .14 * wash.b, wet * (1. - off_atlas));
	float grass_sheen_mask = (1.0 - clamp(max(mineral_m, beach), 0.0, 1.0)) * (1.0 - off_atlas) * (1.0 - clamp(wet, 0.0, 1.0));
	// Feather the planted apron into the surrounding hillside in world space.
	vec2 edge_sun=abs(p-vec2(-1590.,3668.))-vec2(204.,168.);
	float rim_sun=max(edge_sun.x,edge_sun.y);
	if (rim_sun<68. && rim_sun> -20.) {
		float feather=1.-smoothstep(2.,64.,rim_sun+12.*(brush.r-.5));
		float fleck=textureLod(brush_atlas,p*.071,clamp(log2(max(.01,eye_dist)*.065),0.,7.)).g;
		vec3 bank=mix(vec3(.118,.171,.097),vec3(.221,.285,.163),fleck);
		vec3 fill=bounce_tint+mix(vec3(.093,.126,.186),vec3(.23,.221,.19),genso_daylight);
		ALBEDO=mix(ALBEDO,sky_shade(bank,cloud_penumbra),feather);
		EMISSION=mix(EMISSION,bank*fill,feather);
	}
	BACKLIGHT = vec3(rt_shadow, rt_ao, grass_sheen_mask);
}

void light() {
	float rt_shadow = BACKLIGHT.x;
	float rt_ao = BACKLIGHT.y;
	float grass_sheen_mask = BACKLIGHT.z;
	float cosine = max(dot(NORMAL, LIGHT), 0.);
	float tones = .42 * smoothstep(.03, .29, cosine) + .54 * smoothstep(.30, .82, cosine);
	float eff_atten = LIGHT_IS_DIRECTIONAL ? min(ATTENUATION, rt_shadow) : ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR * eff_atten * (mix(cosine, tones, .24) / PI);
	// Subtle cool cobalt-emerald sky scatter inside cast shadows (~4:1 Endfield contrast).
	if (LIGHT_IS_DIRECTIONAL) {
		float shade = (1. - eff_atten) * (.52 + .48 * cosine);
		vec3 return_light = mix(vec3(.078, .165, .285), vec3(.215, .175, .155), genso_key_path.w);
		DIFFUSE_LIGHT += shade * return_light * (.54 + .46 * genso_daylight) * 0.39 * mix(0.45, 1.0, rt_ao);
	}
	// GGX microfacet specular across dirt trails, pebbles, rocks, shrine pavers & wet shore.
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 half_angle = normalize(VIEW + LIGHT);
	float ndh = max(0.0, dot(NORMAL, half_angle));
	if (ROUGHNESS < .82 && cosine > 0.001) {
		float a2 = max(0.004, ROUGHNESS * ROUGHNESS);
		a2 = a2 * a2;
		float denom = ndh * ndh * (a2 - 1.0) + 1.0;
		float d_ggx = a2 / max(0.001, PI * denom * denom);
		float f0 = mix(0.036, 0.062, clamp(1.0 - ROUGHNESS, 0.0, 1.0));
		float f_schlick = f0 + (1.0 - f0) * pow(max(0.0001, 1.0 - clamp(dot(half_angle, VIEW), 0.0, 1.0)), 5.0);
		float spec_gain = min(d_ggx * f_schlick * 0.24, 0.55) * cosine;
		SPECULAR_LIGHT += (LIGHT_COLOR / PI) * eff_atten * spec_gain * (1.0 - ROUGHNESS * 0.65);
	}
	// Endfield Charlie/Velvet grazing grass forward-scatter sheen on sunlit meadows (1/PI normalized).
	if (grass_sheen_mask > 0.02 && cosine > 0.01) {
		float rim = pow(max(0.0001, 1.0 - ndv), 3.0);
		float fwd = 0.30 + 0.70 * pow(max(0.0001, dot(-VIEW, LIGHT)), 2.4);
		SPECULAR_LIGHT += (LIGHT_COLOR / PI) * eff_atten * vec3(1.05, 0.98, 0.65) * (rim * fwd * 0.055 * grass_sheen_mask);
	}
}
