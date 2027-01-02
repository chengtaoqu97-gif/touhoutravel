extends Node3D

const MeshUpload = preload("res://scripts/mobile/mesh_upload.gd")

# Meshes are built in local metres, shared across instances and submitted in batches.
var rng := RandomNumberGenerator.new()
var _design_rng := RandomNumberGenerator.new()
var _library: Dictionary = {}
var trunks: Dictionary = {}
var _placements: Dictionary = {}
var _materials: Dictionary = {}
var _batches: Array[MultiMeshInstance3D] = []
var compact := false
const CHUNK_SIZE := 56.0
const TREE_BLOSSOM := 4
const TREE_MAPLE := 5
const TREE_WILLOW := 6
const LakeHeadlands = preload("res://scripts/env/lake_headlands.gd")
const WILLOW_STRAND := preload("res://willow_strand.png")
const FLOWER_LILAC := 1
const FLOWER_ROSE := 3
const FLOWER_BUTTER := 2
const BARK_PAINT := preload("res://forest_bark.webp")
const STONE_PAINT := preload("res://stream_stone.webp")
const Boughs = preload("res://scripts/env/leaf_boughs.gd")
const SPRIG_ATLAS := preload("res://canopy_sprigs.png")

func _ready() -> void:
	if rng.seed == 0:
		rng.randomize()

