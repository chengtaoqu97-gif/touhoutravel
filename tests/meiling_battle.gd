extends SceneTree
## Godot 4.6.3 --headless --path godot --script ../tests/meiling_battle.gd
## Deterministic combat contract & mobile pressure test. No world assets required.
const Battle = preload("res://scripts/boss/meiling_battle.gd")
const Barrage = preload("res://scripts/boss/meiling_barrage.gd")

class Marker extends Node3D:
	var latest := ""
	var seen: Dictionary = {}
	func anchor(_mode: String) -> Vector3: return global_position+Vector3.UP*1.23
	func step(_dt: float, mode: String, t: float, _velocity: Vector3) -> void:
		assert(t>=0. and t<=1.)
		latest = mode
		seen[mode] = true

class Harness extends Node3D:
	const MODEL_CLEARANCE := 1.2
	var actor := Marker.new()
	var cam := Camera3D.new()
	var fight := Battle.new()
	var home := Vector3(4.15,22.,-32.6)
	var arena_center := Vector3(0.,22.,0.)
	var stage: Node = self
	var pilot: Node = self
	var api: Node = self
	var combat: Node = self
	var pool: Node = self
	var pack: Node = self
	var encounter: Node = self
	var field: Node = self
	var friendly: Node = self
	var count := 0
	var quest_flags: Dictionary = {}
	var mounted := false
	var mobile := true
	var low := false
	var velocity := Vector3.ZERO
	var hp := 3
	var power := 0.
	var resets := 0
	var wins := 0
	var deaths := 0
	var cancelled := 0
	var breaks := 0
	var shield := false
	var spells: Array[String] = []
	var rematch := false
	func _ready() -> void:
		add_child(actor)
		actor.top_level = true
		add_child(fight)
		add_child(cam)
		cam.position = Vector3(0.,4.,-5.)
		position = home
		actor.global_position = home
		fight.bind(self)
	func core() -> Vector3: return position+Vector3.UP*.9
	func _height(_x: float, _z: float) -> float: return arena_center.y
	func _camera_floor(_at: Vector3) -> float: return arena_center.y
	func _set_tour(_enabled: bool) -> void: pass
	func current_boss() -> Node: return fight
	func _sound(_cue: String) -> void: pass
	func publish() -> void: pass
	func publish_bounds() -> void: pass
	func cancel() -> void: pass
	func clear() -> void: pass
	func burst(_at: Vector3,_good: bool,_big := false) -> void: pass
	func message(_text: String) -> void: pass
	func spellCutin(_key: String, label: String) -> void: spells.append(label)
	func spell_break(_at: Vector3, shots: Node, _final: bool) -> void:
		assert(shots.enemy.positions.size()>=shots.enemy.count)
		breaks += 1
	func graze_gain() -> float: return 4.
	func add_power(n: float) -> void: power = minf(200.,power+n)
	func take_hit(shots: Node, _use_shield: bool) -> bool:
		hp -= 1
		shots.request_cancel(core(),11.)
		return hp>0
	func shield_absorb(_shots: Node) -> bool:
		var taken := shield
		shield = false
		return taken
	func battle_reset() -> void:
		resets += 1
		actor.global_position = home
	func battle_won(repeated: bool) -> void:
		wins += 1
		rematch = repeated
	func respawn_at_last_circle(_reason: String) -> void: deaths += 1
	func cancel_points(spots: PackedVector3Array) -> void: cancelled += spots.size()

var failures := 0
func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL ",label)

func _initialize() -> void: run.call_deferred()

func gap_count(angles: Array[float], clearance: float) -> int:
	angles.sort()
	var gaps := 0
	for i in angles.size():
		if fposmod(angles[(i+1)%angles.size()]-angles[i],TAU)>clearance:
			gaps += 1
	return gaps

func check_spell_corridors() -> void:
	var w := Harness.new()
	root.add_child(w)
	var f := w.fight
	var field := f.field
	f.begin()
	f.actor.global_position = w.arena_center
	f._focus = f.core()+Vector3.BACK*20.
	f.cycle = 0
	var angles: Array[float] = []
	var aim := Vector3.BACK
	var side := f._right(aim)
	var up := side.cross(aim)
	for layer in 4:
		f._flower(layer)
	for i in field.count:
		var v := field.velocities[i]
		angles.append(atan2(v.dot(up),v.dot(side)))
	check(field.count==224 and gap_count(angles,.24)==7,"four lotus shells keep seven seams")
	field.clear_enemy()
	f._rain(0)
	var high: Array[float] = []
	var low: Array[float] = []
	for i in field.count:
		var v := field.velocities[i]
		if field.turns[i] > 0.:
			high.append(atan2(v.z,v.x))
			check(v.normalized().y>.25,"high typhoon crown")
		else:
			low.append(atan2(v.z,v.x))
			check(v.normalized().y<0.,"low typhoon wake")
	check(high.size()==12 and low.size()==12 and gap_count(high,.90)==2 and gap_count(low,.90)==2,
		"counterturning typhoon keeps opposite open sectors")
	field.clear_enemy()
	var turn_counts := [0,0]
	for beat in 18:
		f._spiral(beat)
		for i in field.count:
			var dot := field.velocities[i].normalized().dot(aim)
			check(dot<.85,"ordinary spiral leaves a corridor around the locked aim")
			turn_counts[0 if field.turns[i]>0. else 1] += 1
		field.clear_enemy()
	check(turn_counts==[126,126],"both counterwinding ribbons fire every beat")
	f._end()
	w.free()

