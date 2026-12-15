extends RefCounted
## Aya, the world drop, and the selfie all share one camera model.
static func decorate(camera_prop: Node3D) -> void:
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color("#20222a")
	body_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	body_mat.roughness = 0.55
	var silver_mat := StandardMaterial3D.new()
	silver_mat.albedo_color = Color("#d8dde6")
	silver_mat.metallic = 0.45
	silver_mat.roughness = 0.35

	var cam_box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.095, 0.065)
	cam_box.mesh = bm
	cam_box.material_override = body_mat
	cam_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera_prop.add_child(cam_box)

	var top_cap := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.142, 0.025, 0.067)
	top_cap.mesh = tm
	top_cap.position.y = 0.042
	top_cap.material_override = silver_mat
	top_cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera_prop.add_child(top_cap)

	var lens := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.032
	lm.bottom_radius = 0.036
	lm.height = 0.045
	lm.radial_segments = 14
	lens.mesh = lm
	lens.rotation.x = PI * 0.5
	lens.position = Vector3(0.0, -0.004, 0.044)
	lens.material_override = silver_mat
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera_prop.add_child(lens)

	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("#1d4051")
	glass.metallic = .58
	glass.roughness = .13
	var eye := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = .025
	disc.bottom_radius = .025
	disc.height = .006
	eye.mesh = disc
	eye.rotation.x = PI*.5
	eye.position = Vector3(0.,-.004,.068)
	eye.material_override = glass
	camera_prop.add_child(eye)
	var button := MeshInstance3D.new()
	var cap := CylinderMesh.new()
	cap.top_radius = .009
	cap.bottom_radius = .009
	cap.height = .012
	button.mesh = cap
	button.position = Vector3(-.048,.056,0.)
	button.material_override = body_mat
	camera_prop.add_child(button)