func _material(key: String) -> Material:
	if _materials.has(key):
		return _materials[key]
	var shader := Shader.new()
	var use_spec:= key in ["sprig", "willow", "plant", "wood", "stone"]
	var spec_mode:= "" if use_spec else ", specular_disabled"
	var code:= """
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled""" + spec_mode + """;
#include "res://shaders/hemisphere.gdshaderinc"
#include "res://shaders/canopy_raytrace.gdshaderinc"
#include "res://shaders/pbr_common.gdshaderinc"
global uniform float genso_daylight;
global uniform float genso_dusk;
global uniform float genso_visual_quality;
varying vec3 wp;
varying vec3 local_pos;
varying vec3 bounce_tint;
varying vec3 face_world;
varying flat float distance_alpha;
varying flat float root_ao;
global uniform vec3 genso_sun_direction;
varying float crown_light;
uniform sampler2D strokes : filter_linear_mipmap, repeat_enable;
// Screen-space surface gradient from the pigment already sampled below.
vec3 brushed_normal(vec3 n, vec3 point, float height) {
	vec3 dx=dFdx(point), dy=dFdy(point);
	vec3 u=cross(dy,n), v=cross(n,dx);
	float det=dot(dx,u);
	vec3 slope=(dFdx(height)*u+dFdy(height)*v)*sign(det)/max(abs(det),.000001);
	return normalize(n-slope*inversesqrt(1.+dot(slope,slope)*5.));
}
void vertex() {
	local_pos=VERTEX;
	face_world=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	distance_alpha=1.0;
	float fade_end=INSTANCE_CUSTOM.g*1024.0;
	if(fade_end>1.0){
		float range=distance(MODEL_MATRIX[3].xyz,CAMERA_POSITION_WORLD);
		float fade_start=INSTANCE_CUSTOM.r*1024.;
		float switch_over=INSTANCE_CUSTOM.b*1024.;
		// Keep both LODs complementary, even when the wind opens a gap.
		float stagger=fract(dot(MODEL_MATRIX[3].xz,vec2(.113,.207)))*9.;
		if(switch_over>1.) {
			distance_alpha=-smoothstep(switch_over+stagger,switch_over+stagger+4.,range)
				*(1.-smoothstep(fade_start,fade_end,range));
		} else {
			if(INSTANCE_CUSTOM.a<.5) {
				fade_start+=stagger;
				fade_end=fade_start+4.;
			}
			distance_alpha=1.-smoothstep(fade_start,fade_end,range);
		}
	}
	wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	root_ao = 1.0;
	crown_light=1.;
	if (genso_visual_quality > 0.05) {
		vec3 root=MODEL_MATRIX[3].xyz;
		root_ao = canopy_gi_local(root.xz).y;
		if (genso_visual_quality>.42 && abs(distance_alpha)>.001) {
			vec3 origin=vec3(wp.x,wp.y-root.y,wp.z);
			float near_light=1.-smoothstep(34.,77.,distance(root,CAMERA_POSITION_WORLD));
			if(near_light>0.) crown_light=mix(1.,crown_transmission(origin,genso_sun_direction),near_light);
		}
	}
	@SWAY@
	@CROWN_NORMAL@
	bounce_tint=hemisphere_fill(face_world,wp,genso_daylight,vec3(1.));
	if(abs(distance_alpha)<.001) VERTEX=vec3(0.);
}
void fragment() {
	// Dither out only foliage crossing the lens. The physics trunk stays solid.
	float coverage=abs(distance_alpha)@LENS@;
	if(coverage<.997){
		vec2 pix=floor(FRAGCOORD.xy);
		float stipple=fract(52.982*fract(dot(pix,vec2(.06711056,.00583715))));
		if(distance_alpha<0.) stipple=1.-stipple;
		if(coverage<=stipple){discard;}
	}
	vec3 pigment=COLOR.rgb;
	@BRUSH@
	ALBEDO=pigment*mix(.19+crown_light*.81,1.,1.-genso_daylight);
	float crown_occ=@CROWN_OCC@;
	ROUGHNESS=pbr_spec_aa(NORMAL, @ROUGH@);
	METALLIC=0.0;
	vec3 wn_nat=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 wv_nat=normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 ibl_nat=pbr_ibl_specular(wn_nat, wv_nat, genso_sun_direction, ALBEDO, ROUGHNESS, 0.0, 0.04, genso_daylight, genso_dusk, root_ao*crown_occ);
	EMISSION+=bounce_tint*pigment*mix(.57,.94,root_ao)*crown_occ + ibl_nat * 0.72;
}
"""
	var lens := "*leaf_visibility(wp,CAMERA_POSITION_WORLD)" if key in ["sprig","willow","plant"] else ""
	code = code.replace("@LENS@", lens)
	code = code.replace("@CROWN_OCC@", "mix(0.44, 1.0, smoothstep(0.15, 0.85, local_pos.y))" if key in ["sprig", "willow"] else "1.0")
	code = code.replace("@ROUGH@", "0.46" if key in ["sprig", "willow", "plant"] else ("0.68" if key == "stone" else "0.86"))
	var movement := ""
	var brush := ""
	match key:
		"wood":
			movement="""
		float reach=smoothstep(.16,.42,length(VERTEX.xz));
		float tip=smoothstep(.33,.95,VERTEX.y);
		float flex=max(reach,.57*tip);
		if(flex>.001 && distance(wp,CAMERA_POSITION_WORLD)<105.) {
			vec3 sway=bough_motion(wp,MODEL_MATRIX[3].xyz,VERTEX.y,0.,TIME,1.);
			VERTEX+=to_branch_space(MODEL_MATRIX,sway)*flex*.81;
		}"""
			brush = """
	vec3 n=normalize(face_world);
	float bend=sin(wp.y*.51+wp.x*.39-wp.z*.24)*.058;
	vec2 sample_xy=vec2(wp.x*.91+wp.z*.27+bend,wp.y*.27);
	vec2 sample_zy=vec2(wp.z*.93-wp.x*.20-bend,wp.y*.31);
	vec3 bark=mix(texture(paint,sample_xy).rgb,texture(paint,sample_zy).rgb,smoothstep(.30,.82,abs(n.x)));
	float grain=dot(bark,vec3(.23,.66,.11));
	float seam=1.0-smoothstep(.12,.34,grain);
	float ridge=smoothstep(.38,.60,grain);
	pigment=bark*mix(vec3(.78,.82,.82),vec3(1.24,1.18,1.10),pigment*1.25);
	pigment*=1.0-seam*.22;
	pigment+=ridge*vec3(.085,.068,.048);
	pigment=mix(pigment,vec3(.24,.21,.18),.10);
	float pockets=texture(strokes,wp.xz*.092+wp.y*.036).g+.34*texture(strokes,wp.xz*.45+wp.y*.12).b;
	float foot=(1.0-smoothstep(.012,.21,local_pos.y))*.46;
	float moss=smoothstep(.94-foot,1.14-foot,pockets+max(n.y,0.0)*.20);
	vec3 growth=mix(vec3(.17,.26,.15),vec3(.40,.46,.24),ridge*.65+grain*.35);
	pigment=mix(pigment,growth,moss*.82);
	float lichen=smoothstep(1.03,1.22,pockets)*(1.0-moss*.70)*ridge;
	pigment+=lichen*vec3(.078,.102,.066);
	pigment*=mix(vec3(.66,.70,.72),vec3(1.),smoothstep(.006,.10,local_pos.y));
	pigment+=vec3(.042,.028,.014)*ridge*(1.-moss);
	NORMAL=brushed_normal(NORMAL,VERTEX,grain*.038*(1.-moss*.52)*(1.-smoothstep(14.,44.,-VERTEX.z)));"""
		"stone":
			brush = """
	vec3 n=normalize(face_world);
	vec3 weights=pow(abs(n),vec3(3.0));
	weights/=max(.001,weights.x+weights.y+weights.z);
	vec3 stone=texture(paint,wp.zy*.68).rgb*weights.x+texture(paint,wp.xz*.68).rgb*weights.y+texture(paint,wp.xy*.68).rgb*weights.z;
	float wash=texture(strokes,wp.xz*.11+wp.y*.023).g;
	float stipple=texture(paint,wp.xz*2.9+wp.y*.55).g;
	float shelter=wash*.72+stipple*.52+max(0.0,n.y)*.58;
	float pad=smoothstep(.80,.94,shelter);
	vec3 moss=mix(vec3(.135,.255,.176),vec3(.37,.45,.25),smoothstep(.26,.72,stipple*.67+wash*.33));
	pigment=mix(stone*(.72+.29*pigment),moss,pad*.94);
	pigment+=vec3(.065,.065,.044)*step(.60,stipple)*step(.81,wash)*pad;
	float fleck=dot(stone,vec3(.28,.54,.18));
	NORMAL=brushed_normal(NORMAL,VERTEX,(fleck+.18*stipple)*.032);
	pigment*=mix(vec3(.62,.75,.84),vec3(1.),smoothstep(.06,.73,wp.y));"""
		"plant":
			movement = """
	vec3 wind=summer_breeze(wp,TIME);
	vec4 wake=broom_wind(wp);
	float stem=smoothstep(.0,.25,local_pos.y);
	float sway=stem*(.6+.4*UV.y);
	vec2 flex=wind.xy*(.086+.13*stem)+wake.xz*.78;
	vec3 bend=to_branch_space(MODEL_MATRIX,vec3(flex.x,0.,flex.y))*sway;
	VERTEX+=bend;
	VERTEX.y*=1.-.62*sway*wake.w;
	NORMAL=normalize(NORMAL-.74*bend);
	face_world=normalize(MODEL_NORMAL_MATRIX*NORMAL);"""
			brush = """
		float shore=(1.-smoothstep(640.,1200.,abs(wp.z+90.)))
		          *(1.-smoothstep(440.,1170.,abs(wp.x)))
		          *(1.-smoothstep(4.,47.,wp.y));
		float stem=smoothstep(.02,.11,pigment.g-pigment.r);
		float gray=dot(pigment,vec3(.28,.61,.11));
		pigment=mix(pigment,gray*vec3(1.27,1.10,.67),shore*stem*.82);
		pigment*=.93+.09*UV.y;"""
		_:
			brush = "pigment*=1.0;"
	if key=="wood" or key=="stone":
		code=code.replace("varying vec3 wp;","uniform sampler2D paint : source_color,filter_linear_mipmap,repeat_enable;\nvarying vec3 wp;")
	if key=="enchanted":
		code=code.replace("varying vec3 wp;","global uniform float genso_night;\nvarying vec3 wp;")
		brush="""float rim=smoothstep(.141,.185,local_pos.y);
		EMISSION=genso_night*rim*mix(pigment,vec3(.42,.84,1.38),.26)*(1.18+.42*(1.0-smoothstep(.0,.043,abs(local_pos.y-.18))));"""
	if key in ["sprig","willow","plant","wood"]:
		code=code.replace("varying vec3 wp;", '#include "res://shaders/woodland_wind.gdshaderinc"\nvarying vec3 wp;')
	if key in ["sprig", "willow"]:
		movement="""float tip=@TIP@;
		vec3 base=MODEL_MATRIX[3].xyz;
		float far_band=step(62.,distance(base,CAMERA_POSITION_WORLD));
		vec3 sway=bough_motion(wp,base,local_pos.y,tip,TIME,far_band);
		VERTEX+=to_branch_space(MODEL_MATRIX,sway);
		NORMAL=normalize(NORMAL+vec3(sway.x*.18,sway.y*.7,sway.z*.18));
		wp+=sway;""".replace("@TIP@", "UV.y*1.85" if key=="willow" else "UV2.y")
		code=code.replace("varying vec3 wp;","uniform sampler2D atlas : source_color,filter_linear_mipmap,repeat_disable;\nvarying vec3 wp;")
		brush="""vec4 spray=texture(atlas,UV);
		if(spray.a<.34){discard;}
		vec3 foliage_ink=mix(vec3(.48,.58,.58),vec3(1.22,1.22,1.10),spray.rgb);
		float warm=smoothstep(.025,.235,pigment.r-pigment.g);
		pigment*=mix(foliage_ink,vec3(dot(foliage_ink,vec3(.24,.63,.13))),warm);
		float paper=dot(spray.rgb,vec3(.24,.63,.13));
		pigment=woodland_leaf(pigment,paper,local_pos.y,genso_daylight);
		float gap=smoothstep(.26,.82,local_pos.y*.80+paper*.28);
		pigment*=mix(vec3(.74,.82,.84),vec3(.96,1.00,.95),gap);
		if (genso_visual_quality>.45 && -VERTEX.z<32.) {
			NORMAL=brushed_normal(NORMAL,VERTEX,paper*.012*(1.-smoothstep(12.,32.,-VERTEX.z)));
		}"""
	if key in ["sprig","willow","plant","wood","stone"]:
		var foliage := key in ["sprig","willow","plant"]
		if foliage:
			code=code.replace("varying vec3 wp;", '#include "res://shaders/foliage_lighting.gdshaderinc"\nvarying vec3 wp;')
			code += """
void light(){
	float side=dot(NORMAL,LIGHT);
	float rim=1.0-abs(dot(NORMAL,VIEW));
	vec3 glow=woodland_transmission(side,dot(-LIGHT,VIEW),rim);
	DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*(vec3(woodland_diffuse(side))+glow)/3.14159;
	if (side > 0.02 && genso_visual_quality > 0.25) {
		vec3 diff_brdf;
		vec3 spec_brdf;
		pbr_direct_brdf(NORMAL, VIEW, LIGHT, ALBEDO, ROUGHNESS, 0.0, 0.04, diff_brdf, spec_brdf);
		SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * spec_brdf * 0.72;
	}
}"""
		else:
			code += """void light(){
	vec3 diff_brdf;
	vec3 spec_brdf;
	pbr_direct_brdf(NORMAL, VIEW, LIGHT, ALBEDO, ROUGHNESS, 0.0, 0.04, diff_brdf, spec_brdf);
	float sun=dot(NORMAL,LIGHT);
	float wrap=clamp((sun+0.14)/1.14,0.0,1.0);
	float diff=0.08+0.92*(0.52*wrap+0.48*wrap*wrap);
	DIFFUSE_LIGHT+=LIGHT_COLOR*ATTENUATION*mix(vec3(diff/3.14159), diff_brdf, 0.65);
	if (sun > 0.02 && genso_visual_quality > 0.25) {
		SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * spec_brdf * (ROUGHNESS < 0.75 ? 0.90 : 0.62);
	}
}"""
	var crown_transfer := ""
	if key in ["sprig","willow"]:
		crown_transfer = """vec3 dome=normalize(vec3(VERTEX.x, (VERTEX.y-.53)*1.28+.033, VERTEX.z)+vec3(.0001));
		NORMAL=normalize(NORMAL*.68+dome*.32+vec3(0.,.17,0.));
		face_world=normalize(MODEL_NORMAL_MATRIX*NORMAL);"""
	code=code.replace("@CROWN_NORMAL@",crown_transfer)
	shader.code = code.replace("@SWAY@",movement).replace("@BRUSH@",brush)
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("canopy_probes", preload("res://canopy_probes.png"))
	if key in ["wood","stone"]:
		mat.set_shader_parameter("strokes",preload("res://atlas_brush.png"))
	if key=="wood" or key=="stone":
		mat.set_shader_parameter("paint",BARK_PAINT if key=="wood" else STONE_PAINT)
	if key in ["sprig", "willow"]:
		mat.set_shader_parameter("atlas", WILLOW_STRAND if key=="willow" else SPRIG_ATLAS)
	_materials[key] = mat
	return mat

