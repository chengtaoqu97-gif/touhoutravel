extends Node3D
## 3D Touhou Danmaku Sight-Reading Engine.
## Projects incoming 3D bullets from all boss & wild projectile pools onto a
## diegetic Touhou Astrolabe Dodging Plane around Marisa's waist hitbox, revealing
## exact crossing positions, contracting TTC timing halos, urgent trajectory threads,
## overhead drop lines, beam cross-sections, and blind-spot threat bearings.
const SHADER := preload("res://shaders/combat/danmaku_guide.gdshader")
const Rules = preload("res://scripts/boss/ice_field.gd")
const MeilingBarrage = preload("res://scripts/boss/meiling_barrage.gd")
const AyaWind = preload("res://scripts/boss/aya_wind.gd")

const MAX_RETICLES := 128
const MAX_THREADS := 28
const MAX_BEAMS := 8
const LOOKAHEAD := 1.60
const PLANE_WORLD_RADIUS := 4.5
const MAX_RANGE_SQ := 44.0 * 44.0

var _batch: MultiMesh
var _renderer: MultiMeshInstance3D
var _mat: ShaderMaterial
var _spin := 0.0
var _vis := 0.0
var _graze_pulse := 0.0
var _plane_normal := Vector3.FORWARD
var _plane_right := Vector3.RIGHT
var _plane_up := Vector3.UP
var _has_normal := false

# Live telemetry read by DanmakuOverlay & automated tests.
var active := false
var focus_weight := 0.0
var reticle_count := 0
var thread_count := 0
var direct_threat_count := 0
var nearest_direct_ttc := INF
var blind_threats: Array[Dictionary] = []

# Reusable candidate arrays (zero per-frame heap churn for hot inner loops).
var _cand_pos := PackedVector3Array()
var _cand_bullet := PackedVector3Array()
var _cand_ttc := PackedFloat32Array()
var _cand_threat := PackedFloat32Array()
var _cand_radius := PackedFloat32Array()
var _cand_color: Array[Color] = []
var _cand_flat := PackedByteArray() # 1 = horizontal plane, 0 = boss-facing plane
var _cand_thread := PackedByteArray() # 1 = draw trajectory thread
var _cand_count := 0

const _CAPACITY := 2 + MAX_RETICLES + MAX_THREADS + MAX_BEAMS

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.render_priority = 11
	quad.material = _mat
	_batch = MultiMesh.new()
	_batch.transform_format = MultiMesh.TRANSFORM_3D
	_batch.use_colors = true
	_batch.use_custom_data = true
	_batch.mesh = quad
	_batch.instance_count = _CAPACITY
	_batch.visible_instance_count = 0
	_renderer = MultiMeshInstance3D.new()
	_renderer.name = "DanmakuGuideBatch"
	_renderer.multimesh = _batch
	_renderer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_renderer.layers = Rules.PROJECTILE_LAYER
	add_child(_renderer)

	_cand_pos.resize(MAX_RETICLES)
	_cand_bullet.resize(MAX_RETICLES)
	_cand_ttc.resize(MAX_RETICLES)
	_cand_threat.resize(MAX_RETICLES)
	_cand_radius.resize(MAX_RETICLES)
	_cand_flat.resize(MAX_RETICLES)
	_cand_thread.resize(MAX_RETICLES)
	_cand_color.resize(MAX_RETICLES)
	hide()

func pulse_graze() -> void:
	_graze_pulse = 1.0

func reset() -> void:
	active = false
	_vis = 0.0
	_graze_pulse = 0.0
	_has_normal = false
	reticle_count = 0
	thread_count = 0
	direct_threat_count = 0
	nearest_direct_ttc = INF
	blind_threats.clear()
	if _mat:
		_mat.set_shader_parameter("graze_pulse", 0.0)
	if _batch:
		_batch.visible_instance_count = 0
	hide()

## Integrates bullet position forward by `t` seconds, respecting curve (Y-axis turn) and vertical accel.
static func predict_position(pos: Vector3, vel: Vector3, turn_y: float, accel_y: float, t: float) -> Vector3:
	if absf(turn_y) <= 0.0005:
		return pos + vel * t + Vector3(0.0, 0.5 * accel_y * t * t, 0.0)
	# Midpoint integration for curved horizontal turn (accurate within ~1 cm over 1.6 s)
	var half_t := t * 0.5
	var v_mid := vel.rotated(Vector3.UP, turn_y * half_t)
	v_mid.y = vel.y + accel_y * half_t
	return pos + v_mid * t

