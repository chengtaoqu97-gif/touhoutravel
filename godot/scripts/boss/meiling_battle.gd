extends Node3D
## Gate apron encounter. The host drives step()/constrain(), the shared
## combat service owns the player's HP, spell costs, shield and graze bonus.
const Barrage = preload("res://scripts/boss/meiling_barrage.gd")
const Rules = preload("res://scripts/boss/ice_field.gd")
const SEGMENT := 280
const MAX_HP := SEGMENT*6
const RADIUS := 28.
const HEIGHT := 42.
const WAIST := Vector3.UP*.90
const TITLES := ["","太极气劲试探","华符「芳华绚烂」","疾步寸劲与彩针连射",
	"彩符「极彩台风」","虹色震脚与连环气浪","彩符「彩光乱舞」"]
const DENSITY := [1.,1.,1.5,2.]
const GAPS := [1.,1.,.9,.75]
const CYCLES := [0.,1.04,2.65,2.56,3.60,3.5,2.4]
const CHARGE := [0.,.39,.65,.84,.80,.68,.45]
const RUSH := [0.,0.,0.,.34,1.66,.28,0.]
const TRACK_SEGMENTS := 18
const LEG := .72
const TURN := .22
const FLOWER_PIECES := [8,8,9,11]
const FLOWER_LIFE := [2.42,2.42,2.21,1.91]
const RAIN_PIECES := [12,12,14,22]
const RAIN_LIFE := [1.84,1.84,1.57,1.47]
const SPIRAL_PIECES := [7,7,8,12]
const SPIRAL_LIFE := [2.07,2.07,1.79,1.89]

var story: Node3D
var actor: Node3D
var stage: Node
var combat: Node
var field := Barrage.new()
var home := Vector3.ZERO
var center := Vector3.ZERO
var active := false
var phase := 1
var hp := MAX_HP
var rematch_difficulty := 0
var prep := 0.
var notice := 0.
var immune := 0.
var grazes := 0
var velocity := Vector3.ZERO
var clock := 0.
var age := 0.
var warning := 0.
var previous := Vector3.ZERO
var path := PackedVector3Array()
var cycle := 0
var elapsed := 0.
var rushing := false
var _entry := Vector3.ZERO
var _entry_target := Vector3.ZERO
var _entry_time := 0.
var _last_graze := -1.
var _gust := Vector3.ZERO
var _hit := false
var _near := false
var _beat := 0
var _next := 0.
var _move := "guard"
var _progress := 0.
var _focus := Vector3.ZERO
var _travel := Vector3.ZERO

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_child(field)

func bind(owner_story: Node3D) -> void:
	story = owner_story
	stage = story.stage
	combat = stage.combat
	actor = story.actor
	home = story.home
	center = story.arena_center
	field.clear_enemy()
	rematch_difficulty = 0
	if active:
		active = false
		combat.encounter.publish()

func hud_max_hp() -> int:
	return MAX_HP*maxi(1,rematch_difficulty)

func core() -> Vector3:
	return actor.global_position+WAIST

func is_targetable() -> bool:
	return active and actor.visible and prep <= 0.

func _density(n: int) -> int:
	return roundi(n*DENSITY[rematch_difficulty])

func _specials() -> int:
	return 2 if rematch_difficulty == 3 else 1

func _period() -> float:
	# Warnings, contacts and recovery animations never speed through a dodge.
	# Extra casts use the idle part of the cadence, not a shorter windup.
	return CYCLES[phase]*GAPS[rematch_difficulty] if phase > 1 else CYCLES[phase]

func begin(difficulty := 0) -> void:
	if active or combat.current_boss().active: return
	home = story.home
	center = story.arena_center
	actor = story.actor
	var at: Vector3 = stage.pilot.position
	if at.distance_to(home)>8. and at.distance_to(center)>RADIUS+2.: return
	rematch_difficulty = clampi(difficulty,0,3)
	active = true
	hp = hud_max_hp()
	phase = 1
	grazes = 0
	immune = 0.
	clock = 0.
	_last_graze = -1.
	warning = 0.
	previous = combat.encounter.core()
	field.prepare(center,self,stage.mobile or stage.low or OS.has_feature("web"),rematch_difficulty)
	story.show()
	actor.show()
	stage._set_tour(false)
	_enter()

