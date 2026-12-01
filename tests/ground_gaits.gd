extends SceneTree
## Exercise the exported rider's actual deform bones independently of camera and terrain.
const STEP := 1.0 / 120.0
var failed := false

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var rider: Node = load("res://rider/marisa_rider.tscn").instantiate()
	root.add_child(rider)
	for running: bool in [false, true]:
		check_support(rider, running)
	check_transition(rider)
	rider.queue_free()
	await process_frame
	quit(1 if failed else 0)

func check_support(rider: Node, running: bool) -> void:
	var speed := 3.65 if running else 1.7
	for tick in 180:
		rider.pose_ground(STEP, speed, speed, running, false, 0.0)
	var clip: Resource = rider.run_gait if running else rider.walk
	var previous_points: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var previous_pivots: Array[int] = [-1, -1]
	var distance := 0.0
	var slide := 0.0
	var penetration := 0.0
	var clearance := 0.0
	var swing_height := 0.0
	var support_samples := 0
	for tick in 240:
		distance += speed * STEP
		rider.pose_ground(STEP, speed, speed, running, false, 0.0)
		for foot in 2:
			var ankle: int = rider._legs[foot][2]
			var rest: Transform3D = rider._rest_world[ankle]
			var pose: Transform3D = rider._skeleton.get_bone_global_pose(ankle)
			var rotation := pose.basis * rest.basis.inverse()
			var heel := pose.origin + rotation * Vector3(0.0, -rest.origin.y, -0.061)
			var toe := pose.origin + rotation * Vector3(0.0, -rest.origin.y, 0.132)
			var pivot := 0 if heel.y < toe.y else 1
			var sole := heel if pivot == 0 else toe
			sole.z += distance
			penetration = minf(penetration, sole.y)
			swing_height = maxf(swing_height, sole.y)
			var phase: float = fposmod(rider._phase - clip.right_contact * foot, 1.0)
			if phase > 0.035 and phase < clip.support_fraction - 0.03:
				clearance = maxf(clearance, sole.y)
				if previous_pivots[foot] == pivot:
					slide = maxf(slide, previous_points[foot].distance_to(sole))
					support_samples += 1
				previous_pivots[foot] = pivot
				previous_points[foot] = sole
			else:
				previous_pivots[foot] = -1
	var min_lift := 0.14 if running else 0.035
	if support_samples < 40 or slide > 0.003 or clearance > 0.01 or penetration < -0.012 or swing_height < min_lift:
		failed = true
		push_error("Gait running=%s, samples=%d, slide=%.4f, clearance=%.4f, penetration=%.4f, swing=%.4f" % [running, support_samples, slide, clearance, penetration, swing_height])

func check_transition(rider: Node) -> void:
	var previous := PackedVector3Array()
	var largest_step := 0.0
	var speed := 3.65
	# Slow to a walk, accelerate back to a run, then stop across arbitrary support phases.
	for tick in 360:
		var running := tick >= 90 and tick < 210
		var target := 3.65 if running else (1.7 if tick < 90 else 0.0)
		speed = lerpf(speed, target, 1.0 - exp(-13.0 * STEP))
		rider.pose_ground(STEP, speed, target, running, false, 0.0)
		var current := PackedVector3Array()
		for side in 2:
			current.append(rider._skeleton.get_bone_global_pose(rider._arms[side][2]).origin)
			current.append(rider._skeleton.get_bone_global_pose(rider._legs[side][2]).origin)
		if not previous.is_empty():
			for i in current.size():
				largest_step = maxf(largest_step, current[i].distance_to(previous[i]))
		previous = current
	if largest_step > 0.12 or rider._gait_weight > 0.01 or rider._run_weight > 0.01:
		failed = true
		push_error("Gait transition step %.3f m, final weights %.3f / %.3f" % [largest_step, rider._gait_weight, rider._run_weight])
	if not failed:
		print("PASS planted soles, swing clearance, walk/run/stop continuity")