static func ice_kind_color(kind: int, seed_val: float) -> Color:
	match kind:
		Rules.Kind.LANCE, Rules.Kind.HAIL: return Color(0.28, 0.78, 1.0)
		Rules.Kind.FLAKE: return Color(0.45, 0.90, 1.0)
		Rules.Kind.ORB:
			var k := floori(fposmod(seed_val, 1.0) * 7.0)
			return [
				Color(1.0, 0.25, 0.30), Color(1.0, 0.58, 0.16), Color(1.0, 0.88, 0.20),
				Color(0.24, 0.95, 0.42), Color(0.24, 0.86, 1.0), Color(0.32, 0.46, 1.0),
				Color(0.80, 0.34, 1.0)
			][clampi(k, 0, 6)]
		Rules.Kind.FROZEN: return Color(0.86, 0.95, 1.0)
		Rules.Kind.RED: return Color(1.0, 0.24, 0.30)
		Rules.Kind.BLUE: return Color(0.26, 0.60, 1.0)
		Rules.Kind.GREEN: return Color(0.24, 0.95, 0.50)
		Rules.Kind.GOLD: return Color(1.0, 0.84, 0.22)
		Rules.Kind.PURPLE: return Color(0.82, 0.34, 1.0)
		Rules.Kind.PEARL: return Color(0.90, 0.95, 1.0)
		Rules.Kind.INDIGO: return Color(0.42, 0.36, 1.0)
		Rules.Kind.GUIDED: return Color(0.42, 0.54, 1.0)
		_: return Color(0.75, 0.85, 1.0)

static func aya_kind_color(kind: int) -> Color:
	match kind:
		AyaWind.MAPLE: return Color(1.0, 0.34, 0.16)
		AyaWind.SLASH: return Color(0.38, 0.96, 1.0)
		AyaWind.NEEDLE: return Color(0.35, 0.88, 1.0)
		AyaWind.JADE: return Color(0.22, 0.96, 0.62)
		AyaWind.CROW: return Color(0.95, 0.62, 0.25)
		AyaWind.SUN: return Color(1.0, 0.78, 0.24)
		_: return Color(0.55, 0.92, 1.0)

static func aya_kind_radius(kind: int) -> float:
	match kind:
		AyaWind.SLASH: return 0.52
		AyaWind.NEEDLE: return 0.14
		AyaWind.CROW: return 0.32
		AyaWind.MAPLE: return 0.22
		_: return 0.26

func _push_candidate(cross: Vector3, bullet: Vector3, ttc: float, threat: float, radius: float, color: Color, flat: bool, want_thread: bool) -> void:
	var idx := -1
	if _cand_count < MAX_RETICLES:
		idx = _cand_count
		_cand_count += 1
	else:
		# Replace the lowest-threat entry if this bullet is more urgent.
		var worst_i := -1
		var worst_t := threat
		for i in MAX_RETICLES:
			if _cand_threat[i] < worst_t:
				worst_t = _cand_threat[i]
				worst_i = i
		if worst_i < 0:
			return
		idx = worst_i
	_cand_pos[idx] = cross
	_cand_bullet[idx] = bullet
	_cand_ttc[idx] = ttc
	_cand_threat[idx] = threat
	_cand_radius[idx] = radius
	_cand_color[idx] = color
	_cand_flat[idx] = 1 if flat else 0
	_cand_thread[idx] = 1 if want_thread else 0