func _enter() -> void:
	field.clear_enemy()
	path.clear()
	rushing = false
	velocity = Vector3.ZERO
	_travel = Vector3.ZERO
	_gust = Vector3.ZERO
	age = 0.
	elapsed = 0.
	cycle = -1
	_move = "guard"
	_progress = 0.
	notice = 2.45
	prep = 1.40 if phase==1 else (1.32 if phase%2==0 else .76)
	_entry_time = prep
	_entry = actor.global_position
	var height := clampf(previous.y-center.y+1.2,2.,HEIGHT-2.)
	_entry_target = _safe(center+Vector3(0.,height,-5.))
	if phase%2==0:
		combat._sound("spell_declare")
		if stage.api: stage.api.spellCutin("meiling",TITLES[phase])
	combat.encounter.publish()

func damage(amount: int) -> void:
	if not is_targetable() or amount <= 0: return
	var floor_hp := hud_max_hp()-phase*SEGMENT*maxi(1,rematch_difficulty)
	hp = maxi(floor_hp,hp-amount)
	if hp > floor_hp: return
	combat.spell_break(core(),field,phase==6)
	if phase < 6:
		phase += 1
		_enter()
		return
	var rematch: bool = rematch_difficulty>0 or stage.pack.quest_flags.get("meiling_defeated",false)==true
	combat.pool.burst(core(),true,true)
	_end()
	story.battle_won(rematch)

func _end() -> void:
	if not active: return
	active = false
	rematch_difficulty = 0
	velocity = Vector3.ZERO
	_gust = Vector3.ZERO
	path.clear()
	rushing = false
	field.clear_enemy()
	story.battle_reset()
	combat.encounter.publish()

func graze() -> void:
	if not active: return
	grazes += 1
	combat.add_power(combat.graze_gain())
	if combat.has_method("pulse_graze"): combat.pulse_graze()
	if clock-_last_graze > .065:
		_last_graze = clock
		combat.pool.burst(combat.encounter.core(),true)
		combat._sound("graze")

func strike() -> void:
	if not active or immune>0.: return
	if combat.shield_absorb(field):
		immune = 1.
		return
	immune = 1.15
	combat.pool.burst(combat.encounter.core(),true,true)
	if not combat.take_hit(field,false):
		_end()
		combat.cancel()
		combat.pool.clear()
		combat.encounter.field.friendly.count = 0
		combat.encounter.field.friendly.publish_bounds()
		stage.respawn_at_last_circle("生命耗尽")

func constrain(dt: float) -> void:
	if not active: return
	var pilot: Node = stage.pilot
	var at: Vector3 = pilot.position
	pilot.position += _gust*minf(.09,dt)
	var offset: Vector3 = pilot.position-center
	var flat := Vector3(offset.x,0.,offset.z)
	var edge := flat.length_squared() > RADIUS*RADIUS
	if edge:
		var n := flat.normalized()
		pilot.position -= n*(flat.length()-RADIUS)
		pilot.velocity -= n*maxf(0.,pilot.velocity.dot(n))
	if absf(offset.y)>HEIGHT:
		edge = true
		pilot.position.y = center.y+clampf(offset.y,-HEIGHT,HEIGHT)
		pilot.velocity.y = 0.
	if edge and warning<=0. and prep<=0.:
		warning = 2.5
		if stage.api: stage.api.message("虹彩气场结界封锁中")
	if not at.is_equal_approx(pilot.position):
		var floor_y: float = stage._camera_floor(pilot.position)
		pilot.position.y = maxf(pilot.position.y,floor_y+(stage.MODEL_CLEARANCE if pilot.mounted else 0.))

func _safe(at: Vector3) -> Vector3:
	var flat := Vector3(at.x-center.x,0.,at.z-center.z).limit_length(RADIUS-.44)
	var pos := center+flat
	var ground: float = stage._height(pos.x,pos.z)
	pos.y = clampf(at.y,ground+.12,center.y+HEIGHT-.28)
	return pos

func _steer(dt: float, player: Vector3) -> void:
	var h := player.y-center.y+(.72 if phase==1 else 1.9)
	var w := 1.33 if phase==2 else .73
	var goal := _safe(center+Vector3(11.*sin(age*w),h+sin(age*1.82)*.9,-5.+5.*sin(age*.58)))
	var desired := ((goal-actor.global_position)*3.4).limit_length(16.)
	_travel = _travel.lerp(desired,1.-exp(-dt*8.))
	actor.global_position = _safe(actor.global_position+_travel*dt)

