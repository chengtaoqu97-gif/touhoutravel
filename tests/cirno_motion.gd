extends SceneTree
## Sample real skinned bones across six seconds of flight and the freeze cast.
const Pose = preload("res://scripts/boss/cirno_pose.gd")
const Patterns = preload("res://scripts/boss/ice_patterns.gd")
const Field = preload("res://scripts/boss/ice_field.gd")
var errors := 0
var actor := Pose.new()
var pattern := Patterns.new()
var field := Field.new()

func _initialize() -> void:call_deferred("run")

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:errors+=1

func point(bone: String) -> Vector3:
	return actor.rig.to_global(actor.rig.get_bone_global_pose(actor.rig.find_bone(bone)).origin)

func run() -> void:
	root.add_child(field)
	root.add_child(actor)
	pattern.field=field
	pattern.reset()
	var ground := Vector3(0,0,18)
	var last_v := Vector3.ZERO
	var last_wrist := point("左手首")
	var largest_step := 0.
	var max_bank := 0.
	var min_bank := 0.
	var wrists := AABB()
	var ankles := AABB()
	var peak_brake := 0.
	var wing_up := -1.
	var wing_down := 1.
	for i in 360:
		var t := float(i)/60.
		var v := Vector3(8.*sin(t*1.6),2.6*sin(2.*t),2.7*cos(t))
		actor.animate(1./60.,v,(v-last_v)*60.,ground,0,0.,pattern)
		last_v=v
		var wrist := point("左手首")
		var ankle := point("右足首D")
		var high := actor.wings[0].basis.y.normalized().y
		if i==12:
			wrists=AABB(wrist,Vector3.ZERO)
			ankles=AABB(ankle,Vector3.ZERO)
		if i>=12:
			wrists=wrists.expand(wrist)
			ankles=ankles.expand(ankle)
			largest_step=maxf(largest_step,wrist.distance_to(last_wrist))
			max_bank=maxf(max_bank,actor.tilt.y)
			min_bank=minf(min_bank,actor.tilt.y)
			peak_brake=maxf(peak_brake,actor.braking)
			wing_up=maxf(wing_up,high)
			wing_down=minf(wing_down,high)
		last_wrist=wrist
	check(max_bank-min_bank>.49 and peak_brake>.45,"bank changes sides and braking opens the glide")
	check(wrists.size.length()>.28 and ankles.size.length()>.40 and wing_up-wing_down>.25,"hands, weighted leg bones, and wing blades move during flight")
	check(largest_step<.10,"flight wrists stay continuous at 60 Hz")
	var base_smile := actor.skin.get_blend_shape_value(actor.smile_shape)
	for phase in [2,4,6]:
		actor.reset_motion()
		pattern.reset()
		var greatest_step := 0.
		var measured := false
		var focus := 0.
		var mouth := 0.
		var drawn := Vector3.ZERO
		var forward := 0.
		var secondary := 0.
		var other_drawn := Vector3.ZERO
		var contact_time := 1.8 if phase==4 else .24
		var source := Vector3(0,4,0)
		for i in 190:
			var elapsed := float(i+1)/60.
			var prep := maxf(0.,.70-elapsed)
			if prep<=0.:pattern.advance(1./60.,phase,source,ground)
			actor.animate(1./60.,Vector3.ZERO,Vector3.ZERO,ground,phase,prep,pattern)
			var age := elapsed-.70-contact_time
			var wrist := point("左手首")
			if i>4:greatest_step=maxf(greatest_step,wrist.distance_to(last_wrist))
			if age>-.19 and age<-.16:
				drawn=wrist
				other_drawn=point("右手首")
				focus=actor.skin.get_blend_shape_value(actor.brow_shape)
				measured=true
			if age>=.05 and age<=.17:
				forward=maxf(forward,wrist.z-drawn.z)
				secondary=maxf(secondary,point("右手首").z-other_drawn.z)
				mouth=maxf(mouth,actor.skin.get_blend_shape_value(actor.open_shape))
			last_wrist=wrist
		check(measured and forward>.30 and secondary>.22,"spell %s has a measured two-hand forward sweep"%phase)
		check(focus>.35 and mouth>.45 and base_smile>.30,"spell %s changes brows and mouth from flight smile"%phase)
		check(greatest_step<.15,"spell %s has continuous anticipation and recovery"%phase)
	field.free()
	actor.free()
	print("Motion failures ",errors)
	quit(1 if errors else 0)