func _surface(material_key: String) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshUpload.bind_material(st, _material(material_key))
	return st

func _point(st: SurfaceTool, p: Vector3, n: Vector3, c: Color, uv: Vector2) -> void:
	st.set_normal(n.normalized())
	st.set_color(c)
	st.set_uv(uv)
	st.add_vertex(p)

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		na: Vector3, nb: Vector3, nc: Vector3, ca: Color, cb: Color, cc: Color,
		ua: Vector2=Vector2.ZERO, ub: Vector2=Vector2.ZERO, uc: Vector2=Vector2.ZERO) -> void:
	if (b-a).cross(c-a).length_squared() < 1e-18:
		return
	_point(st,a,na,ca,ua)
	if (b-a).cross(c-a).dot(na+nb+nc) > 0:
		_point(st,c,nc,cc,uc)
		_point(st,b,nb,cb,ub)
	else:
		_point(st,b,nb,cb,ub)
		_point(st,c,nc,cc,uc)

func _flat(st: SurfaceTool, a:Vector3, b:Vector3, c:Vector3, face:Vector3, color:Color) -> void:
	_tri(st,a,b,c,face,face,face,color,color,color)

func _tube(st:SurfaceTool,a:Vector3,b:Vector3,ra:float,rb:float,ca:Color,cb:Color,sides:int=7) -> void:
	var axis := (b-a).normalized()
	if axis.length_squared() < .1:
		return
	var helper := Vector3.FORWARD if absf(axis.y) > .84 else Vector3.UP
	var u := axis.cross(helper).normalized()
	var v := axis.cross(u).normalized()
	for i in sides:
		var n := u*cos(TAU*i/sides)+v*sin(TAU*i/sides)
		var m := u*cos(TAU*(i+1)/sides)+v*sin(TAU*(i+1)/sides)
		var ac := ca.lightened(.035*maxf(0,n.x+n.z*.3))
		var bc := cb.lightened(.035*maxf(0,m.x+m.z*.3))
		_tri(st,a+n*ra,a+m*ra,b+m*rb,n,m,m,ac,ca,bc)
		_tri(st,a+n*ra,b+m*rb,b+n*rb,n,m,n,ac,bc,cb)
		if rb > .00001:
			_flat(st,b,b+m*rb,b+n*rb,axis,cb)

func _ellipse(st:SurfaceTool,center:Vector3,r:Vector3,low:Color,high:Color,
		sides:int=10,rows:int=6,noise:float=0.0,seed_val:float=0.0) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for j in range(rows+1):
		var t := PI*float(j)/rows
		for i in sides:
			var a := TAU*float(i)/sides+.11*sin(t*2.0)
			var direction := Vector3(sin(t)*cos(a),cos(t),sin(t)*sin(a))
			var wave := sin(direction.dot(Vector3(8.9,5.1,5.6))+seed_val)*.55+cos(direction.dot(Vector3(-6.8,9.4,3.5))-seed_val)*.32+sin(3*a+seed_val)*sin(t)*.13
			points.append(center+direction*r*(1.0+noise*wave))
			var normal := (direction / r).normalized()
			normals.append(normal)
			var sun := clampf(.43+.44*direction.y+.09*direction.z-.06*direction.x+wave*noise*.75,0,1)
			colors.append(low.lerp(high,sun))
	for j in rows:
		for i in sides:
			var a := j*sides+i
			var b := j*sides+(i+1)%sides
			var c := b+sides
			var d := a+sides
			_tri(st,points[a],points[b],points[c],normals[a],normals[b],normals[c],colors[a],colors[b],colors[c])
			_tri(st,points[a],points[c],points[d],normals[a],normals[c],normals[d],colors[a],colors[c],colors[d])

func _leaf(st:SurfaceTool,base:Vector3,direction:Vector3,width:float,normal:Vector3,stem_color:Color,tip_color:Color) -> void:
	var n := normal.normalized()
	var side := direction.cross(n).normalized()*width
	if side.length_squared() < 1e-12:
		return
	var tip := base+direction
	var mid := base+direction*.47
	var ridge := mid+n*width*.26
	var left := mid+side
	var right := mid-side
	var top_color := stem_color.lerp(tip_color,.6)
	_tri(st,base,left,ridge,n,n,n,stem_color,top_color,top_color.lightened(.055),Vector2.ZERO,Vector2(0,.48),Vector2(.5,.48))
	_tri(st,base,ridge,right,n,n,n,stem_color,top_color,top_color.darkened(.08),Vector2.ZERO,Vector2(.5,.48),Vector2(1,.48))
	_tri(st,left,tip,ridge,n,n,n,top_color,tip_color,top_color,Vector2(0,.48),Vector2(.5,1),Vector2(.5,.48))
	_tri(st,ridge,tip,right,n,n,n,top_color,tip_color,top_color.darkened(.08),Vector2(.5,.48),Vector2(.5,1),Vector2(1,.48))

func _random_dir(angle:float) -> Vector3:
	return Vector3(cos(angle),0,sin(angle))

func _stem(st:SurfaceTool,spine:Array,radii:Array,segments:int,base_color:Color,top_color:Color)->void:
	var rings:=PackedVector3Array()
	var ns:=PackedVector3Array()
	for j in spine.size():
		for i in segments:
			var angle:=TAU*i/segments
			var shape:=1.+(.16 if j<2 else .075)*cos(angle*5.+j*.21)+.065*sin(angle*3.-j*.33)
			var n:=_random_dir(angle+.043*j)
			rings.append(spine[j]+n*float(radii[j])*shape)
			ns.append((n+Vector3.UP*.12).normalized())
	for j in range(spine.size()-1):
		var c:=base_color.lerp(top_color,float(j)/(spine.size()-1))
		for i in segments:
			var a:=j*segments+i
			var b:=j*segments+(i+1)%segments
			var d:=a+segments
			var e:=b+segments
			_tri(st,rings[a],rings[b],rings[e],ns[a],ns[b],ns[e],c,c,c)
			_tri(st,rings[a],rings[e],rings[d],ns[a],ns[e],ns[d],c,c,c)

# Sweep a three-sided rib into the forest floor. The broad section starts
# inside the stem, so it reads as a buttress rather than a ring of loose tubes.
func _buttress(st:SurfaceTool, direction:Vector3, lean:Vector3, reach:float,
		width:float, rise:float, shade:Color, lit:Color) -> void:
	var across:=Vector3(-direction.z,0,direction.x)
	var centers:=[lean*.25+direction*reach*.11,lean*.22+direction*reach*.39,
		direction*reach*.70,direction*reach]
	var radii:=[width*.76,width,width*.58,width*.075]
	var rises:=[rise,rise*.52,rise*.20,.005]
	var rails:Array[PackedVector3Array]=[]
	for i in centers.size():
		var offset:Vector3=across*float(radii[i])
		var center:Vector3=centers[i]-Vector3.UP*.014
		rails.append(PackedVector3Array([center-offset,center+Vector3.UP*float(rises[i]),
			center+offset]))
	for i in range(rails.size()-1):
		var a:=rails[i]
		var b:=rails[i+1]
		var lm:=(Vector3.UP*.68-across*.59+direction*.12).normalized()
		var rm:=(Vector3.UP*.68+across*.59+direction*.12).normalized()
		_tri(st,a[0],a[1],b[1],lm,Vector3.UP,Vector3.UP,shade,lit,lit)
		_tri(st,a[0],b[1],b[0],lm,Vector3.UP,lm,shade,lit,shade)
		_tri(st,a[1],a[2],b[2],Vector3.UP,rm,rm,lit,shade,shade)
		_tri(st,a[1],b[2],b[1],Vector3.UP,rm,Vector3.UP,lit,shade,lit)

