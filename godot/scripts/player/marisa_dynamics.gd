extends RefCounted
## Secondary motion in the imported rig's +Z-forward frame. Read the solved
## pose once. Only deform children move, never a foot, hand or camera target.

# Exact solution for one damped step with a constant target. No frame-rate
# dependent iteration count or accumulating Euler error on mobile.
class Spring:
	var x := Vector3.ZERO
	var velocity := Vector3.ZERO

	func step(goal: Vector3, dt: float, omega: float, damping: float) -> Vector3:
		if dt <= 0. or dt > .12:
			x = goal
			velocity = Vector3.ZERO
			return x
		var decay := omega * damping
		var freq := omega * sqrt(1. - damping*damping)
		var envelope := exp(-decay*dt)
		var s := envelope * sin(freq*dt) / freq
		var c := envelope * cos(freq*dt)
		var distance := x - goal
		x = goal + distance * (c + decay*s) + velocity*s
		velocity = velocity * (c - decay*s) - distance * (omega*omega*s)
		return x

# Local anchor acceleration distinguishes the planted leg from the swinging
# one. Importantly, a teleport never becomes a very large world-space impulse.
class Anchor:
	var spring := Spring.new()
	var last := Vector3.ZERO
	var speed := Vector3.ZERO

	func follow(at: Vector3, load: Vector3, dt: float, omega: float, limit: float) -> Vector3:
		var travel := at - last
		last = at
		if dt < .001 or dt > .12 or travel.length_squared() > .09:
			speed = Vector3.ZERO
			return spring.step(Vector3.ZERO, 0., omega, .66)
		var next := travel / dt
		var reaction := (speed - next) / (dt * omega*omega)
		speed = next
		return spring.step((reaction * .30 + load).limit_length(limit), dt, omega, .66).limit_length(limit)

var _soft: Array[PackedInt32Array] = []
var _arms: Array[Anchor] = [Anchor.new(), Anchor.new()]
var _legs: Array[Anchor] = [Anchor.new(), Anchor.new()]
var _torso := Anchor.new()
var _upper := Spring.new()
var _lower := Spring.new()
var _edge := Spring.new()
var _tails := Spring.new()
var _rows: Array[PackedInt32Array] = []
var _locks: Array[PackedInt32Array] = []
var _sashes: Array[PackedInt32Array] = []
var _ties: Array[PackedInt32Array] = []
var _star := PackedInt32Array()
var _braid_start := 3
var _seam_indices: Array[int] = [0, 11]
var _hem_level := 5
var _axes: Array[Basis] = []
var _around := PackedVector2Array()
var _previous := Vector3.ZERO

func bind(rig: Skeleton3D) -> void:
	_axes.clear()
	_soft.clear()
	_rows.clear()
	_locks.clear()
	_sashes.clear()
	_ties.clear()
	_star.clear()
	_around.clear()
	for i in rig.get_bone_count():
		_axes.append(rig.get_bone_global_rest(i).basis.orthonormalized().transposed())
	for side: String in [".L", ".R"]:
		var ids := PackedInt32Array()
		for prefix: String in ["SoftArm","SoftCalf","Sleeve","Cuff","Waist","Bowknot","Ribbon","DEF-breast.01"]:
			ids.append(rig.find_bone(prefix + side))
		_soft.append(ids)
	if rig.find_bone("Swing_Skirt_00_1") >= 0:
		_seam_indices = [0, 6]
		_hem_level = 2
		for i in 12:
			_rows.append(_swing_chain(rig, "Swing_Skirt_%02d" % i, 3))
			var angle := TAU * i / 12.
			_around.append(Vector2(sin(angle), cos(angle)))
		_locks.append(_swing_chain(rig, "Swing_Back_C", 4))
		_locks.append(_swing_chain(rig, "Swing_Back_L", 4))
		_locks.append(_swing_chain(rig, "Swing_Back_R", 4))
		_locks.append(_swing_chain(rig, "Swing_Side_L", 4))
		_locks.append(_swing_chain(rig, "Swing_Side_R", 4))
		_braid_start = _locks.size()
		_locks.append(_swing_chain(rig, "Swing_Braid", 4))
		_locks.append(_swing_chain(rig, "Swing_Forelock", 3))
		_sashes.append(_swing_chain(rig, "Swing_Sash_L", 3))
		_sashes.append(_swing_chain(rig, "Swing_Sash_R", 3))
		_ties.append(_swing_chain(rig, "Swing_Tie_L", 2))
		_ties.append(_swing_chain(rig, "Swing_Tie_R", 2))
		_star = _swing_chain(rig, "Swing_Star", 2)
	else:
		_seam_indices = [0, 11]
		_hem_level = 5
		_braid_start = 3
		# Include the front and back centre seams between the two fans.
		for i in 22:
			var panel := mini(i, 22-i)
			var side := "L" if i <= 10 else "R"
			if i == 0: side = "Fr"
			if i == 11: side = "Bk"
			_rows.append(_chain(rig, "Skirt%02d" % (panel % 11), "." + side, 8))
			var angle := TAU*i/22.
			_around.append(Vector2(sin(angle), cos(angle)))
		_locks.append(_chain(rig, "Hair08", "", 5))
		_locks.append(_chain(rig, "Hair09", ".L", 5))
		_locks.append(_chain(rig, "Hair09", ".R", 5))
		_locks.append(_chain(rig, "Hair07", ".L", 9))
		_locks.append(_chain(rig, "Hair07", ".R", 2))