func _evaluate_bullet(pos: Vector3, vel: Vector3, radius: float, turn_y: float, accel_y: float,
		color: Color, waist: Vector3, mounted: bool, corridor_max: float, cam: Camera3D,
		vp_size: Vector2) -> float:
	var rel := pos - waist
	var dist_sq := rel.length_squared()
	if dist_sq > MAX_RANGE_SQ:
		return 0.0
	var speed_sq := vel.length_squared()
	var hit_thresh := Rules.HIT_RADIUS + radius * 0.55 + 0.36

	# Stationary / frozen bullets (e.g. Perfect Freeze / Demarcation pause):
	# show gentle frost markers only if already inside the dodging corridor.
	if speed_sq < 0.04:
		if dist_sq <= corridor_max * corridor_max:
			var dist := sqrt(dist_sq)
			var t_score := clampf(1.0 - dist / corridor_max, 0.15, 0.65)
			var flat_mode := not mounted
			var proj := Vector3(pos.x, waist.y, pos.z) if flat_mode else (waist + _plane_right * rel.dot(_plane_right) + _plane_up * rel.dot(_plane_up))
			_push_candidate(proj, pos, 0.75, t_score, maxf(radius, 0.22), color, flat_mode, false)
			return t_score
		return 0.0

	var speed := sqrt(speed_sq)
	var v_dir := vel / speed
	var steep_vertical := absf(v_dir.y) > 0.54
	var ttc := -1.0
	var cross := pos
	var plane_pt := pos
	var miss_dist := INF
	var flat_reticle := not mounted
	var want_thread := false

	if steep_vertical:
		# Overhead falling hail or steep rising/diving shots: solve crossing with Marisa's horizontal altitude plane!
		var dy := waist.y - pos.y
		if absf(accel_y) > 0.05:
			# 0.5*a*t^2 + vy*t - dy = 0
			var disc := vel.y * vel.y + 2.0 * accel_y * dy
			if disc >= 0.0:
				var sq := sqrt(disc)
				var t1 := (-vel.y - sq) / accel_y
				var t2 := (-vel.y + sq) / accel_y
				var best_t := INF
				if t1 > 0.02 and t1 <= LOOKAHEAD: best_t = minf(best_t, t1)
				if t2 > 0.02 and t2 <= LOOKAHEAD: best_t = minf(best_t, t2)
				if best_t < INF: ttc = best_t
		elif (dy * vel.y) > 0.0:
			ttc = dy / vel.y
		if ttc >= 0.02 and ttc <= LOOKAHEAD:
			cross = predict_position(pos, vel, turn_y, accel_y, ttc)
			plane_pt = Vector3(cross.x, waist.y, cross.z)
			miss_dist = Vector2(cross.x - waist.x, cross.z - waist.z).length()
			flat_reticle = true
			want_thread = miss_dist <= (hit_thresh + 1.35)
	elif mounted:
		# 3D Aerial Flight: intersect the boss-facing dodging plane around Marisa's waist.
		var depth := rel.dot(_plane_normal)
		var closing := -vel.dot(_plane_normal)
		if depth > -0.18 and closing > 1.25:
			ttc = clampf(depth / closing, 0.0, LOOKAHEAD)
			if absf(turn_y) > 0.001 or absf(accel_y) > 0.01:
				var probe := predict_position(pos, vel, turn_y, accel_y, ttc)
				var err := (probe - waist).dot(_plane_normal)
				ttc = clampf(ttc + err / closing, 0.02, LOOKAHEAD)
			cross = predict_position(pos, vel, turn_y, accel_y, ttc)
			var off := cross - waist
			plane_pt = waist + _plane_right * off.dot(_plane_right) + _plane_up * off.dot(_plane_up)
			miss_dist = plane_pt.distance_to(waist)
			flat_reticle = false
		else:
			# Cross-fire / side / rear-approaching bullet: closest 3D approach within lookahead.
			var t_star := clampf(-rel.dot(vel) / speed_sq, 0.0, LOOKAHEAD * 0.9)
			if t_star >= 0.025:
				cross = predict_position(pos, vel, turn_y, accel_y, t_star)
				miss_dist = cross.distance_to(waist)
				ttc = t_star
				var off := cross - waist
				plane_pt = waist + _plane_right * off.dot(_plane_right) + _plane_up * off.dot(_plane_up)
				flat_reticle = false
	else:
		# Grounded Mode (Patchouli Library / walking Meiling / wild): 2D horizontal XZ waist plane!
		var vel_xz := Vector2(vel.x, vel.z)
		var vxz_sq := vel_xz.length_squared()
		if vxz_sq > 0.04:
			var rel_xz := Vector2(rel.x, rel.z)
			var t_star := clampf(-rel_xz.dot(vel_xz) / vxz_sq, 0.0, LOOKAHEAD)
			if t_star >= 0.02:
				cross = predict_position(pos, vel, turn_y, accel_y, t_star)
				var dy_clear := absf(cross.y - waist.y)
				if dy_clear <= 1.05 + radius:
					ttc = t_star
					miss_dist = Vector2(cross.x - waist.x, cross.z - waist.z).length()
					plane_pt = Vector3(cross.x, waist.y, cross.z)
					flat_reticle = true

	if ttc < 0.0 or ttc > LOOKAHEAD or miss_dist > corridor_max:
		return 0.0

	var prox := 1.0 - smoothstep(hit_thresh, corridor_max, miss_dist)
	var time_w := 1.0 - smoothstep(0.14, LOOKAHEAD, ttc)
	var threat := clampf(prox * 0.66 + time_w * 0.34, 0.0, 1.0)
	var is_direct := miss_dist <= hit_thresh
	if is_direct:
		threat = maxf(threat, 0.80 + 0.20 * time_w)
		direct_threat_count += 1
		if ttc < nearest_direct_ttc:
			nearest_direct_ttc = ttc
		if ttc <= 1.30:
			want_thread = true
	elif miss_dist <= hit_thresh + 0.45 and ttc <= 0.72 and focus_weight > 0.35:
		want_thread = true

	_push_candidate(plane_pt, pos, ttc, threat, maxf(radius, 0.16), color, flat_reticle, want_thread)

	# Blind-spot / off-screen directional threat detection for CanvasLayer overlay.
	if cam != null and miss_dist <= 2.65 and ttc <= 1.35 and blind_threats.size() < 12:
		var behind := cam.is_position_behind(pos)
		var offscreen := behind
		if not behind and vp_size.x > 1.0 and vp_size.y > 1.0:
			var screen := cam.unproject_position(pos)
			offscreen = screen.x < vp_size.x * 0.08 or screen.x > vp_size.x * 0.92 or screen.y < vp_size.y * 0.08 or screen.y > vp_size.y * 0.92
		if offscreen:
			var local_cam := cam.global_basis.inverse() * (pos - waist)
			var dir2 := Vector2(local_cam.x, -local_cam.y)
			if dir2.length_squared() < 0.001:
				dir2 = Vector2(0.0, 1.0)
			else:
				dir2 = dir2.normalized()
			blind_threats.append({
				"dir": dir2,
				"urgency": clampf(threat * (1.25 if is_direct else 0.85), 0.2, 1.0),
				"color": Color(1.0, 0.28, 0.34) if is_direct else color,
				"direct": is_direct,
			})
	return threat

