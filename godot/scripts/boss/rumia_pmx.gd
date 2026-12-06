extends RefCounted
## Device-local import for Aluda's Rumia. The layout records byte addresses and
## joint aliases only. Positions, weights, UVs, triangles and morphs come from the selected file.
const LAYOUT := preload("res://boss/rumia/pmx_layout.json")
const DIGEST := "fa5e7d8595c8c8c2a9a47456a1d5645c374be2f9d4116b2bbb4034071dc2605f"
const SIZE := 1624287
const CACHE := "user://rumia-aluda.pmx"
const SCALE := .104
const PALETTE := {1:"ffe2d1",2:"fff9ee",3:"bb3445",6:"71513c",7:"fff5dc",10:"f9d6bd",11:"f6d2bb",13:"f5efe5",14:"f3ece6",21:"efe3d5",24:"fcf7e9",25:"302b37",26:"30263a",27:"38323e",28:"aa2941",29:"e9bd65",30:"b92b45",31:"833746",34:"eac26a",35:"f1cb78"}
const ATLAS := {1:"ru_face_z",2:"ru_face_z",3:"ru_face_z",6:"ru_face_z",7:"ru_face_z",10:"ru_body_z",11:"ru_body_z",13:"ru_body_z",14:"ru_pants",21:"ru_pants",24:"ru_suit",25:"ru_suit",26:"ru_skirt",27:"ru_skirt",28:"ru_suit",29:"ru_hair_z",30:"ru_hair_z",31:"ru_suit",34:"ru_hair_z",35:"ru_hair_z"}

var source: PackedByteArray
var point := PackedVector3Array()
var normal := PackedVector3Array()
var uv := PackedVector2Array()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var index_start := 0
var layout: Dictionary = LAYOUT.data
var textures := {}

static func valid(data: PackedByteArray) -> bool:
	if data.size()!=SIZE:return false
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(data)
	return hash.finish().hex_encode()==DIGEST

func vector(at: int) -> Vector3:
	return Vector3(source.decode_float(at), source.decode_float(at+4), -source.decode_float(at+8))

func read_vertices() -> void:
	var p := int(layout.vertex_start)
	var count := source.decode_u32(p-4)
	point.resize(count)
	normal.resize(count)
	uv.resize(count)
	bones.resize(count*4)
	weights.resize(count*4)
	var remap: Array = layout.binding
	for i in count:
		point[i]=vector(p)*SCALE
		normal[i]=vector(p+12).normalized()
		uv[i]=Vector2(source.decode_float(p+24),source.decode_float(p+28))
		var kind:=source[p+32]
		p+=33
		var n:=1 if kind==0 else (4 if kind==2 else 2)
		for j in n:
			var joint:=source.decode_s16(p+2*j)
			bones[i*4+j]=int(remap[joint]) if joint>=0 else 0
		p+=2*n
		weights[i*4]=1.
		if n==4:
			for j in 4: weights[i*4+j]=source.decode_float(p+j*4)
			p+=16
		elif n==2:
			weights[i*4]=source.decode_float(p)
			weights[i*4+1]=1.-weights[i*4]
			p+=40 if kind==3 else 4
		p+=4
	index_start=p+4

func morph(key: String) -> Dictionary:
	var delta: Dictionary={}
	var p:=int(layout[key])
	var count:=source.decode_u32(p)
	p+=4
	for i in count:
		delta[source.decode_u16(p)]=vector(p+2)*SCALE
		p+=14
	return delta

func skeleton() -> Skeleton3D:
	var rig:=Skeleton3D.new()
	rig.name="Skeleton"
	var rows: Array=layout.joints
	for row: Array in rows:rig.add_bone(str(row[0]))
	for i in rows.size():
		var row: Array=rows[i]
		var parent:=int(row[2])
		var offset:=vector(int(row[1]))*SCALE
		if parent>=0:
			rig.set_bone_parent(i,parent)
			offset-=vector(int(rows[parent][1]))*SCALE
		rig.set_bone_rest(i,Transform3D(Basis.IDENTITY,offset))
	rig.reset_bone_poses()
	return rig

func make_material(id: int) -> StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.resource_name=str(ATLAS[id])
	mat.cull_mode=BaseMaterial3D.CULL_BACK
	mat.roughness=.88
	mat.diffuse_mode=BaseMaterial3D.DIFFUSE_BURLEY
	mat.metallic_specular=.16
	if textures.has(ATLAS[id]):
		mat.albedo_texture=textures[ATLAS[id]]
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold=.32
	else:
		mat.vertex_color_use_as_albedo=true
		mat.vertex_color_is_srgb=true
	return mat

func tint(id: int, v: Vector3, box: AABB) -> Color:
	var c:=Color(str(PALETTE[id]))
	var t:=clampf((v.y-box.position.y)/maxf(box.size.y,.001),0.,1.)
	if id in [29,34,35]:
		return Color("d49650").lerp(c,t*.6+.4).lerp(Color("ffdfa0"),.33*exp(-pow((t-.72)*5.,2.)))
	if id==3:
		var x: float=(absf(v.x)-absf(box.end.x)*.63)/maxf(.001,box.size.x*.21)
		var y: float=(t-.5)*2.
		var radial:=Vector2(x,y).length()
		c=Color("a92643").lerp(Color("ed925b"),(1.-t)*.93)
		c=c.lerp(Color("4d263c"),smoothstep(.65,1.04,radial)*.75)
		return c.lerp(Color("3a1c37"),1.-smoothstep(.28,.51,Vector2(x,y*.72).length()))
	if id==1:
		var cheeks:=exp(-pow((absf(v.x)-box.size.x*.29)/(box.size.x*.16),2.)-pow((t-.37)*7.,2.))
		return c.lerp(Color("efad9f"),cheeks*.31)
	if id in [25,26,27]:
		return c.darkened(.16*(1.-t)).lerp(Color("5b5160"),.14*t)
	return c

