extends SceneTree
## Run against the exported PCK to include the gatekeeper's licensed model.
var failures := 0
var sampled := {}

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _sample(m: SkeletonModifier3D) -> void:
	var rig := m.get_skeleton()
	var id: int = m._torso
	var shift := rig.get_bone_pose_position(id).distance_to(rig.get_bone_rest(id).origin)
	sampled[m.role] = maxf(shift,sampled.get(m.role,0.))

func _run() -> void:
	var roles := ["cirno","rumia","aya","meiling","patchouli"]
	for who in roles:
		if who == "meiling" and not ResourceLoader.exists("res://boss/meiling/meiling.glb"):
			print("SKIP gatekeeper in source-only checkout")
			continue
		var book: bool = who == "patchouli"
		var path := "res://boss/patchouli/controller.gd" if book else "res://scripts/boss/%s_pose.gd" % who
		var actor: Node3D = load(path).new()
		root.add_child(actor)
		for tier in (2 if book else 1):
			if book: check(actor.load_pose(tier==0,tier),"Patchouli pose")
			var m: SkeletonModifier3D = actor.find_child("CastMotion",true,false)
			check(m != null and m._torso >= 0 and m._stream.size()>=3,who+" rig")
			var sk := m.get_skeleton()
			var outlined := 0
			for mesh: MeshInstance3D in sk.find_children("*","MeshInstance3D",true,false):
				if not mesh.skin: continue
				for i in mesh.mesh.get_surface_count():
					var label := mesh.mesh.surface_get_material(i).resource_name.to_lower()
					var ink := mesh.get_active_material(i).next_pass
					if ink != null: outlined += 1
					if "eye" in label or "iris" in label or "lash" in label:
						check(ink==null,who+" eye overlay")
			check(outlined>=3,who+" outlines")
			m.modification_processed.connect(_sample.bind(m))
			for fps in [30,60]:
				var dt := 1./float(fps)
				var peak := 0.
				for step in range(ceili(fps*m.PERIOD[m.role])):
					m.advance(dt,1.,Vector3.RIGHT*4. if step < fps else Vector3.ZERO,.83)
					peak = maxf(peak,m.gesture)
				check(peak>.9 and m._tips.x.is_finite(),who+" gestures at "+str(fps))
			var before: Transform3D = sk.get_bone_pose(m._torso)
			sampled.erase(m.role)
			await process_frame
			await process_frame
			var shift: float = sampled.get(m.role,0.)
			check(shift>0. and shift<=.0041,who+" bounded torso spring")
			if not book:
				check(sk.get_bone_pose(m._torso).is_equal_approx(before),who+" restores gameplay bones")
			print(who," tier ",tier," ink ",outlined," bones ",m._stream.size()," shift ",shift)
		actor.queue_free()
		await process_frame
	quit(1 if failures else 0)