static func _forward(a: Vector3, b: Vector3) -> Vector3:
	return a.direction_to(b) if a.distance_squared_to(b)>.00001 else Vector3.BACK

static func _right(dir: Vector3) -> Vector3:
	return dir.cross(Vector3.RIGHT if absf(dir.y)>.965 else Vector3.UP).normalized()

func _fan(player: Vector3, number: int, half_angle: float, speed: float, color: int, kind := Barrage.Kind.ORB) -> void:
	var start := core()
	var aim := _forward(start,player)
	var side := _right(aim)
	var up := side.cross(aim)
	for i in number:
		var turn := (float(i)/maxi(1,number-1)*2.-1.)*half_angle if number>1 else 0.
		var dir := (aim.rotated(up,turn)+up*.047*sin(turn*6.)).normalized()
		field.fire(start,dir*speed,color+i,kind,2.85)

func _pulse(player: Vector3, color: int) -> void:
	var start: Vector3 = actor.anchor("dance" if phase==6 else "palm")
	var aim := _forward(start,player)
	var side := _right(aim)
	for j in _specials():
		var dir := (aim+side*float(j)*.135).normalized()
		for k in 3:
			field.fire(start+dir*.26,dir*(25.+k*4.),color+k,Barrage.Kind.PULSE,2.38)

func _probe(player: Vector3) -> void:
	if cycle%2:
		_pulse(player,cycle)
	else:
		var tint: int = [0,2,4][(cycle/2)%3]
		var n := _density(13)
		var start: Vector3 = actor.anchor("palm")
		var aim := _forward(start,player)
		var up := _right(aim).cross(aim)
		for i in n:
			var angle := lerpf(-.89,.89,float(i)/(n-1))
			var c: int = [0,2,4][i%3]
			field.fire(start,aim.rotated(up,angle)*(16.+float(tint)*.5),c)

func _probe_echo(player: Vector3) -> void:
	var start: Vector3 = actor.anchor("palm")
	var aim := _forward(start,player)
	var up := _right(aim).cross(aim)
	var n := _density(6)
	for i in n:
		var a := lerpf(-.78,.78,float(i)/(n-1))
		var dir := (aim.rotated(up,a)+up*(.15+.1*cos(a*TAU))).normalized()
		field.fire(start,dir*19.,[4,2,0][i%3],Barrage.Kind.ORB,2.65)

## Four nested lotus corollas, with interleaved rising and sinking lips.
## Leave the same seven broad seams through all four layers.
func _flower(layer: int) -> void:
	var start := core()
	var aim := _forward(start,_focus)
	var side := _right(aim)
	var up := side.cross(aim)
	var pieces: int = FLOWER_PIECES[rematch_difficulty]
	var ttl: float = FLOWER_LIFE[rematch_difficulty]
	var sign_dir := 1. if layer%2==0 else -1.
	for lobe in 7:
		var axis := TAU*lobe/7.+cycle*.25+sin(layer*1.64)*.085
		for j in pieces:
			var u := TAU*(j+.25*layer)/pieces
			var a := axis+.217*sin(u)
			var radius := .40+.17*cos(u)+layer*.17
			var spoke := side*cos(a)+up*sin(a)
			var dir := (aim+spoke*radius).normalized()
			var speed := 14.8+2.8*cos(u)+layer*1.56
			field.fire(start,dir*speed,lobe+layer,Barrage.Kind.PETAL,ttl,sign_dir*.112)

func _ring(player: Vector3, layer: int, needles: bool) -> void:
	var start := core()
	var count := _density(36 if needles else 38)
	var speed := 22. if needles else 13.+layer*2.4
	var tilt := clampf((player.y-start.y)/maxf(start.distance_to(player),5.),-.62,.62)
	for i in count:
		var a := TAU*i/count+layer*.22+cycle*.38
		var y := tilt+.19*sin(4.*a+layer*1.67)+.11*float(layer-1)
		var dir := Vector3(cos(a),y,sin(a)).normalized()
		var ttl := (2.24 if rematch_difficulty==3 else 2.55) if needles else 3.45
		field.fire(start,dir*speed,i+layer,Barrage.Kind.NEEDLE if needles else Barrage.Kind.ORB,
			ttl,.18 if layer%2==0 else -.18)