func check_3d_shots() -> void:
	var w := Harness.new()
	root.add_child(w)
	var f := w.fight
	f.begin()
	var field := f.field
	var m: ArrayMesh = field.shots.mesh
	var arrays := m.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	check(verts.size()==32 and normals.size()==32 and indices.size()==180,
		"single 32-vertex 60-triangle shot template")
	var shape := m.get_aabb().size
	check(shape.x>1. and shape.y>1. and shape.z>1.,"template extends in three dimensions")
	var edges := {}
	for i in range(0,indices.size(),3):
		var a := verts[indices[i]]
		var b := verts[indices[i+1]]
		var c := verts[indices[i+2]]
		check((b-a).cross(c-a).dot(a+b+c)<-.001,"closed surface winds outward")
		for j in 3:
			var start := indices[i+j]
			var finish := indices[i+(j+1)%3]
			var key := Vector2i(mini(start,finish),maxi(start,finish))
			edges[key] = edges.get(key,0)+1
	for n in edges.values():
		check(n==2,"watertight shell edge")
	var lead := Vector3(3.,5.,7.).normalized()
	for k in Barrage.Kind.size():
		field.fire(w.core()+Vector3(9.+k,0.,1.),lead*16.,k,k)
	field.draw_shots()
	check(field.get_child_count()==3 and field.shots.visible_instance_count==Barrage.Kind.size(),
		"all body forms render through one MultiMesh")
	check(Barrage.shot_basis(Barrage.Kind.NEEDLE,lead*16.).z.dot(lead)>.999,
		"needle's world-space axis follows collision axis")
	for k in Barrage.Kind.size():
		var params := Barrage.shot_style(k,0.,k)
		check(is_equal_approx(params.r,Barrage.RADII[k]) and is_equal_approx(params.g,k)
			and is_equal_approx(params.b,Barrage.NEEDLE_HALF),"radius and form from shot data")
	f._end()
	w.free()

func check_melee() -> void:
	var w := Harness.new()
	root.add_child(w)
	var f := w.fight
	var field := f.field
	w.position = w.arena_center+Vector3(0.,0.,-16.)
	f.begin()
	for sidestep in [0.,1.45,5.]:
		w.position = w.arena_center+Vector3(0.,0.,-16.)
		w.hp = 3
		w.power = 0.
		f.immune = 0.
		f.grazes = 0
		f.phase = 3
		f.previous = w.core()
		f._enter()
		while f.prep>0.: f.step(.1)
		f.step(.25)
		var rail := f.path.duplicate()
		w.position.x += sidestep
		f.step(.25)
		f.step(.25)
		check(w.hp==3 and f.grazes==0 and not f.rushing,"telegraph is harmless")
		f.step(.25)
		f.step(.15)
		f.step(.05)
		check(f.path==rail,"dodging never causes rail retargeting")
		if sidestep==0.:
			check(w.hp==2 and f.grazes==0,"low FPS body hit exactly once")
		elif sidestep==1.45:
			check(w.hp==3 and w.power==4. and f.grazes==1,"low FPS melee graze exactly once")
		else:
			check(w.hp==3 and f.grazes==0,"outside rail sweep")
	for lock in [Vector3(0.,0.,-28.),Vector3(28.,42.,0.)]:
		w.position = w.arena_center+lock
		w.hp = 3
		f.immune = 0.
		f.phase = 3
		f.previous = w.core()
		f._enter()
		while f.prep>0.: f.step(.025)
		for frame in 73: f.step(1./60.)
		check(w.hp==2,"a stationary wall/ceiling target can be struck")
		f._plan(w.core())
		check(f.path[0].distance_to(f.path[-1])>3.,"next track is non-degenerate at the wall")
	w.position = w.arena_center+Vector3(0.,1.,-16.)
	w.hp = 3
	f.phase = 4
	f.previous = w.core()
	f._enter()
	while f.prep>0.: f.step(.02)
	f.step(.12)
	var branch := Battle.TRACK_SEGMENTS
	check(f.path.size()==2*branch+1 and f.path[0]==f.path[-1],"locked counter-arc")
	check(f.path[branch/2].distance_to(f.path[branch+branch/2])>4.5,"non-overlapping return lane")
	var turn_seen := false
	var return_seen := false
	var gust_seen := false
	var trail := f.path.duplicate()
	f.immune = 10.
	for frame in 180:
		f.step(.015)
		if f.elapsed>1.55 and f.elapsed<1.68:
			turn_seen = f.core().distance_to(trail[branch])<.01
		if f.elapsed>2.435 and f.elapsed<2.50:
			return_seen = f.core().distance_to(trail[-1])<.35
		if f._gust.length()>0.:
			gust_seen = true
			check(f._gust.length()<2.7,"limited lateral pressure")
	check(turn_seen and return_seen and gust_seen,"two actual sweeps plus perimeter flow")
	check(field.walls.visible_instance_count==1,"typhoon decayed, ward remains")
	f._end()
	w.free()

