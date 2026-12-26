shader_type spatial;
render_mode cull_back;
#include "res://shaders/meadow_pigment.gdshaderinc"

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
	bool near_mobile = low_cost && genso_visual_quality > .90;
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
	vec3 sunbleached = mix(vec3(.434,.427,.325),vec3(.618,.589,.450),crowns);
	vec3 upland = mix(grass_base,sunbleached,clamp(meadow*.38+high_grass*.37,0.,1.));
	vec3 forest_color = mix(vec3(.251,.286,.248),vec3(.370,.401,.321),crowns);
	vec3 cover = mix(upland,forest_color,tree_cover*(1.-.45*meadow));
	float heath = 1.-smoothstep(.49,1.18,length((p-vec2(-4310.,-290.))/vec2(2200.,1130.)));
	heath *= smoothstep(.41,.72,crowns)*(1.-smoothstep(.06,.21,slope));
	heath *= smoothstep(4.,42.,wp.y)*(1.-smoothstep(350.,680.,wp.y));
	cover = mix(cover, mix(vec3(.370,.352,.323),vec3(.482,.457,.412),brush.g), heath*.48);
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
	vec3 sand = mix(vec3(.505,.498,.445),vec3(.695,.674,.592),brush.b);
	vec3 soil = mix(vec3(.491,.392,.279),vec3(.381,.291,.215),woodland)*(.82+.37*brush.b);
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
		if (polished) {
			mat2 tilt = mat2(vec2(.77,-.64),vec2(.64,.77));
			float broken = textureGrad(surface_marks,tilt*mark_uv*.61+.38,tilt*mark_dx*.61,tilt*mark_dy*.61).r;
			grass_value=mix(grass_value,broken,.38*patch);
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
		grass *= mix(vec3(.68,.82,.98),vec3(1.18,1.09,.88),patch);
		grass += vec3(.036,.032,.008) * smoothstep(.57,.76,grass_value) * patch;
		grass += vec3(.053,.044,.016)*dry;
		grass = mix(grass, vec3(.34,.345,.285)*(.80+earth_value*.42),woodland*.12);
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
		vec3 stone = mix(vec3(.309,.340,.382),vec3(.536,.528,.486),mineral+veins);
		stone = mix(stone,stone*vec3(.918,.968,1.035),cool_face*.82);
		float high_rock = smoothstep(1000.,1510.,wp.y+(strata.r-.5)*215.);
		vec3 crest = mix(vec3(.400,.427,.476),vec3(.680,.659,.603),mineral);
		stone = mix(stone,crest,high_rock*.88);
		vec3 slate = mix(vec3(.257,.291,.324),vec3(.453,.482,.488),mineral);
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
	ALBEDO = max(vec3(.001),cover*(.946+.102*regions.r));
	ALBEDO *= 1.-rider_contact(wp);
	ALBEDO=sky_shade(ALBEDO,cloud_penumbra)*ridge_tint(terrain_shadow);
	EMISSION=bounce_tint*ALBEDO*(.78+.27*underleaf+.42*terrain_shadow.x)+vec3(.12,.28,.24)*pool_light;
	EMISSION+=vec3(1.16,.53,.14)*(ALBEDO+.12)*lamp_floor*(1.-smoothstep(.12,.87,genso_daylight));
	ROUGHNESS = mix(.98,.26+.18*wash.b,wet*(1.-off_atlas));
}

void light() {
	float cosine = max(dot(NORMAL,LIGHT),0.);
	float tones = .44*smoothstep(.04,.31,cosine)+.52*smoothstep(.31,.83,cosine);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (mix(cosine,tones,.20)/PI);
	// Scatter nearby sunlit ground into the occluded side of the caster.
	// The returning light is broader and cooler than the direct beam.
	if (LIGHT_IS_DIRECTIONAL) {
		float shade=(1.-ATTENUATION)*(.54+.46*cosine);
		vec3 return_light=mix(vec3(.108,.177,.264),vec3(.219,.180,.172),genso_key_path.w);
		DIFFUSE_LIGHT += shade*return_light*(.55+.45*genso_daylight);
	}
	// A wide, softly clipped highlight makes damp sand satin instead of
	// mirror-like. No secondary lighting or per-light texture reads.
	if (ROUGHNESS < .91) {
		vec3 half_angle = normalize(VIEW + LIGHT);
		float sheen = smoothstep(.86,.994,max(0.,dot(NORMAL, half_angle)));
		SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * sheen*cosine*(.98-ROUGHNESS)*.26;
	}
}