## Staggered counter-rotating rain: a high petal crown and a low bead
## wake. Each ring has two open sectors rather than sealing the whole sky.
func _rain(volley: int) -> void:
	var n: int = RAIN_PIECES[rematch_difficulty]
	var ttl: float = RAIN_LIFE[rematch_difficulty]
	var start := core()
	var half := n/2
	var gap := .49
	for strand in 2:
		var twist := 1. if strand==0 else -1.
		for i in n:
			var stage_angle := cycle*.42+.18*sin(volley*.31)+twist*.08
			var sector := float(i/half)*PI
			var interval := (PI-gap*2.)/float(half)
			var a := stage_angle+sector+gap+(float(i%half)+.25+.50*strand)*interval
			var y := (.42 if strand==0 else -.14)+.136*sin(a*3.+volley*.61)
			var dir := Vector3(cos(a),y,sin(a)).normalized()
			var speed := (15. if strand==0 else 17.)+float(volley%3)*1.41
			field.fire(start,dir*speed,i+volley+strand*3,
				Barrage.Kind.PETAL if strand==0 else Barrage.Kind.ORB,ttl,.37*twist,-4.2 if strand==0 else -2.7)

## Each beat stamps two opposing ribbons. The inner strand opens and the
## outer one folds behind her, creating an actual 3D counterwinding shell.
## The locked aim keeps the middle free of spiral shots; only the signalled
## palm bursts cross it. Separation is angular, not cosmetic transparency.
func _spiral(volley: int) -> void:
	var start := core()
	var aim := _forward(start,_focus)
	var side := _right(aim)
	var up := side.cross(aim)
	var n: int = SPIRAL_PIECES[rematch_difficulty]
	var ttl: float = SPIRAL_LIFE[rematch_difficulty]
	for strand in 2:
		var sense := 1. if strand==0 else -1.
		var axle := cycle*.37+strand*PI+sense*.43*volley
		for j in n:
			var u := float(j)/maxi(1,n-1)
			var angle := axle+(u-.5)*.82
			var reach := .86+.61*u+.20*sin(.64*volley+u*PI)
			var radial := side*cos(angle)+up*sin(angle)
			var front := 1. if strand==0 else lerpf(.71,-.24,smoothstep(.30,.96,u))
			var dir := (aim*front+radial*reach).normalized()
			var speed := 15.+6.4*u+2.1*sin(.69*volley+sense*u*PI)
			field.fire(start,dir*speed,volley+j+strand*4,Barrage.Kind.SPIRAL,ttl,sense*.16)

## Build the complete world-space track once, including terrain clearance.
## Preview and contact traverse exactly these vertices. No retarget after lock.
func _plan(player: Vector3) -> void:
	path.resize(TRACK_SEGMENTS+1)
	var start := core()
	var target := _safe(player-WAIST)+WAIST
	var dir := _forward(start,target)
	var side := _right(dir)*(1. if cycle%2==0 else -1.)
	var finish := _safe(target+dir*9.-WAIST)+WAIST
	var bend := Vector3.ZERO
	if phase==3 and start.distance_to(target)<2.5:
		# If the previous run ended against the wall, recover inward; do not
		# turn the next advertised rail into a zero-length stationary hit.
		finish = _safe(target+_forward(target,center+WAIST)*11.-WAIST)+WAIST
	elif phase==4:
		finish = _safe(target+dir*10.+side*9.-WAIST)+WAIST
		# Aim through the locked point at half time; successive arcs alternate.
		bend = target-(start+finish)*.5
	elif phase==5:
		# Land beside, not inside, the player. The first ring needs room to
		# open even when a shielded player stays at the original lock point.
		var inward := _forward(target*Vector3(1.,0.,1.),center*Vector3(1.,0.,1.))
		var offset := inward.rotated(Vector3.UP,.83 if cycle%2 else -.83)*5.8
		finish = _safe(target+offset-WAIST)+WAIST
		bend = Vector3.UP*3.6
	# The far end of a straight kick often lies below the terrain if the
	# target is walking. Keep the waist lock as a vertex before clamping
	# the overrun; otherwise a flattened end pulls the whole kick overhead.
	var to_lock := start.distance_to(target)
	var at_lock := clampi(roundi(TRACK_SEGMENTS*to_lock/maxf(.001,to_lock+target.distance_to(finish))),1,TRACK_SEGMENTS-1)
	for i in path.size():
		var t := float(i)/TRACK_SEGMENTS
		var point := start.lerp(finish,t)+bend*(4.*t*(1.-t))
		if phase==3:
			if i<=at_lock:
				point = start.lerp(target,float(i)/at_lock)
			else:
				point = target.lerp(finish,float(i-at_lock)/(TRACK_SEGMENTS-at_lock))
		path[i] = _safe(point-WAIST)+WAIST
	path[0] = start
	if phase==4:
		# Counter-arc: retain the original target and flank, not the player's
		# new position. The two lanes form a loop with a safe interior.
		var back := _safe(target+side*8.+Vector3.UP*.85-WAIST)+WAIST
		var curve := back-(finish+start)*.5
		for i in range(1,TRACK_SEGMENTS+1):
			var t := float(i)/TRACK_SEGMENTS
			var point := finish.lerp(start,t)+curve*(4.*t*(1.-t))
			path.append(_safe(point-WAIST)+WAIST)
		path[-1] = start