func _tree_mesh(kind:int,variant:int,coarse:bool=false) -> ArrayMesh:
	_design_rng.seed=31217+kind*317+variant*1009
	var bark := _surface("wood")
	var crown := _surface("sprig")
	var willow := kind == TREE_WILLOW
	var foliage := _surface("willow") if willow else null
	var far_tree := coarse or kind==3
	var ancient := kind==1
	var fruit := kind==2
	var blossom:=kind==TREE_BLOSSOM
	var maple:=kind==TREE_MAPLE
	var width := 1.31 if ancient or maple or willow else (1.18 if fruit or blossom else 1.0)
	var diameter := (.048 if ancient else (.034 if fruit else .035)) * (1.0+variant*.083)
	var dark_bark := Color("#48413b") if ancient else Color("#56463b")
	var lit_bark := Color("#74685c") if ancient else Color("#847060")
	var shadow_color := Color("#3e4746") if ancient else Color("#495247")
	var leafy := Color("#788276") if ancient else Color("#83885d")
	var highlight := Color("#acb08d")
	if willow:
		shadow_color=Color("#484e40")
		leafy=Color("#8c9470")
		highlight=Color("#b3b59a")
	if ancient:highlight=Color("#9da99b")
	if fruit:
		shadow_color=Color("#525849")
		leafy=Color("#8e9367")
	if kind==3:
		shadow_color=Color("#48534e")
		leafy=Color("#8e9b84")
	if blossom:
		dark_bark=Color("#594c48")
		lit_bark=Color("#89786c")
		shadow_color=Color("#606353")
		leafy=Color("#999978")
		highlight=Color("#c6b99b")
	elif maple:
		shadow_color=Color("#5a4941")
		leafy=Color("#a17359")
		highlight=Color("#c49b75")
	var shift := _design_rng.randf_range(-.064,.019)
	leafy=leafy.lightened(maxf(0,shift)).darkened(maxf(0,-shift))
	var lean := _random_dir(_design_rng.randf()*TAU)*(_design_rng.randf_range(.056,.143))
	var base := Vector3(0,-.028,0)
	var split := Vector3(0,.27 if ancient else .34,0)+lean*.57
	var heart := Vector3(0,.56,0)+lean*.91+lean.rotated(Vector3.UP,PI*.58)*.27
	var summit := Vector3(0,.83,0)+lean
	var foot:=Vector3.UP*.088+lean*.25
	var wrist:=Vector3.UP*.172+lean*.49+lean.rotated(Vector3.UP,PI*.44)*.18
	var neck:=heart.lerp(summit,.57)-lean*.18
	if not coarse:
		trunks["tree_%d_%d"%[kind,variant]] = [[base,foot,wrist,split,heart,neck,summit],diameter]
	var trunk_sides:=9 if far_tree else (12 if compact else 16)
	_stem(bark,[base,foot,wrist,split,heart,neck,summit],[diameter*1.48,diameter*.96,diameter*.80,diameter*.70,diameter*.49,diameter*.31,diameter*.12],trunk_sides,dark_bark,lit_bark)
	if not far_tree:
		var spread:=7 if ancient and not compact else 5
		for i in spread:
			var root_dir := _random_dir(TAU*i/spread+_design_rng.randf_range(-.32,.32))
			_buttress(bark,root_dir,lean,diameter*_design_rng.randf_range(2.3,3.65),
				diameter*_design_rng.randf_range(.24,.53),diameter*1.53,dark_bark,lit_bark)
	var count := 5 if far_tree else (9 if ancient and not compact else 7)
	var spin := _design_rng.randf()*TAU
	for i in range(count+1):
		var f := float(i)/count
		var direction := _random_dir(i*2.39996+spin+_design_rng.randf_range(-.18,.18))
		var reach := (.29*(1-.51*f)+_design_rng.randf_range(-.049,.061))*width*(.94+.26*sin(i*2.4+variant))
		var arm := split.lerp(heart,f*1.65) if f<.60 else heart.lerp(summit,(f-.60)*2.05)
		var joint := arm+direction*reach*.42+Vector3.UP*_design_rng.randf_range(.045,.095)
		var end := arm+direction*reach+Vector3.UP*(.17-.071*f+.025*sin(i*4.8))
		if i==count:
			end=summit+Vector3.UP*.036
		_tube(bark,arm,joint,diameter*(.58-.26*f),diameter*.27,dark_bark,lit_bark,5 if far_tree else 7)
		_tube(bark,joint,end,diameter*.27,diameter*.055,lit_bark,dark_bark,5)
		var rr := Vector3(_design_rng.randf_range(.131,.187)*width,_design_rng.randf_range(.079,.119),_design_rng.randf_range(.121,.186)*width)
		if i==count:
			rr*=1.09
		var tint := leafy.lerp(highlight,_design_rng.randf_range(.0,.28)+.11*f)
		var leaves := 7 if far_tree else (15 if compact else 21)
		var family := 1 if maple else (2 if willow else -1)
		Boughs.cluster(crown,end,rr,shadow_color,tint,3.1*i+spin,leaves,family)
		if not far_tree:
			# The last two tapered forks tie the open sprays into the branch.
			for k in 2:
				var outward := _random_dir(spin+i*2.4+float(k)*2.56)
				var twig := end+rr*(outward*.74+Vector3.UP*(.27+.31*k))
				_tube(bark,end.lerp(joint,.14),twig,diameter*.078,diameter*.012,lit_bark,dark_bark,3)
		if willow:
			var strands := 4 if far_tree else (8 if compact else 13)
			for j in strands:
				var phi := j*2.39996+spin+i*.51
				var trailing := _random_dir(phi)
				var radius := rr*(.70+.27*sin(phi*2.4))
				var root := end+radius*trailing+Vector3.UP*rr.y*.42
				var bend := _design_rng.randf_range(.038,.09)
				var fall := _design_rng.randf_range(.13,.39) * (1.0-.27*f)
				_willow_strand(foliage,root,trailing,bend,fall,.021 if far_tree else .028,tint,phi)
		if blossom:
			# Upright ruffled flower panicles sit outside the lower leaf sprays.
			var clusters:=3 if far_tree else 6
			for j in clusters:
				var a:=j*2.39996+i*.82
				var radial:=Vector3(cos(a), .38+.51*sin(a*2.26), sin(a))
				var nub:=end+rr*radial*.85
				var petal:=tint.lerp(highlight,.18+.25*radial.y)
				Boughs.cluster(crown,nub,rr*Vector3(.38,.58,.36),tint,petal,a,4,0)
		var side := Vector3(-direction.z,0,direction.x) * (1.0 if i%2==0 else -1.0)
		if i<count and ((not far_tree and (not compact or i%2==0)) or (far_tree and i==1)):
			var fork := joint.lerp(end,.36)
			var young_tip := end+side*rr.x*.81-direction*reach*.14-Vector3.UP*rr.y*.27
			_tube(bark,fork,young_tip,diameter*.165,diameter*.032,lit_bark,dark_bark,5)
			var small_rr:=rr*Vector3(.67,.63,.71)
			var small_tint:=tint.lerp(leafy,.55)
			Boughs.cluster(crown,young_tip,small_rr,shadow_color,small_tint,2.42*i,4 if far_tree else (7 if compact else 10),family)
	bark.index()
	var result := MeshUpload.commit(bark)
	crown.index()
	MeshUpload.commit(crown, result)
	if willow:
		foliage.index()
		MeshUpload.commit(foliage, result)
	return result

func _willow_strand(st: SurfaceTool, root: Vector3, axis: Vector3, bend: float,
		fall: float, width: float, pigment: Color, phase: float) -> void:
	var tangent := Vector3(-axis.z,0,axis.x)
	var normal := (axis+Vector3.UP*.19).normalized()
	var left := root-tangent*width*.46
	var right := root+tangent*width*.46
	var base_ink := pigment.darkened(.09)
	for step in range(1,4):
		var t := float(step)/3.0
		var center := root+axis*bend*sin(t*2.1)+tangent*.013*sin(phase+t*3.8)-Vector3.UP*fall*t
		var spread := width*(.27+.73*sin((t*.79+.06)*PI))
		var a := center-tangent*spread
		var b := center+tangent*spread
		var last_t := t-1.0/3.0
		var edge_ink := pigment.lightened(t*.075)
		_tri(st,left,right,b,normal,normal,normal,base_ink,base_ink,edge_ink,
			Vector2(0,last_t),Vector2(1,last_t),Vector2(1,t))
		_tri(st,left,b,a,normal,normal,normal,base_ink,edge_ink,edge_ink,
			Vector2(0,last_t),Vector2(1,t),Vector2(0,t))
		left=a
		right=b
		base_ink=edge_ink