func update_guide(camera: Camera3D, waist: Vector3, threat_origin: Vector3, mounted: bool,
		focus: float, battle_active: bool, dt: float, sources: Array, beams: Array = [],
		always_show_plane:= true) -> void:
	active = battle_active
	focus_weight = clampf(focus, 0.0, 1.0)
	_vis = move_toward(_vis, 1.0 if battle_active else 0.0, dt * (7.5 if battle_active else 5.0))

	# Publish shared global shader uniforms for ALL bullet shaders (Cirno, Rumia, Meiling, Aya, Patchouli, Wild).
	var desired_axis := threat_origin - waist
	if desired_axis.length_squared() < 0.04:
		desired_axis = -camera.global_basis.z if camera != null else Vector3.FORWARD
	else:
		desired_axis = desired_axis.normalized()
	if not _has_normal or dt <= 0.0:
		_plane_normal = desired_axis
		_has_normal = true
	else:
		_plane_normal = _plane_normal.slerp(desired_axis, 1.0 - exp(-dt * 11.0)).normalized()
	_plane_right = _plane_normal.cross(Vector3.UP)
	if _plane_right.length_squared() < 0.001:
		_plane_right = Vector3.RIGHT
	else:
		_plane_right = _plane_right.normalized()
	_plane_up = _plane_right.cross(_plane_normal).normalized()

	RenderingServer.global_shader_parameter_set("genso_player_core", waist)
	RenderingServer.global_shader_parameter_set("genso_battle_axis", _plane_normal)
	RenderingServer.global_shader_parameter_set("genso_focus_weight", focus_weight if battle_active else 0.0)

	blind_threats.clear()
	direct_threat_count = 0
	nearest_direct_ttc = INF
	_cand_count = 0
	reticle_count = 0
	thread_count = 0

	if _vis <= 0.002:
		if _batch: _batch.visible_instance_count = 0
		hide()
		return

	show()
	_spin += dt * (1.25 if focus_weight > 0.3 else 0.72)
	_graze_pulse = move_toward(_graze_pulse, 0.0, dt * 2.8)
	if _mat:
		_mat.set_shader_parameter("graze_pulse", _graze_pulse)

	var vp_size := camera.get_viewport().get_visible_rect().size if (camera != null and camera.get_viewport() != null) else Vector2(1280.0, 720.0)
	var corridor_max := lerpf(4.3, 5.5, focus_weight)

	# Evaluate bullets from all active pools (zero dynamic allocations per bullet).
	for src in sources:
		if src == null or not is_instance_valid(src): continue
		if src is Rules:
			var batch = src.enemy
			if batch == null: continue
			for i in batch.count:
				var kind := int(batch.kinds[i])
				var r := Rules.radius_of(kind)
				var col := ice_kind_color(kind, batch.seeds[i])
				var vel: Vector3 = Vector3.ZERO if src.boundary_frozen else batch.velocities[i]
				var turn_y: float = 0.0 if src.boundary_frozen else batch.ground[i]
				var t := _evaluate_bullet(batch.positions[i], vel, r, turn_y, 0.0, col, waist, mounted, corridor_max, camera, vp_size)
				if i < src.threat_weights.size():
					src.threat_weights[i] = t
		elif src is MeilingBarrage:
			for i in src.count:
				var kind := int(src.kinds[i])
				var r: float = MeilingBarrage.RADII[kind]
				var col: Color = MeilingBarrage.COLORS[src.colors[i]]
				_evaluate_bullet(src.positions[i], src.velocities[i], r, src.turns[i], src.lifts[i], col, waist, mounted, corridor_max, camera, vp_size)
		elif src is AyaWind:
			for i in src.count:
				var kind := int(src.kinds[i])
				var r := aya_kind_radius(kind)
				var col := aya_kind_color(kind)
				_evaluate_bullet(src.positions[i], src.speeds[i], r, 0.0, 0.0, col, waist, mounted, corridor_max, camera, vp_size)
		elif src.has_method("init_pool") and src.get("shots") != null:
			# Patchouli OrbPool
			var n: int = src.count
			var list: Array = src.shots
			for i in n:
				var s = list[i]
				_evaluate_bullet(s.p, s.v, s.radius, s.turn, -s.gravity, s.tint, waist, mounted, corridor_max, camera, vp_size)


	if not always_show_plane and _cand_count == 0 and beams.is_empty():
		if _batch: _batch.visible_instance_count = 0
		hide()
		return

	# Build MultiMesh instance buffer.
	var idx := 0
	var bounds := AABB(waist, Vector3.ZERO)
	var plane_basis := Basis(_plane_right, _plane_up, _plane_normal)
	var flat_basis := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)

	# 1. Primary Astrolabe Dodging Plane around Marisa's waist.
	var primary_alpha := _vis * lerpf(0.38, 0.86, focus_weight)
	if direct_threat_count > 0:
		primary_alpha = minf(0.95, primary_alpha + 0.14)
	var primary_basis := plane_basis if mounted else flat_basis
	_batch.set_instance_transform(idx, Transform3D(primary_basis.scaled_local(Vector3(PLANE_WORLD_RADIUS, PLANE_WORLD_RADIUS, 1.0)), waist))
	_batch.set_instance_color(idx, Color(0.62, 0.90, 1.0))
	_batch.set_instance_custom_data(idx, Color(0.0, _spin, focus_weight, primary_alpha))
	idx += 1

	# 2. Subtle orthogonal reference horizon ring when flying in 3D (so you sense altitude + horizontal plane together).
	if mounted:
		var ortho_alpha := _vis * lerpf(0.14, 0.34, focus_weight)
		_batch.set_instance_transform(idx, Transform3D(flat_basis.scaled_local(Vector3(PLANE_WORLD_RADIUS * 0.82, PLANE_WORLD_RADIUS * 0.82, 1.0)), waist))
		_batch.set_instance_color(idx, Color(0.98, 0.86, 0.58))
		_batch.set_instance_custom_data(idx, Color(0.0, -_spin * 0.6, focus_weight * 0.5, ortho_alpha))
		idx += 1

	# 3. Bullet Interception Reticles on the Dodging Plane.
	var base_reticle_alpha := _vis * lerpf(0.76, 1.0, focus_weight)
	for i in _cand_count:
		if idx >= _CAPACITY: break
		var pt := _cand_pos[i]
		var ttc_norm := clampf(_cand_ttc[i] / LOOKAHEAD, 0.0, 1.0)
		var threat := _cand_threat[i]
		var b_basis := flat_basis if _cand_flat[i] == 1 else plane_basis
		# Target ring is at UV r = 0.38; scale quad so target ring radius matches (bullet_core + HIT_RADIUS).
		var impact_r := maxf(0.28, _cand_radius[i] * 0.65 + Rules.HIT_RADIUS)
		var quad_scale := impact_r / 0.38
		var a := base_reticle_alpha * clampf(0.32 + threat * 0.68, 0.0, 1.0)
		_batch.set_instance_transform(idx, Transform3D(b_basis.scaled_local(Vector3(quad_scale, quad_scale, 1.0)), pt))
		_batch.set_instance_color(idx, _cand_color[i])
		_batch.set_instance_custom_data(idx, Color(1.0, ttc_norm, threat, a))
		bounds = bounds.expand(pt)
		idx += 1
		reticle_count += 1

	# 4. Luminous Trajectory Laser-Threads for urgent direct-hit & steep overhead bullets.
	var cam_pos := camera.global_position if camera != null else (waist - _plane_normal * 5.0)
	var threads_written := 0
	for i in _cand_count:
		if threads_written >= MAX_THREADS or idx >= _CAPACITY: break
		if _cand_thread[i] == 0: continue
		var a_pt := _cand_bullet[i]
		var b_pt := _cand_pos[i]
		var seg := b_pt - a_pt
		var seg_len := seg.length()
		if seg_len < 0.45: continue
		var axis_y := seg / seg_len
		var to_cam := cam_pos - (a_pt + b_pt) * 0.5
		var axis_x := axis_y.cross(to_cam)
		if axis_x.length_squared() < 0.0001:
			axis_x = axis_y.cross(Vector3.UP if absf(axis_y.y) < 0.95 else Vector3.RIGHT)
		axis_x = axis_x.normalized()
		var axis_z := axis_x.cross(axis_y).normalized()
		var threat := _cand_threat[i]
		var width := lerpf(0.055, 0.115, threat) * (1.15 if focus_weight > 0.3 else 1.0)
		var t_basis := Basis(axis_x * width, axis_y * (seg_len * 0.5), axis_z)
		var thread_alpha := _vis * lerpf(0.55, 0.92, focus_weight) * clampf(0.45 + threat * 0.55, 0.0, 1.0)
		_batch.set_instance_transform(idx, Transform3D(t_basis, (a_pt + b_pt) * 0.5))
		_batch.set_instance_color(idx, _cand_color[i])
		_batch.set_instance_custom_data(idx, Color(2.0, clampf(_cand_ttc[i] / LOOKAHEAD, 0.0, 1.0), threat, thread_alpha))
		bounds = bounds.expand(a_pt)
		bounds = bounds.expand(b_pt)
		idx += 1
		threads_written += 1
		thread_count += 1

	# 5. Beam / Ray Cross-Section Warnings (Cirno Freeze Ray, Rumia Moonlight Rays).
	var beams_written := 0
	for beam in beams:
		if beams_written >= MAX_BEAMS or idx >= _CAPACITY: break
		var origin: Vector3 = beam.origin
		var dir: Vector3 = beam.dir.normalized()
		var length: float = float(beam.length)
		var radius: float = float(beam.radius)
		var hot: bool = bool(beam.hot)
		var col: Color = beam.color
		var proj_t := clampf((waist - origin).dot(dir), 0.0, length)
		var nearest := origin + dir * proj_t
		if nearest.distance_to(waist) > 9.0: continue
		var b_basis := plane_basis if mounted else flat_basis
		var r_vis := maxf(0.45, radius + Rules.HIT_RADIUS)
		_batch.set_instance_transform(idx, Transform3D(b_basis.scaled_local(Vector3(r_vis, r_vis, 1.0)), nearest))
		_batch.set_instance_color(idx, col)
		_batch.set_instance_custom_data(idx, Color(3.0, 1.0 if hot else 0.35, 1.0, _vis * (0.90 if hot else 0.62)))
		bounds = bounds.expand(nearest)
		idx += 1
		beams_written += 1

	_batch.custom_aabb = bounds.grow(PLANE_WORLD_RADIUS + 2.0)
	_batch.visible_instance_count = idx