func _swing_chain(rig: Skeleton3D, prefix: String, count: int) -> PackedInt32Array:
	var ids := PackedInt32Array()
	for i in range(1, count + 1):
		ids.append(rig.find_bone("%s_%d" % [prefix, i]))
	return ids

func _chain(rig: Skeleton3D, root: String, side: String, count: int) -> PackedInt32Array:
	var ids := PackedInt32Array([rig.find_bone(root + side)])
	for i in range(1, count):
		ids.append(rig.find_bone(root + (".%03d" % i) + side))
	return ids

func _bend(a: Node3D, id: int, angle: Vector3) -> void:
	if id < 0: return
	var local: Transform3D = a._pose.get(id, a._rest[id])
	local.basis *= Basis.from_euler(_axes[id] * angle)
	a._pose[id] = local

func _offset(a: Node3D, id: int, frame: Basis, displacement: Vector3) -> void:
	if id < 0: return
	var local: Transform3D = a._rest[id]
	local.origin += frame.transposed() * displacement
	a._pose[id] = local

func apply(a: Node3D, dt: float) -> void:
	var travel := _previous - a.global_position
	_previous = a.global_position
	var phase: float = a._flutter_phase
	var push: Vector3 = a._secondary
	var power: float = clampf(push.x + .48*a._boost, 0., 1.65)
	var gust := .066 * sin(phase*.25) + .034 * sin(phase*.625)
	var flow := Vector3(.57 * push.y + gust, push.z, power*(1. + gust))
	# Use the actual local airstream on strafes, descents and reversals.
	# Reject discontinuities such as a mount snap or teleport.
	if a._mounted and dt > .001 and travel.length_squared() < 14400.*dt*dt:
		var relative: Vector3 = a._skeleton.global_basis.transposed() * travel / dt
		var direction := relative.normalized()
		var speed := smoothstep(1.,12.,relative.length())
		flow += Vector3(direction.x, direction.y, -direction.z-1.) * speed * power * .72
	# Increasing phase delay from the belt to the hem and ribbon tips.
	var hip := _upper.step(flow, dt, 24., .79)
	var mid := _lower.step(hip, dt, 19., .70)
	var hem := _edge.step(mid, dt, 15., .63)
	var tail := _tails.step(flow, dt, 12., .61)
	_body(a, dt, hip, tail, phase)
	_skirt(a, hip, mid, hem, phase)
	_hair(a, hip, tail, phase)
	_accessories(a, hip, tail, phase)

func _body(a: Node3D, dt: float, flow: Vector3, tail: Vector3, phase: float) -> void:
	var spine: Transform3D = a._bone_world(a._body_bones[2])
	var waist: Transform3D = a._bone_world(a._body_bones[1])
	var load := Vector3(flow.x, -.72*flow.y, tail.z-flow.z) * .003
	var settle := _torso.follow(spine.origin, load, dt, 32., .0045)
	for i in 2:
		var ids := _soft[i]
		var side := 1. if i == 0 else -1.
		var upper: Transform3D = a._bone_world(a._arms[i][0])
		var shin: Transform3D = a._bone_world(a._legs[i][1])
		var arm := _arms[i].follow(upper * (Vector3.UP*.105), load, dt, 35., .0037)
		var calf := _legs[i].follow(shin * (Vector3.UP*.145), load*.56, dt, 39., .003)
		_offset(a, ids[0], upper.basis, arm)
		_offset(a, ids[1], shin.basis, calf)
		_offset(a, ids[4], waist.basis, settle * .57)
		# The fitted vest and its buttons share both existing torso anchors.
		var id: int = a._chest_bones[i]
		if id >= 0:
			var fitted: Transform3D = a._pose[id]
			fitted.origin += settle * .78
			a._pose[id] = fitted
			_offset(a, ids[7], fitted.basis, settle * .22)
		# Sleeve roots stay pinned at the shoulders. The cuff has more ease.
		var ripple := sin(phase - .83*side) * (.008 + .028*flow.z)
		var lift := Vector3(-.072*flow.z + ripple, 0., .054*flow.x + side*.026*flow.z)
		_bend(a, ids[2], lift + Vector3(arm.z,0.,-arm.x)*8.)
		_bend(a, ids[3], lift*.66 + Vector3(.056*(flow.z-tail.z),0.,ripple*side))
		_bend(a, ids[5], Vector3(.15*flow.z + ripple, -.10*flow.x, .12*flow.x + side*.064*flow.z))
		_bend(a, ids[6], Vector3(.22*tail.z - .085*tail.y, .043*side*tail.z, .2*tail.x - ripple))