func run() -> void:
	check_3d_shots()
	check_melee()
	check_spell_corridors()
	var w := Harness.new()
	root.add_child(w)
	var f := w.fight
	var field := f.field
	w.position = w.arena_center+Vector3.RIGHT*100.
	f.begin()
	check(not f.active,"no remote battle")
	w.position = w.home
	f.begin()
	f.damage(99999)
	check(f.phase==1 and f.hp==1680,"prep immune")
	f.constrain(.016)
	check(w.position.distance_to(w.arena_center)<=28.01 and w.position.z>w.home.z,"gate clipping")
	var waist := w.core()
	field.fire(waist+Vector3(-4.,1.4,0.),Vector3.RIGHT*40.,2)
	field.simulate(.10,waist,waist)
	field.simulate(.04,waist,waist)
	check(w.hp==3 and w.power==4. and f.grazes==1,"single graze")
	field.fire(waist-Vector3.RIGHT*4.,Vector3.RIGHT*80.,0)
	field.simulate(.10,waist,waist)
	f.strike()
	check(w.hp==2 and f.immune>0.,"swept hit, grace")
	f.immune = 0.
	w.shield = true
	f.strike()
	check(w.hp==2 and not w.shield,"shield consumed first")
	field.fire(waist,Vector3.UP*12.,3)
	field.request_cancel(waist,11.)
	field.simulate(.015,waist,waist)
	check(field.count==0 and w.cancelled>0,"cancel before impact")
	check(Barrage._needle_sq(Vector3(.24,-1.,0.),Vector3(.24,1.,0.),Vector3.RIGHT)<.0001,"capsule tip swipe")
	f.immune = 0.
	w.hp = 1
	f.strike()
	check(not f.active and w.resets==1 and w.deaths==1 and w.wins==0,"defeat reset")
	w.hp = 3
	for level in 4:
		w.position = w.arena_center+Vector3(1.,1.,-16.)
		w.spells.clear()
		f.begin(level)
		var expected := 1680*maxi(1,level)
		check(f.hp==expected and f.hud_max_hp()==expected,"difficulty %d HP" % level)
		check(field.shots.use_colors and field.shots.use_custom_data,"per-shot color")
		check(field.get_child_count()==3,"only 3 renderers")
		f.immune = 999.
		for p in range(1,7):
			var high := 0
			var telegraphed := false
			var charged := false
			var preview := PackedVector3Array()
			var warnings := 0.
			var prior_drops := field.dropped
			var prior_emitted := field.emitted
			check(f.active and f.phase==p and f.prep>0.,"phase order")
			for frame in 365:
				var dt := 1./30.
				f.step(dt)
				if p in [3,4,5] and f.cycle==0:
					if not f.rushing and f.elapsed<Battle.CHARGE[p]:
						telegraphed = field.marks.visible_instance_count>=Battle.TRACK_SEGMENTS
						warnings += dt
						preview = f.path.duplicate()
					if f.rushing:
						charged = true
						check(telegraphed and preview==f.path,"charge stays on locked rail")
				high = maxi(high,field.count)
				check(field.count<=field.budget and field.shots.visible_instance_count==field.count,"pool matches drawn shots")
				check(f.actor.global_position.y>w.arena_center.y,"above terrain")
			print("difficulty ",level," phase ",p," emitted ",field.emitted-prior_emitted," peak ",high,"/",field.budget," rejected ",field.dropped-prior_drops)
			check(field.dropped==prior_drops and high<field.budget-22 and high>0,
				"pool leaves headroom in phase "+str(p))
			if level<=1:
				var old: int = [0,60,432,224,330,315,537][p]
				var minimum := 1.75 if p in [2,4,6] else 1.10
				check(field.emitted-prior_emitted>=ceilf(old*minimum),"phase density increase "+str(p))
			if p in [3,4,5]:
				check(charged and warnings>=Battle.CHARGE[p]-.045,"full warning phase "+str(p))
			f.damage(100000)
			check(f.hp==expected-p*280*maxi(1,level),"no damage overflow")
			check(field.count==0 and field.shots.visible_instance_count==0 and field.marks.visible_instance_count==0 and field.walls.visible_instance_count==0,"phase clears all")
		check(w.spells==[Battle.TITLES[2],Battle.TITLES[4],Battle.TITLES[6]],"three declarations")
		check(not f.active and w.wins==level+1 and w.rematch==(level>0),"single victory callback")
		check(w.hp==3 and w.power<=200.,"HP/P contract")
	check(w.breaks==24,"all breaks")
	for motion in ["palm","kick","punch","spin","stomp","typhoon","dance"]:
		check(w.actor.seen.has(motion),"pose "+motion)
	print("Meiling battle failures: ",failures)
	w.free()
	quit(1 if failures else 0)