func _track(u: float) -> Vector3:
	var cursor := clampf(u,0.,1.)*(path.size()-1)
	var idx := mini(path.size()-2,floori(cursor))
	return path[idx].lerp(path[idx+1],cursor-idx)

func _contact(old: Vector3, player: Vector3, previous_core: Vector3) -> void:
	var d := sqrt(Barrage.sweep_sq(old-previous_core,player-core()))
	var radius := .92 if phase==4 else .49
	if d <= radius+Rules.NEAR_RADIUS: field.nearby_fire = true
	if d <= radius+Rules.HIT_RADIUS and not _hit:
		_hit = true
		strike()
	elif d <= radius+Rules.GRAZE_RADIUS:
		_near = true
	if active and phase==4 and d>radius and d<5.4:
		var away := (player-core())*Vector3(1.,0.,1.)
		_gust = away.normalized()*2.7*(1.-d/5.4)

func _start_cycle(player: Vector3) -> void:
	cycle += 1
	elapsed = 0.
	_beat = 0
	_next = CHARGE[phase]
	_focus = player
	_hit = false
	_near = false
	rushing = false
	if phase in [3,4,5]: _plan(player)

func _melee(old: Vector3, player: Vector3, last: float) -> void:
	var charge: float = CHARGE[phase]
	var travel: float = RUSH[phase]
	var t := elapsed-charge
	_move = ("kick" if cycle%2==0 else "punch") if phase==3 else ("typhoon" if phase==4 else "stomp")
	if t<0.:
		_progress = .4*elapsed/charge
		return
	if last < charge+travel:
		var start := core()
		var u := minf(1.,t/travel)
		var along := smoothstep(0.,1.,u)
		if phase==4:
			# Decelerate at the turn. Both legs use the same swept collider
			# and one-hit latch, so a reversal cannot double-hit one dodge.
			along = .5*smoothstep(0.,LEG,t)+.5*smoothstep(LEG+TURN,travel,t)
		actor.global_position = _track(along)-WAIST
		_progress = .4+u*(.10 if phase==5 else .25)
		rushing = true
		_contact(old,player,start)
		if not active: return
	if t>=travel:
		if rushing and _near and not _hit: graze()
		rushing = false
		var start := .5 if phase==5 else .65
		_progress = lerpf(start,1.,minf(1.,(t-travel)/.35))
	if phase==4:
		if t<travel and elapsed>=_next:
			_rain(_beat)
			_beat += 1
			_next += .16
		return
	if t<travel: return
	var recovery := t-travel
	if phase==3:
		if _beat<2*_specials() and recovery>=_beat*.22:
			_ring(player,_beat,true)
			_beat += 1
	elif phase==5:
		if _beat<3 and recovery>=_beat*.18:
			_ring(player,_beat,false)
			_beat += 1
		if recovery>=.5:
			_move = "palm"
			_progress = clampf((recovery-.5)/.33,0.,3.)
			_progress = fposmod(_progress,1.) if _progress<3. else 1.
		if _beat>=3 and _beat<6 and recovery>=.665+(_beat-3)*.33:
			_pulse(player,_beat)
			_beat += 1