# Eyelashes and the inside of the mouth share the face material, but occupy
# separate UV islands. Preserve those details when the original face PNG is absent.
func facial_accents(ids: PackedInt32Array, indices: PackedInt32Array) -> Dictionary:
	var parent:=PackedInt32Array()
	parent.resize(ids.size())
	for i in ids.size():parent[i]=i
	for i in range(0,indices.size(),3):
		var root:=indices[i]
		while parent[root]!=root:root=parent[root]
		for k in [1,2]:
			var child:=indices[i+k]
			while parent[child]!=child:child=parent[child]
			parent[child]=root
	var bounds: Dictionary={}
	for i in ids.size():
		var root:=i
		while parent[root]!=root:root=parent[root]
		parent[i]=root
		var v:=point[ids[i]]
		var box: AABB=bounds.get(root,AABB(v,Vector3.ZERO))
		bounds[root]=box.expand(v)
	var accents: Dictionary={}
	for i in ids.size():
		var box: AABB=bounds[parent[i]]
		if box.position.x*box.end.x>0.:
			accents[ids[i]]=Color("633846")
		elif box.size.x<.10:
			accents[ids[i]]=Color("a05a60") if box.size.x>.065 else Color("bd7876")
	return accents

func surface(mesh: ArrayMesh, id: int, start: int, count: int, expressions: Array[Dictionary]) -> void:
	var lookup: Dictionary={}
	var ids:=PackedInt32Array()
	var indices:=PackedInt32Array()
	indices.resize(count)
	for i in count:
		var src:=source.decode_u16(index_start+2*(start+i))
		if not lookup.has(src):
			lookup[src]=ids.size()
			ids.append(src)
		indices[i]=int(lookup[src])
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var uvs:=PackedVector2Array()
	var joints:=PackedInt32Array()
	var w:=PackedFloat32Array()
	var colors:=PackedColorArray()
	var box:=AABB(point[ids[0]],Vector3.ZERO)
	for i in ids:box=box.expand(point[i])
	var accents:=facial_accents(ids,indices) if id==1 else {}
	for i in ids:
		vertices.append(point[i])
		normals.append(normal[i].lerp(Vector3(0,.35,.94),.52).normalized() if id==1 else normal[i])
		uvs.append(uv[i])
		colors.append(accents.get(i,tint(id,point[i],box)))
		for j in 4:
			joints.append(bones[i*4+j])
			w.append(weights[i*4+j])
	for i in range(0,count,3):
		var a:=indices[i]
		var b:=indices[i+1]
		var c:=indices[i+2]
		if (vertices[b]-vertices[a]).cross(vertices[c]-vertices[a]).dot(normal[ids[a]]+normal[ids[b]]+normal[ids[c]])>0.:
			indices[i+1]=c
			indices[i+2]=b
	var arr: Array=[]
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=vertices
	arr[Mesh.ARRAY_NORMAL]=normals
	arr[Mesh.ARRAY_TEX_UV]=uvs
	arr[Mesh.ARRAY_COLOR]=colors
	arr[Mesh.ARRAY_BONES]=joints
	arr[Mesh.ARRAY_WEIGHTS]=w
	arr[Mesh.ARRAY_INDEX]=indices
	var shapes: Array[Array]=[]
	for offsets: Dictionary in expressions:
		var delta:=PackedVector3Array()
		for i in ids:delta.append(offsets.get(i,Vector3.ZERO))
		var shape: Array=[]
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX]=delta
		var zero:=PackedVector3Array()
		zero.resize(ids.size())
		shape[Mesh.ARRAY_NORMAL]=zero
		shapes.append(shape)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr,shapes)
	mesh.surface_set_material(mesh.get_surface_count()-1,make_material(id))

func build(data: PackedByteArray) -> Node3D:
	if not valid(data):return null
	source=data
	read_vertices()
	var mesh:=ArrayMesh.new()
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_RELATIVE
	for name: String in ["LakeSmile","Blink","Focus","Voice"]:
		mesh.add_blend_shape(name)
	var rig:=skeleton()
	var face:=MeshInstance3D.new()
	var first:=0
	var smile:=morph("grin")
	for vertex: int in smile:
		smile[vertex]*=.78
	var eye_offsets:=morph("smile")
	for vertex: int in eye_offsets:
		# The grin lifts the mouth; the original smile softens the eyes.
		var eye_smile: Vector3=eye_offsets[vertex]
		smile[vertex]=smile.get(vertex,Vector3.ZERO)+eye_smile*.28
	var expressions: Array[Dictionary]=[smile,morph("blink"),morph("focus"),morph("voice")]
	for key: String in ATLAS.values():
		if textures.has(key):continue
		var path:="user://rumia-"+key+".png"
		if FileAccess.file_exists(path):
			var img:=Image.load_from_file(path)
			if img and not img.is_empty():
				img.generate_mipmaps()
				textures[key]=ImageTexture.create_from_image(img)
	for id in layout.materials.size():
		var count:=source.decode_u32(int(layout.materials[id]))
		if PALETTE.has(id):surface(mesh,id,first,count,expressions)
		first+=count
	var result:=Node3D.new()
	result.name="AludaRumia"
	result.add_child(rig)
	rig.add_child(face)
	face.mesh=mesh
	face.skin=rig.create_skin_from_rest_transforms()
	face.skeleton=NodePath("..")
	return result