func dress_lakeshore(geography: LakeHeadlands.Geography) -> void:
	var saved_state := rng.state
	rng.seed=638731
	LakeHeadlands.populate(geography,self,TREE_WILLOW)
	rng.state=saved_state

func _rock_mesh(variant:int) -> ArrayMesh:
	var st:=_surface("stone")
	var rows:=11
	var sides:=21
	var ps:=PackedVector3Array()
	var ns:=PackedVector3Array()
	var cs:=PackedColorArray()
	var seed_v:=float(variant)*2.87
	for j in range(rows+1):
		var phi:=PI*float(j)/rows
		for i in sides:
			var theta:=TAU*i/sides+sin(phi*1.7)*.14
			var radial:=_random_dir(theta)*sin(phi)+Vector3.UP*cos(phi)
			var w:=.062*sin(radial.dot(Vector3(3.8,4.1,-3.1))+seed_v)+.035*sin(radial.dot(Vector3(-7.1,3.6,5.2))-seed_v)
			var shaped:=Vector3(signf(radial.x)*pow(absf(radial.x),.80),signf(radial.y)*pow(absf(radial.y),.84),signf(radial.z)*pow(absf(radial.z),.76))
			var v:=shaped*Vector3(.51,.49,.48)*(1.+w)
			v.y+=.39
			v.x+=.13*radial.y+.05*sin(radial.y*5.+seed_v)
			v.y-=.075*radial.x+.042*radial.z
			ps.append(v)
			ns.append(Vector3.ZERO)
			cs.append(Color("#5f716f").lerp(Color("#8c9a8b"),clampf(radial.y+.23,0,1)))
	for j in rows:
		for i in sides:
			var a:=j*sides+i
			var b:=j*sides+(i+1)%sides
			var d:=a+sides
			var c:=b+sides
			var aa:=(ps[b]-ps[a]).cross(ps[d]-ps[a])
			var bb:=(ps[c]-ps[b]).cross(ps[d]-ps[b])
			ns[a]+=aa
			ns[b]+=aa+bb
			ns[c]+=bb
			ns[d]+=aa+bb
	for j in range(rows+1):
		for i in sides:
			var idx:=j*sides+i
			ns[idx]=Vector3.UP if j==0 else (Vector3.DOWN if j==rows else ns[idx].normalized())
	for j in rows:
		for i in sides:
			var a:=j*sides+i
			var b:=j*sides+(i+1)%sides
			var d:=a+sides
			var c:=b+sides
			_tri(st,ps[a],ps[d],ps[b],ns[a],ns[d],ns[b],cs[a],cs[d],cs[b])
			_tri(st,ps[b],ps[d],ps[c],ns[b],ns[d],ns[c],cs[b],cs[d],cs[c])
	st.index()
	return MeshUpload.commit(st)

func _plant_mesh(kind:String,variant:int)->ArrayMesh:
	_design_rng.seed=1091+kind.hash()+variant*483
	var st := _surface("plant")
	var deep := Color("#505843")
	var bright := Color("#8a9067")
	match kind:
		"grass","reeds":
			var reeds:=kind=="reeds"
			var count:=21 if reeds else (18 if compact else 25)
			for i in count:
				var az:=_design_rng.randf()*TAU
				var dir:=_random_dir(az)
				var root:=dir*_design_rng.randf_range(.015,.23 if reeds else .64)
				if not reeds:
					root+=_random_dir((i%4)*1.91+variant*.37)*.25
				var h:=_design_rng.randf_range(.38,1.03) if reeds else _design_rng.randf_range(.08,.24)
				var delta:=dir*_design_rng.randf_range(.11,.54)*(.95 if reeds else .70)
				var rib:=Vector3(-dir.z,0,dir.x)*(.019 if reeds else .023)*_design_rng.randf_range(.68,1.22)
				var knee:=root+Vector3.UP*h*.69+delta*.27
				var tip:=root+Vector3.UP*h*(1.0 if reeds else .73)+delta
				var norm:=(Vector3.UP*.39+dir*.75).normalized()
				var hue:=bright.lerp(Color("#b0ad83"),_design_rng.randf_range(.0,.47))
				_tri(st,root-rib*.46,root+rib*.46,knee+rib,norm,norm,norm,deep,deep,hue,Vector2.ZERO,Vector2.ZERO,Vector2(1,.66))
				_tri(st,root-rib*.46,knee+rib,knee-rib,norm,norm,norm,deep,hue,deep.lerp(hue,.67),Vector2.ZERO,Vector2(1,.66),Vector2(0,.66))
				_tri(st,knee-rib,knee+rib,tip,norm,norm,norm,deep.lerp(hue,.67),hue,hue.lightened(.09),Vector2(0,.66),Vector2(1,.66),Vector2(.5,1))
			if reeds:
				for j in 3:
					var dir:=_random_dir(float(j)*2.399+variant)
					var base:=dir*.09
					var bloom:=base+Vector3.UP*_design_rng.randf_range(.89,1.29)+dir*.12
					_tube(st,base,bloom,.012,.008,deep,bright,5)
					_ellipse(st,bloom-Vector3.UP*.068,Vector3(.031,.115,.032),Color("#705037"),Color("#a97c4d"),7,4)
		"flower":
			var palettes:=[[Color("#c8c0aa"),Color("#e8dfc4")],
				[Color("#857f73"),Color("#cec8ad")],
				[Color("#aa946e"),Color("#dccda1")],
				[Color("#9b8c7a"),Color("#dccfb5")]]
			var tint:Array=palettes[variant]
			for i in 11:
				var az:=i*2.39996+variant*.61
				var dir:=_random_dir(az)
				var root:=dir*sqrt((i+.3)/11.)*.59
				var h:=_design_rng.randf_range(.18,.45)
				var top:=root+Vector3.UP*h+dir*_design_rng.randf_range(.05,.22)
				_tube(st,root,top,.009,.0045,deep,bright,4)
				_leaf(st,root.lerp(top,.35),(dir+Vector3.UP*.43)*.21,.033,Vector3.UP,deep,bright)
				var secondary:=top-dir*.10+Vector3(0,-.11,.041)
				_tube(st,root.lerp(top,.68),secondary,.005,.003,deep,bright,4)
				if variant==FLOWER_LILAC:
					# Mophead hydrangea: small blooms gathered into a rounded corymb.
					for j in 5:
						var theta:=j*2.39996+az
						var petal:=top+_random_dir(theta)*.055+Vector3.UP*(.045-.012*j)
						_hydrangea_floret(st,petal,theta,tint[0],tint[1])
				else:
					_bloom(st,top,.076,az,tint[0],tint[1])
					_bloom(st,secondary,.043,az+.8,tint[1],tint[0])
		"fern":
			for i in 10:
				_frond(st,i*2.39996+variant*.6,_design_rng.randf_range(.53,1.06),_design_rng.randf_range(.50,.84),i)
		"shrub":
			_bush(st,variant)
	st.index()
	return MeshUpload.commit(st)

func _hydrangea_floret(st:SurfaceTool,base:Vector3,azimuth:float,shade:Color,lit:Color)->void:
	var face:=(_random_dir(azimuth)*.29+Vector3.UP).normalized()
	var tangent:=Vector3.UP.cross(face).normalized()
	var bitangent:=face.cross(tangent)
	for j in 4:
		var a:=TAU*j/4.
		var outward:=tangent*cos(a)+bitangent*sin(a)
		var side:=face.cross(outward)*.014
		var ridge:=base+outward*.023+face*.014
		var tip:=base+outward*.051+face*.006
		_tri(st,base,ridge-side,tip,face,face,face,shade,lit,lit)
		_tri(st,base,tip,ridge+side,face,face,face,shade,lit,lit)

func _bloom(st:SurfaceTool,base:Vector3,size:float,azimuth:float,base_col:Color,tip_col:Color)->void:
	var face:=(_random_dir(azimuth)*.43+Vector3.UP).normalized()
	var u:=Vector3.UP.cross(face).normalized()
	var v:=face.cross(u)
	for j in 6:
		var a:=TAU*j/6.
		var ray:=u*cos(a)+v*sin(a)
		_leaf(st,base,(ray+face*.13)*size,.38*size,face,base_col,tip_col)
	_ellipse(st,base+face*.006,Vector3(.022,.014,.022)*size/.076,Color("#ac7937"),Color("#dcb452"),6,3)

