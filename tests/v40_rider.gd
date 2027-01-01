extends SceneTree
## Run with --path godot --script ../tests/v40_rider.gd, or against the exported PCK.
var failures := 0
var a: Node3D
var rig: Skeleton3D

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, description: String) -> void:
	if ok:
		print("PASS ",description)
	else:
		failures += 1
		push_error(description)

func _run() -> void:
	a = load("res://rider/marisa_rider.tscn").instantiate()
	root.add_child(a)
	rig = a._skeleton
	_check_skin()
	_check_motion()
	a.queue_free()
	await process_frame
	quit(1 if failures else 0)

func _check_skin() -> void:
	var is_new := a.find_child("Midnight Hat", true, false) != null
	var normalized := true
	if is_new:
		for name in ["Body", "Head", "Spring_05_skirt", "Spring_06_bow_tails"]:
			var part: MeshInstance3D = a.find_child(name, true, false)
			var data := part.mesh.surface_get_arrays(0)
			var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
			for k in range(0, bones.size(), 4):
				var sum := 0.
				for j in range(k, k + 4):
					sum += weights[j]
				normalized = normalized and absf(sum - 1.) < .002
		check(normalized, "four normalized bind weights per vertex")
		var face: MeshInstance3D = a.find_child("Head", true, false)
		check(face.mesh.get_blend_shape_count() >= 9 and face.find_blend_shape_by_name(&"まばたき") >= 0, "facial morphs including blink")
		check(face.get_active_material(0).next_pass != null and face.get_active_material(1).next_pass == null, "outline excludes eyes and facial details")
		var skirt: MeshInstance3D = a.find_child("Spring_05_skirt", true, false)
		check(skirt.get_active_material(0).next_pass.shader.resource_path.ends_with("marisa_ink.gdshader"), "ink shader on skirt hem")
		var hat: MeshInstance3D = a.find_child("Midnight Hat", true, false)
		check(hat.get_active_material(0).next_pass.shader.resource_path.ends_with("marisa_ink.gdshader"), "ink shader on witch hat")
		return
	var used := {}
	for name in ["身", "衬衫", "蝴蝶结", "外套"]:
		var part: MeshInstance3D = a.find_child(name,true,false)
		var data := part.mesh.surface_get_arrays(0)
		var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
		for k in range(0, bones.size(), 4):
			var sum := 0.
			for j in range(k,k+4):
				sum += weights[j]
				if weights[j] > .05:
					used[part.skin.get_bind_name(bones[j])] = true
			normalized = normalized and absf(sum-1.) < .001
	check(normalized,"four normalized bind weights per vertex")
	for side: String in [".L",".R"]:
		for label: String in ["SoftArm","SoftCalf","Waist","Sleeve","Cuff","Ribbon"]:
			check(used.has(StringName(label+side)), "weighted " + label + side)
	var face: MeshInstance3D = a.find_child("脸",true,false)
	check(face.mesh.get_blend_shape_count()==45 and face.find_blend_shape_by_name(&"まばたき")>=0,"original facial morphs")
	check(face.get_active_material(0).next_pass != null and face.get_active_material(3).next_pass == null,"outline excludes irises")
	var skirt: MeshInstance3D = a.find_child("裙",true,false)
	check(skirt.get_active_material(0).next_pass.shader.resource_path.ends_with("marisa_ink.gdshader"),"ink shader on hem")

func _offset(name: String) -> float:
	var id := rig.find_bone(name)
	return rig.get_bone_pose_position(id).distance_to(rig.get_bone_rest(id).origin)

func _tip(name: String) -> Vector3:
	return rig.get_bone_global_pose(rig.find_bone(name)).origin

func _check_motion() -> void:
	var is_new := rig.find_bone("Swing_Skirt_00_1") >= 0
	for fps in [30,60]:
		var dt := 1. / float(fps)
		var peak := Vector3.ZERO
		for step in range(fps*2):
			var running: bool = step >= fps
			var speed := 3.65 if running else 1.7
			a.pose_ground(dt,speed,speed,running,false,0.)
			if not is_new:
				peak = peak.max(Vector3(_offset("SoftArm.L"),_offset("SoftCalf.R"),_offset("Waist.R")))
		if not is_new:
			print(fps, " fps peak mm ", peak*1000.)
			check(peak[peak.min_axis_index()] > .0001 and peak[peak.max_axis_index()] < .004,"soft motion stays within anatomical limits")
		for i in range(fps):
			a.pose_ground(dt,0.,0.,false,false,0.)
		if not is_new:
			check(_offset("SoftArm.L") < .0006 and _offset("SoftCalf.R") < .0006,"soft attachments settle on stop")
		for i in range(fps):
			a.pose_flight(dt,.24,.1,75.,.9)
		var ribbon := rig.find_bone("Swing_Sash_L_2" if is_new else "Ribbon.L")
		check(rig.get_bone_pose_rotation(ribbon).angle_to(rig.get_bone_rest(ribbon).basis.get_rotation_quaternion())>.1,"ribbon/sash tip catches the slipstream")
		for mode in [0.,1.]:
			a.side_weight = mode
			for i in 12: a.pose_flight(dt,.04,0.,21.,0.)
			if is_new:
				for pair in [["Swing_Skirt_00_3", "Swing_Skirt_01_3", "Swing_Skirt_11_3", "Fr"],
						["Swing_Skirt_06_3", "Swing_Skirt_05_3", "Swing_Skirt_07_3", "Bk"]]:
					var center := _tip(pair[0])
					var average := (_tip(pair[1]) + _tip(pair[2])) * .5
					check(center.distance_to(average) < .14, "continuous %s seam at saddle weight %.0f" % [pair[3], mode])
			else:
				for seam in ["Fr","Bk"]:
					var panel := "Skirt01" if seam=="Fr" else "Skirt10"
					var center := _tip("Skirt00.007."+seam)
					var average := (_tip(panel+".007.L")+_tip(panel+".007.R"))*.5
					check(center.distance_to(average)<.085,"continuous %s seam at saddle weight %.0f" % [seam,mode])
		a.position += Vector3(100.,340.,-450.)
		a.pose_ground(0.,0.,0.,false,false,0.)
		for i in 32: a.pose_ground(dt,0.,0.,false,false,0.)
		var valid := true
		for id in rig.get_bone_count():
			var bone := rig.get_bone_global_pose(id)
			valid = valid and bone.is_finite() and absf(bone.basis.determinant()-1.)<.003
		check(valid,"finite, unscaled transforms after dismount and snap")