func _ranged(player: Vector3) -> void:
	var windup: float = CHARGE[phase]
	_progress = clampf(elapsed/(windup*2.),0.,1.)
	if _progress>=1.: _move = "guard"
	match phase:
		1:
			if _progress<1.: _move = "palm"
			if elapsed>=_next and _beat==0:
				_probe(player)
				_beat = 1
			elif _beat==1 and cycle%2==0 and elapsed>=windup+.18:
				_probe_echo(player)
				_beat = 2
		2:
			if _progress<1.: _move = "spin"
			if _beat<4 and elapsed>=_next:
				_flower(_beat)
				_next += .21
				_beat += 1
			elif _beat==4 and elapsed>=1.64:
				_fan(player,3*_specials(),.32,17.,cycle,Barrage.Kind.GUIDED)
				_beat += 1
		6:
			_move = "dance"
			_progress = fposmod(elapsed/.90,1.)
			if elapsed>=_next:
				_spiral(_beat)
				_beat += 1
				if _beat==9: _pulse(player,cycle)
				_next += .108

func _tick(dt: float, old: Vector3, player: Vector3) -> void:
	_gust = Vector3.ZERO
	if prep>0.:
		prep = maxf(0.,prep-dt)
		var u := smoothstep(0.,1.,1.-prep/_entry_time)
		var here := _entry.lerp(_entry_target,u)
		here.y = maxf(here.y+u*(1.-u)*7.,stage._height(here.x,here.z)+.12)
		actor.global_position = here
		_move = "slide"
		_progress = u
		return
	age += dt
	if cycle<0 or elapsed>=_period(): _start_cycle(player)
	var last := elapsed
	elapsed += dt
	if phase in [3,4,5]:
		_melee(old,player,last)
	else:
		_steer(dt,player)
		_ranged(player)
	if active: field.simulate(dt,old,player)

func step(delta: float) -> void:
	if not active or delta<=0.: return
	var dt := minf(.25,delta)
	var steps := maxi(1,ceili(dt*60.))
	var player: Vector3 = combat.encounter.core()
	var from := actor.global_position
	field.nearby_fire = false
	immune = maxf(0.,immune-dt)
	warning = maxf(0.,warning-dt)
	notice = maxf(0.,notice-dt)
	clock += dt
	var last := previous
	for i in steps:
		var next := previous.lerp(player,float(i+1)/steps)
		_tick(dt/steps,last,next)
		if not active: return
		last = next
	previous = player
	velocity = ((actor.global_position-from)/maxf(.001,dt)).limit_length(115.)
	var heading := (player-core())*Vector3(1.,0.,1.)
	if rushing and path.size()>0: heading = velocity*Vector3(1.,0.,1.)
	if heading.length_squared()>.01:
		actor.rotation.y = lerp_angle(actor.rotation.y,atan2(heading.x,heading.z),1.-exp(-dt*16.))
	actor.step(dt,_move,_progress,velocity.limit_length(36.))
	_draw()

func _draw() -> void:
	field.column(center+Vector3.UP*11.,RADIUS,72.,smoothstep(0.,.85,clock)*.8)
	if phase==6:
		field.ring(actor.global_position+Vector3.UP*.16,10.8,1.,true)
	if not path.is_empty():
		var charge: float = CHARGE[phase]
		var rush: float = RUSH[phase]
		var t := elapsed-charge
		if t<rush:
			var opacity := .95 if t<0. else .40
			var radius := 1.54 if phase==4 else .96
			if phase==4:
				var returning := t>=LEG-.18
				if t<LEG:
					field.rail(path,radius,opacity,stage.cam.global_position,0,TRACK_SEGMENTS)
				var second := .98 if returning else .52
				field.rail(path,radius,second,stage.cam.global_position,TRACK_SEGMENTS,2*TRACK_SEGMENTS)
				field.ring(path[TRACK_SEGMENTS]-WAIST*.81,2.+radius,.85 if t<LEG+TURN else .23)
			else:
				field.rail(path,radius,opacity,stage.cam.global_position)
			field.ring(path[-1]-WAIST*.81,2.+radius,opacity)
			if t<0.:
				field.ring(actor.global_position+Vector3.UP*.14,1.+2.*(-t/charge),.9)
		if phase==4 and t>-.25 and t<rush+.14:
			var strength := smoothstep(-.25,.0,t)*(1.-smoothstep(rush,rush+.14,t))
			field.column(core(),1.27,4.6,strength,true)
			field.column(core(),1.90,3.3,strength*.42,true)
		if phase==5 and t>=rush and t<rush+.66:
			field.ring(actor.global_position+Vector3.UP*.2,1.+(t-rush)*13.,1.-(t-rush)/.66)
	field.draw_shots()