func _frond(st:SurfaceTool,angle:float,reach:float,h:float,variant:int)->void:
	var dir:=_random_dir(angle)
	var side:=Vector3(-dir.z,0,dir.x)
	var root:=dir*.035
	var foot:=Color("#29483b")
	var leaf:=Color("#477d52").lerp(Color("#729258"),float(variant%4)*.19)
	var last:=root
	for k in range(1,10):
		var f:=k/9.
		# The base rises steeply, then the tip of the frond bows toward the ground.
		var point:=root+dir*(reach*f)+Vector3.UP*h*(sin(f*2.16)*.91+.08*f)
		var width:=sin(PI*pow(f,.85))*.19*reach+.019*(1.-f)
		var stem_width:=lerpf(.012,.003,f)
		_tri(st,last-side*stem_width,last+side*stem_width,point+side*stem_width*.6,Vector3.UP,Vector3.UP,Vector3.UP,foot,leaf,leaf,Vector2.ZERO,Vector2.ZERO,Vector2(.5,f))
		_tri(st,last-side*stem_width,point+side*stem_width*.6,point-side*stem_width*.6,Vector3.UP,Vector3.UP,Vector3.UP,foot,leaf,leaf,Vector2.ZERO,Vector2(.5,f),Vector2(.5,f))
		if k>1:
			var attach:=last.lerp(point,.32)
			for sign_v in [-1.,1.]:
				var leaflet:Vector3=(side*float(sign_v)+dir*.32-Vector3.UP*.12)*width
				var normal:=(Vector3.UP-side*float(sign_v)*.21+dir*.15).normalized()
				_leaf(st,attach,leaflet,width*.18,normal,foot.lerp(leaf,.47),leaf.lightened(f*.11))
				if k<8:
					var small:=last.lerp(point,.77)
					_leaf(st,small,leaflet*.68,width*.102,normal,foot.lerp(leaf,.55),leaf)
		last=point

func _bush(st:SurfaceTool,variant:int)->void:
	var basal:=Color("#1e4845")
	var sunlit:=Color("#64915a") if variant!=1 else Color("#799252")
	for i in 9:
		var ray:=_random_dir(i*2.39996+variant)
		var length:=_design_rng.randf_range(.32,.70)
		var tip:=ray*length+Vector3.UP*_design_rng.randf_range(.59,1.0)
		var fork:=ray*length*.49+Vector3.UP*tip.y*.46
		_tube(st,Vector3.ZERO,fork,.025,.014,Color("#514c3e"),Color("#766b4d"),5)
		_tube(st,fork,tip,.013,.003,Color("#5c6044"),sunlit,5)
		for j in 7:
			var angle:=j*2.39996+i*.76
			var side:=_random_dir(angle)
			var f:=.22+.77*j/7.
			var start:=fork.lerp(tip,f)
			var spur:=start+side*_design_rng.randf_range(.11,.26)+Vector3.UP*.05
			_tube(st,start,spur,.005,.002,basal,sunlit,4)
			for k in 5:
				var a:=k*1.2566+angle
				var leafdir:=(_random_dir(a)+Vector3.UP*_design_rng.randf_range(-.32,.24))*.20
				var normal:=(Vector3.UP*.71+_random_dir(a)*.47).normalized()
				var tint:=basal.lerp(sunlit,.41+f*.47)
				_leaf(st,spur-Vector3.UP*.01,leafdir,.055,normal,basal.lerp(tint,.49),tint)
				if variant==2 and k==4 and j%3==0:
					_ellipse(st,spur+Vector3.UP*.021,Vector3.ONE*.025,Color("#6b596f"),Color("#a29ab4"),5,3)

func _place(key:String,transform:Transform3D) -> void:
	if not _placements.has(key):
		_placements[key]=[]
	_placements[key].append(transform)

func add_tree(pos:Vector3,size:float,kind:int=0) -> void:
	kind=clampi(kind,0,TREE_WILLOW)
	var variant := rng.randi_range(0,2)
	var key := "tree_%d_%d"%[kind,variant]
	if not _library.has(key):
		_library[key]=_tree_mesh(kind,variant)
	var basis:=Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size)
	var xf:=Transform3D(basis,pos)
	_place(key,xf)
	if kind!=3:
		var lod_kind:=kind if kind>=TREE_BLOSSOM else 3
		var lod:="distant_%d_%d"%[lod_kind,variant]
		if not _library.has(lod):
			var coarse:="tree_3_%d"%variant
			if lod_kind==3:
				if not _library.has(coarse):_library[coarse]=_tree_mesh(3,variant)
				_library[lod]=_library[coarse]
			else:
				_library[lod]=_tree_mesh(lod_kind,variant,true)
		_place(lod,xf)

func add_rock(pos:Vector3,size:Vector3) -> void:
	var variant:=rng.randi_range(0,3)
	var key:="rock_%d"%variant
	if not _library.has(key):
		_library[key]=_rock_mesh(variant)
	var basis:=Basis(Vector3.UP,rng.randf()*TAU)*Basis.from_scale(size)
	_place(key,Transform3D(basis,pos))

func _place_plant(kind:String,pos:Vector3,size:float,palette:int=-1) -> void:
	var variant:=rng.randi_range(0,2) if palette<0 else palette
	var key:="%s_%d"%[kind,variant]
	if not _library.has(key):
		_library[key]=_plant_mesh(kind,variant)
	_place(key,Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size),pos))

func add_grass(pos:Vector3,size:float) -> void:
	_place_plant("grass",pos,size)

func add_reeds(pos:Vector3,size:float) -> void:
	_place_plant("reeds",pos,size)

func add_flower(pos:Vector3,size:float,palette:int=-1) -> void:
	_place_plant("flower",pos,size,clampi(palette,-1,FLOWER_ROSE))

func add_fern(pos:Vector3,size:float) -> void:
	_place_plant("fern",pos,size)

func add_shrub(pos:Vector3,size:float) -> void:
	_place_plant("shrub",pos,size)

func _range_for(key:String)->Vector2:
	match key.get_slice("_",0):
		"tree": return Vector2(740.,835.) if key.begins_with("tree_3") else (Vector2(37.,50.) if compact else Vector2(69.,82.))
		"distant": return Vector2(740.,835.)
		"contact": return Vector2(27.,40.) if compact else Vector2(41.,62.)
		"rock": return Vector2(158.,190.)
		"shrub": return Vector2(93.,117.)
		"reeds": return Vector2(86.,110.)
		"fern": return Vector2(63.,89.)
		_: return Vector2(53.,77.)

func _batch_cell(key:String,transforms:Array,cell:Vector2i) -> void:
	var cell_origin:=Vector3((cell.x+.5)*CHUNK_SIZE,0,(cell.y+.5)*CHUNK_SIZE)
	var reach:=_range_for(key)
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.use_colors=true
	batch.mesh=_library[key]
	var paired := key.begins_with("tree_") and not key.begins_with("tree_3")
	batch.instance_count=transforms.size()
	var aabb:AABB
	var model_bounds:=batch.mesh.get_aabb()
	for i in transforms.size():
		var xf:Transform3D=transforms[i]
		xf.origin-=cell_origin
		batch.set_instance_transform(i,xf)
		batch.set_instance_color(i,Color.WHITE)
		var appears:float=(37.0 if compact else 69.0) if key.begins_with("distant_") else 0.0
		batch.set_instance_custom_data(i,Color(reach.x/1024.,reach.y/1024.,appears/1024.0,0. if paired else 1.))
		var bounds:=xf*model_bounds
		aabb=bounds if i==0 else aabb.merge(bounds)
	batch.custom_aabb=aabb.grow(1.65 if key.begins_with("tree_") else .85)
	var geo:=MultiMeshInstance3D.new()
	geo.position=cell_origin
	geo.multimesh=batch
	if key.begins_with("distant_"):
		geo.visibility_range_begin=maxf(0.0,(37.0 if compact else 69.0)-CHUNK_SIZE*.82)
	geo.visibility_range_end=reach.y+CHUNK_SIZE*.79+model_bounds.size.length()
	if key.get_slice("_",0) in ["contact","grass","flower","reeds","fern"]:
		geo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(geo)
	_batches.append(geo)

