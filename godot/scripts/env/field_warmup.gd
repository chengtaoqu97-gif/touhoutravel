extends RefCounted

# Force actual GLES draws once, including the instanced vertex format. Do not
# change the player's camera, scene visibility or reflection layers.
static func draw(root: Node3D, water: ShaderMaterial, grass: Mesh, effects: ShaderMaterial) -> void:
	if DisplayServer.get_name()=="headless": return
	var target := SubViewport.new()
	target.size = Vector2i(32,32)
	target.own_world_3d = true
	target.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(target)
	var eye := Camera3D.new()
	target.add_child(eye)
	eye.position = Vector3(0,1.2,2.1)
	eye.look_at(Vector3.ZERO)
	var plane := PlaneMesh.new()
	plane.material = water
	var surface := MeshInstance3D.new()
	surface.mesh = plane
	target.add_child(surface)
	var card := QuadMesh.new()
	card.material = effects
	for mesh: Mesh in [grass,card]:
		var inst := MultiMeshInstance3D.new()
		var group := MultiMesh.new()
		group.transform_format = MultiMesh.TRANSFORM_3D
		group.use_custom_data = true
		group.mesh = mesh
		group.instance_count = 1
		group.set_instance_transform(0,Transform3D.IDENTITY)
		group.set_instance_custom_data(0,Color(0,1,.3,0))
		inst.multimesh = group
		target.add_child(inst)
	await RenderingServer.frame_post_draw
	if is_instance_valid(target): target.queue_free()
