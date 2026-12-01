extends RefCounted

const Geography = preload("res://scripts/env/landscape.gd")
const FLIGHT := preload("res://shaders/distant_birds.gdshader")

static func attach(parent: Node3D, geo: Geography, low: bool) -> void:
	var builder:=SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.,1.]:
		var tip:=Vector3(side*.92,.14,.20)
		var wrist:=Vector3(side*.42,.13,-.19)
		var flank:=Vector3(side*.09,0.,.17)
		for vertex: Vector3 in [Vector3(0.,0.,-.32),wrist,flank,flank,wrist,tip]:
			builder.add_vertex(vertex)
	var mesh:=builder.commit()
	var material:=ShaderMaterial.new()
	material.shader=FLIGHT
	var centers: Array[Vector3] = [Vector3(140.,38.,690.),Vector3(-315.,52.,-710.),geo.point(geo.forest_entry)+Vector3(73.,48.,-132.)]
	for i in (2 if low else centers.size()):
		var flock:=MultiMeshInstance3D.new()
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_custom_data=true
		batch.mesh=mesh
		batch.instance_count=6 if low else 9
		for j in batch.instance_count:
			var offset:=Vector3((j-3.)*3.6,sin(j*7.1)*1.35,absf(j-3.)*3.2)
			batch.set_instance_transform(j,Transform3D(Basis.IDENTITY,offset))
			batch.set_instance_custom_data(j,Color(fposmod(j*.618,1.),j*.07,fposmod(j*.77,1.),1.))
		flock.name="Swallows"
		flock.position=centers[i]
		flock.multimesh=batch
		flock.custom_aabb=AABB(Vector3(-56,-8,-50),Vector3(115,16,109))
		flock.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flock.material_override=material
		parent.add_child(flock)