# Rest the soft footprint on the local terrain tangent. All source tree and
# rock variants share a single two-triangle mesh per visible spatial cell.
func _ground_contacts(geography: RefCounted) -> void:
	var patch := PlaneMesh.new()
	patch.size = Vector2(2.,2.)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/contact_shade.gdshader")
	material.render_priority = -3
	patch.material = material
	_library["contact"] = patch
	_placements["contact"] = []
	for key: String in _placements.keys():
		var tree := key.begins_with("tree_")
		if not tree and not key.begins_with("rock_"): continue
		for model: Transform3D in _placements[key]:
			var p := Vector2(model.origin.x,model.origin.z)
			var floor_y: float = geography.height(p)
			if absf(model.origin.y-floor_y)>1.0: continue
			var rx := maxf(.18,model.basis.x.length()*(.21 if tree else .71))
			var rz := maxf(.18,model.basis.z.length()*(.21 if tree else .71))
			var dx: float = geography.height(p+Vector2(.6,0.))-floor_y
			var dz: float = geography.height(p+Vector2(0.,.6))-floor_y
			var up := Vector3(-dx,.6,-dz).normalized()
			var tangent := model.basis.x.slide(up).normalized()
			var frame := Basis(tangent*rx,up,tangent.cross(up)*rz)
			_place("contact",Transform3D(frame,Vector3(p.x,floor_y+.034,p.y)))

func finish(geography: RefCounted = null) -> void:
	if geography != null:
		_ground_contacts(geography)
	for previous in _batches:
		previous.queue_free()
	_batches.clear()
	for key in _placements:
		var cells:Dictionary={}
		for transform:Transform3D in _placements[key]:
			var cell:=Vector2i(floori(transform.origin.x/CHUNK_SIZE),floori(transform.origin.z/CHUNK_SIZE))
			if not cells.has(cell):
				cells[cell]=[]
			cells[cell].append(transform)
		for cell in cells:
			_batch_cell(key,cells[cell],cell)

func _revolve(st:SurfaceTool,profile:Array,palette:Array,sides:int,offset:Vector3,twist:float=0.,rainbow:bool=false) -> void:
	var pts:=PackedVector3Array()
	var ns:=PackedVector3Array()
	var cs:=PackedColorArray()
	for j in profile.size():
		var p:Vector2=profile[j]
		var next:Vector2=profile[mini(profile.size()-1,j+1)]
		var prior:Vector2=profile[maxi(0,j-1)]
		var tangent:Vector2=(next-prior).normalized()
		for i in sides:
			var a:=TAU*i/sides
			var radial:=Vector3(cos(a),0,sin(a))
			var width:=p.x*(1.+twist*(.53*cos(5.*a)+.31*sin(3.*a+.7)+.16*cos(2.*a-.3)))
			pts.append(offset+radial*width+Vector3.UP*p.y)
			ns.append((radial*tangent.y-Vector3.UP*tangent.x).normalized())
			var color:Color=palette[mini(j,palette.size()-1)]
			if rainbow:
				var shift:=.12*float(j)/profile.size()
				var rainbow_color:=Color.from_hsv(fposmod(.54+float(i)/sides+shift,1.),.53,.95)
				color=rainbow_color.lerp(color,.18+.3*float(j)/profile.size())
			cs.append(color)
	for j in range(profile.size()-1):
		for i in sides:
			var a:=j*sides+i
			var b:=j*sides+(i+1)%sides
			var c:=b+sides
			var d:=a+sides
			_tri(st,pts[a],pts[b],pts[c],ns[a],ns[b],ns[c],cs[a],cs[b],cs[c])
			_tri(st,pts[a],pts[c],pts[d],ns[a],ns[c],ns[d],cs[a],cs[c],cs[d])

func _mushroom(kind:int) -> ArrayMesh:
	var st:=_surface("enchanted" if kind>=2 else "item")
	var cap_shades:=[Color("#c99a65"),Color("#cb493d"),Color("#385fae"),Color("#a1adb6")]
	var top_shades:=[Color("#efc895"),Color("#ed6c4f"),Color("#859ed8"),Color("#dab4da")]
	var cap:Color=cap_shades[kind]
	var top:Color=top_shades[kind]
	var ivory:=Color("#f2ddb6")
	var colors:=[Color("#c9b192"),ivory,Color("#e1c69e"),Color("#bd9f83"),Color("#cfb391")]
	var stem:=[Vector2(.035,.001),Vector2(.046,.029),Vector2(.033,.093),Vector2(.025,.156),Vector2(.032,.181)]
	_revolve(st,stem,colors,16,Vector3.ZERO,.075)
	var peak:=.243 if kind==0 else .268
	var under:=Color("#d7bea3")
	var brim:=Color("#efdbb9")
	var prof:=[Vector2(.0,.159),Vector2(.033,.158),Vector2(.103,.155),Vector2(.132,.163),Vector2(.141,.175)]
	_revolve(st,prof,[under.darkened(.13),under,brim,ivory,brim],24,Vector3.ZERO,.055)
	var outer:=[Vector2(.141,.175),Vector2(.132,.188),Vector2(.106,.218),Vector2(.071,peak-.012),Vector2(.032,peak),Vector2(.0,peak-.002)]
	_revolve(st,outer,[cap.darkened(.18),cap,cap.lerp(top,.40),top,top.lightened(.06),top],32,Vector3.ZERO,.055,kind==3)
	# Fine radial gills stay attached to the cap even when the material is collected.
	for j in 30:
		var az:=TAU*j/30.
		var d:=_random_dir(az)
		var a:=d*.036+Vector3.UP*.155
		var b:=d*.129+Vector3.UP*.165
		var mid:=d*.095+Vector3.UP*(.149+.002*sin(az*4.))
		var spread:=Vector3(-d.z,0,d.x)*.0025
		_tri(st,a,mid,b,Vector3.DOWN,Vector3.DOWN,Vector3.DOWN,under,ivory,under)
		_tri(st,mid-spread,mid+spread,b,Vector3.DOWN,Vector3.DOWN,Vector3.DOWN,brim,ivory,under)
	var spot_color:=Color("#f5dbac") if kind!=2 else Color("#b4dddb")
	for j in (14 if kind==0 else 23):
		var az:=j*2.39996+.61*kind
		var r:=.133*sqrt((j+.40)/(14. if kind==0 else 23.))
		var size:=(.0056+.005*(.5+.5*cos(j*4.1)))*(.67 if kind==0 else 1.)
		var middle:=Vector2(cos(az),sin(az))*r
		var face:=Vector3(cos(az)*.38,1.,sin(az)*.38).normalized()
		var center:=_cap_point(middle,outer)
		for m in 8:
			var t:=TAU*m/8.
			var tt:=TAU*(m+1)/8.
			var a:=_cap_point(middle+Vector2(cos(t),sin(t)*.83)*size,outer)
			var b:=_cap_point(middle+Vector2(cos(tt),sin(tt)*.83)*size,outer)
			_flat(st,center,a,b,face,spot_color)
	st.index()
	return MeshUpload.commit(st)

func _cap_point(p:Vector2,profile:Array)->Vector3:
	var az:=atan2(p.y,p.x)
	var r:=p.length()/(1.+.055*(.53*cos(5.*az)+.31*sin(3.*az+.7)+.16*cos(2.*az-.3)))
	for i in range(profile.size()-1):
		var outer:Vector2=profile[i]
		var inner:Vector2=profile[i+1]
		if r>=inner.x:
			var factor:=clampf((outer.x-r)/maxf(.000001,outer.x-inner.x),0,1)
			return Vector3(p.x,lerpf(outer.y,inner.y,factor)+.0006,p.y)
	var top:Vector2=profile.back()
	return Vector3(p.x,top.y+.0006,p.y)