func _accessories(a: Node3D, root: Vector3, ends: Vector3, phase: float) -> void:
	for s_idx in _sashes.size():
		var side := 1. if s_idx == 0 else -1.
		var chain := _sashes[s_idx]
		for j in chain.size():
			var t := float(j + 1) / float(chain.size())
			var f := root.lerp(ends, t)
			var wave := sin(phase * 1.1 - 2.2 * t + side * .8) * (.016 + .055 * f.z) * t
			_bend(a, chain[j], Vector3(.20 * f.z - .07 * f.y + wave, .04 * side * f.z, .16 * f.x + side * .045 * f.z + wave * .6))
	for t_idx in _ties.size():
		var side := 1. if t_idx == 0 else -1.
		var chain := _ties[t_idx]
		for j in chain.size():
			var t := float(j + 1) / float(chain.size())
			var f := root.lerp(ends, t)
			var flutter := sin(phase * 1.25 - 1.9 * t + side) * (.012 + .032 * f.z) * t
			_bend(a, chain[j], Vector3(-.045 * f.z + flutter, 0., .085 * f.x + side * .028 * f.z + flutter * .5))
	for j in _star.size():
		var t := float(j + 1) / float(maxi(1, _star.size()))
		var f := root.lerp(ends, t)
		var swing := sin(phase * 1.35 - 1.6 * t) * (.025 + .07 * f.z) * t
		_bend(a, _star[j], Vector3(.26 * f.z + swing, 0., .24 * f.x + swing * .7))

func _hair(a: Node3D, root: Vector3, ends: Vector3, phase: float) -> void:
	for k in _locks.size():
		var chain := _locks[k]
		var braid := k >= _braid_start
		for j in chain.size():
			var t := float(j+1)/chain.size()
			var f := root.lerp(ends,t)
			var flick := sin(phase - 2.8*t + k*.69) * (.009+.024*f.z) * t
			# The short front braid rests outside the collar. The back
			# locks catch wind from below and can lift further.
			var bend := (.088 if not braid else -.012)*f.z + flick
			var cross := f.x*.107 + flick
			if braid:
				bend += .017*f.y
				cross = (.016*f.z + .052*f.x + .53*flick) * t
			_bend(a, chain[j], Vector3(bend,0.,cross))

# Interpolate the *rotation from rest* as the neighbouring roots have
# different local axes. A pinned centre would cut a deep V into the apron.
func _seam(a: Node3D, i: int, level: int) -> void:
	var n := _rows.size()
	if n < 3 or level >= _rows[i].size(): return
	var id := _rows[i][level]
	var left := _rows[(i + 1) % n][level]
	var right := _rows[(i + n - 1) % n][level]
	if mini(id, mini(left,right)) < 0: return
	var l: Transform3D = a._pose.get(left, a._rest[left])
	var r: Transform3D = a._pose.get(right, a._rest[right])
	var dl: Basis = (l.basis * a._rest[left].basis.inverse()).orthonormalized()
	var dr: Basis = (r.basis * a._rest[right].basis.inverse()).orthonormalized()
	var center: Transform3D = a._rest[id]
	center.basis = dl.slerp(dr, .5) * center.basis
	a._pose[id] = center

func _skirt(a: Node3D, hip: Vector3, mid: Vector3, hem: Vector3, phase: float) -> void:
	var n := _rows.size()
	if n == 0: return
	for i in _seam_indices:
		_seam(a, i, 0)
		_seam(a, i, _hem_level)
	for i in n:
		var row := _rows[i]
		var segs := row.size()
		var normal := _around[i]
		# Only the leeward panels billow fully. Keep the apron clear of
		# the knees and damp its motion over the joined legs in side saddle.
		var rear := (1.-normal.y)*.5
		var ease: float = (1.-.62*a.side_weight) * (.42+.58*rear)
		var wave := phase + normal.x*2.4 + normal.y*1.35
		var fold := cos(TAU*5.*i/float(n) + phase*.375)
		var denom := float(maxi(1, segs - 1))
		for j in range(1, segs):
			var t := float(j) / denom
			var f := hip.lerp(mid,t*2.) if t < .5 else mid.lerp(hem,t*2.-1.)
			var ripple := sin(wave - 3.5*t) * (.007+.037*f.z) * t
			var flare := (.018*f.z + .023*f.y + .012*fold*f.z + ripple) * (.26+t)
			var pitch := .033*f.z*rear + .022*(mid.z-hip.z) - normal.y*flare
			var sway := .086*f.x + normal.x*flare
			# On the broom the back panels leave the tilted waist, curve
			# around the seat, then fall under their own weight.
			var drape := 0.
			if a._mounted and t < .55:
				drape = -(1.-a.side_weight) * smoothstep(.40,.94,rear) * (.213-.049*minf(1.,f.z))
			_bend(a,row[j],Vector3(pitch*ease + drape, .008*f.x*t, sway*ease))