func _fruit(pear:bool) -> ArrayMesh:
	var st:=_surface("item")
	var profile:Array
	var colors:Array
	if pear:
		profile=[Vector2(0,.008),Vector2(.032,.0),Vector2(.059,.025),Vector2(.063,.054),Vector2(.055,.081),Vector2(.035,.11),Vector2(.024,.144),Vector2(.013,.154),Vector2(0,.15)]
		colors=[Color("#a89549"),Color("#bba951"),Color("#c7b85c"),Color("#daca69"),Color("#d5c96b"),Color("#c7ba5c"),Color("#b2ac58"),Color("#b9af67"),Color("#a79d57")]
	else:
		profile=[Vector2(0,.011),Vector2(.033,0),Vector2(.053,.021),Vector2(.065,.061),Vector2(.064,.094),Vector2(.055,.114),Vector2(.031,.122),Vector2(0,.109)]
		colors=[Color("#804035"),Color("#a34a37"),Color("#c64a3b"),Color("#d44838"),Color("#de6345"),Color("#e87952"),Color("#da8651"),Color("#b5693c")]
	_revolve(st,profile,colors,26,Vector3.ZERO,.055)
	var y:=.151 if pear else .110
	var joint:=Vector3(.007,y+.028,-.003)
	_tube(st,Vector3(0,y,0),joint,.0045,.003,Color("#6e533a"),Color("#8b6a42"),6)
	_tube(st,joint,joint+Vector3(.009,.019,0),.003,.002,Color("#7b5d3c"),Color("#9e8050"),5)
	_leaf(st,joint,Vector3(-.052,.009,.010),.015,Vector3(.1,.8,.48),Color("#477335"),Color("#91aa4c"))
	_leaf(st,joint+Vector3(0,.003,0),Vector3(.018,.009,-.026),.009,Vector3.UP,Color("#5b7d38"),Color("#95a954"))
	if pear:
		for i in 20:
			var a:=i*2.39996
			var yj:=.034+.040*(.5+.5*sin(i*9.11))
			var radius:=.063-.006*absf(yj-.055)/.020
			var pp:=_random_dir(a)*radius+Vector3.UP*yj
			_ellipse(st,pp,Vector3.ONE*.0015,Color("#b09f50"),Color("#b6a45b"),4,2)
	st.index()
	return MeshUpload.commit(st)

func _model(mesh:Mesh) -> Node3D:
	var root:=Node3D.new()
	var geometry:=MeshInstance3D.new()
	geometry.mesh=mesh
	root.add_child(geometry)
	return root

# Collected and regrown items share one contact batch. No per-frame scene
# query, nodes per shadow, or extra lights. Hanging fruit never gets a stamp.
var _item_shadows: MultiMesh

func setup_item_shadows(count: int) -> void:
	var shape := PlaneMesh.new()
	shape.size = Vector2(.55,.45)
	var shade := ShaderMaterial.new()
	shade.shader = preload("res://shaders/contact_shade.gdshader")
	shape.material = shade
	_item_shadows = MultiMesh.new()
	_item_shadows.transform_format = MultiMesh.TRANSFORM_3D
	_item_shadows.use_custom_data = true
	_item_shadows.mesh = shape
	_item_shadows.instance_count = count
	for i in count: _hide_item_shade(i)
	var batch := MultiMeshInstance3D.new()
	batch.name = "HarvestShade"
	batch.multimesh = _item_shadows
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)

func shade_item(index: int, item: Node3D, geo: RefCounted) -> void:
	var p := item.position
	var q := Vector2(p.x,p.z)
	var dx: float = geo.height(q+Vector2(.2,0.))-p.y
	var dz: float = geo.height(q+Vector2(0.,.2))-p.y
	var up := Vector3(-dx,.2,-dz).normalized()
	var xf := Transform3D(Basis(Quaternion(Vector3.UP,up)),p+Vector3.UP*.029)
	_item_shadows.set_instance_transform(index,xf)
	_item_shadows.set_instance_custom_data(index,Color(12./1024.,25./1024.,0.,1.))
	var bounds := AABB(p-Vector3.ONE,Vector3.ONE*2.)
	_item_shadows.custom_aabb = bounds if not _item_shadows.custom_aabb.has_volume() else _item_shadows.custom_aabb.merge(bounds)
	item.tree_exiting.connect(_hide_item_shade.bind(index),CONNECT_ONE_SHOT)

func _hide_item_shade(index: int) -> void:
	_item_shadows.set_instance_transform(index,Transform3D(Basis.IDENTITY,Vector3.DOWN*4096.))
	_item_shadows.set_instance_custom_data(index,Color(0.,.001,0.,0.))

func make_item(kind:int) -> Node3D:
	kind=clampi(kind,0,5)
	var key:="item_%d"%kind
	if not _library.has(key):
		if kind<4:
			_library[key]=_mushroom(kind)
		else:
			_library[key]=_fruit(kind==5)
	return _model(_library[key])

func _frog_mesh()->ArrayMesh:
	var st:=_surface("item")
	var sage:=Color("#729454")
	var jade:=Color("#95b55e")
	var dark:=Color("#4f7652")
	var belly:=Color("#e0dab0")
	var eye:=Color("#d6bc66")
	_ellipse(st,Vector3(0,.031,-.018),Vector3(.043,.031,.064),dark,jade,16,9,.038)
	_ellipse(st,Vector3(0,.018,.004),Vector3(.038,.017,.047),belly.darkened(.15),belly,13,7)
	_ellipse(st,Vector3(0,.040,.041),Vector3(.045,.026,.045),sage,jade.lightened(.05),16,9,.025)
	_ellipse(st,Vector3(0,.028,.065),Vector3(.037,.012,.023),belly,belly.lerp(sage,.30),13,6)
	for side in [-1.,1.]:
		var s:float=side
		# Golden iris with a horizontal pupil, raised clear of the forehead.
		_ellipse(st,Vector3(s*.026,.060,.048),Vector3(.014,.016,.014),sage,jade,10,6)
		var eye_center:=Vector3(s*.030,.064,.056)
		_ellipse(st,eye_center,Vector3(.011,.011,.009),eye.darkened(.20),eye,12,7)
		_ellipse(st,eye_center+Vector3(s*.002,.0004,.007),Vector3(.007,.0025,.0024),Color("#23332e"),Color("#26322d"),9,4)
		_ellipse(st,eye_center+Vector3(s*.001,.004,.007),Vector3.ONE*.0019,Color("#f9f3c8"),Color.WHITE,6,4)
		_ellipse(st,Vector3(s*.014,.049,.080),Vector3(.002,.0014,.0017),dark,dark,6,3)
		# Forelegs fold forward, the long hind legs tuck along the back.
		var shoulder:=Vector3(s*.033,.033,.032)
		var elbow:=Vector3(s*.048,.014,.012)
		var hand:=Vector3(s*.060,.006,.046)
		_tube(st,shoulder,elbow,.009,.0057,sage,jade,8)
		_tube(st,elbow,hand,.006,.0038,jade,jade.lightened(.09),7)
		var hip:=Vector3(s*.032,.032,-.044)
		var knee:=Vector3(s*.053,.019,-.019)
		var ankle:=Vector3(s*.054,.009,-.073)
		var hind_foot:=Vector3(s*.067,.005,-.055)
		_ellipse(st,(hip+knee)*.5,Vector3(.016,.017,.028),dark,sage,11,6)
		_tube(st,knee,ankle,.011,.0055,jade,sage,8)
		_tube(st,ankle,hind_foot,.0058,.0032,sage,jade,7)
		for j in 3:
			var front_tip:=hand+Vector3(s*(.0035+j*.005),-.003,.020-j*.004)
			var back_tip:=hind_foot+Vector3(s*(.003+j*.005),-.002,.024-j*.004)
			_tube(st,hand,front_tip,.0021,.0008,jade,jade.lightened(.08),5)
			_tube(st,hind_foot,back_tip,.0022,.0008,jade,jade.lightened(.08),5)
			_ellipse(st,front_tip,Vector3(.0023,.0013,.0027),jade,jade.lightened(.12),6,3)
			_ellipse(st,back_tip,Vector3(.0025,.0011,.0028),jade,jade.lightened(.1),6,3)
		var stripe_pts:=[Vector3(s*.022,.056,.018),Vector3(s*.026,.056,-.013),Vector3(s*.019,.054,-.045),Vector3(s*.013,.046,-.065)]
		for j in 3:
			_tube(st,stripe_pts[j],stripe_pts[j+1],.0017,.0014,Color("#b9bc71"),Color("#bcc57b"),5)
		for j in 7:
			var z:=-.062+.010*j
			var x:=s*(.012+.006*cos(2.7*j))
			var y:=.031+.031*sqrt(maxf(.03,1.-pow(x/.043,2)-pow((z+.018)/.064,2)))
			_ellipse(st,Vector3(x,y,z),Vector3(.0031,.0009,.0047),dark,dark.lightened(.07),7,3)
	st.index()
	return MeshUpload.commit(st)

func make_frog() -> Node3D:
	if not _library.has("frog"):
		_library["frog"]=_frog_mesh()
	return _model(_library["frog"])
