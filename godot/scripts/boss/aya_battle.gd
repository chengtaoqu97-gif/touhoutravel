extends Node3D
## One encounter per approach. Coordinates are world-space, including swept tests.
const Wind = preload("res://scripts/boss/aya_wind.gd")
const Field = preload("res://scripts/boss/ice_field.gd")
const SEGMENT := 280
const MAX_HP := SEGMENT*6
const RADIUS := 40.
const HEIGHT := 52.
const TITLES := ["","疾风试探","旋符「红叶扇风」","鸦群掠风","风神「风神木叶隐身术」","独家取材连拍","「幻想风靡」"]
const PHOTO := Vector3(3.6,2.3,5.)
const CHARGE := 1.10
const DASH := .42
const HOLD := .70
const REST := .54
const CYCLE := CHARGE+DASH+HOLD+REST
const COUNT_SCALE := [1.0,1.0,1.5,2.0]
const INTERVAL_SCALE := [1.0,1.0,.9,.75]
var story: Node3D
var actor: Node3D
var stage: Node
var combat: Node
var field := Wind.new()
var home := Vector3.ZERO
var active := false
var rematch_difficulty := 0
var phase := 1
var hp := MAX_HP
var prep := 0.
var immune := 0.
var grazes := 0
var notice := 0.
var warning := 0.
var velocity := Vector3.ZERO
var previous := Vector3.ZERO
var age := 0.
var clock := 0.
var timer := 0.
var plume_time := 0.
var beat := 0
var cycle := -1
var state := 0
var start := Vector3.ZERO
var finish := Vector3.ZERO
var focus := Vector3.ZERO
var photo_centers := PackedVector3Array()
var view := Basis.IDENTITY
var drift := Vector3.ZERO
var gust := Vector3.ZERO
var charge_hit := false
var charge_near := false
var lanes := PackedVector3Array()
var endpoints := PackedVector3Array()
var twisters := PackedVector3Array()
var brushed := PackedByteArray()
var flash: ColorRect
var last_graze := 0.

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_child(field)
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	flash = ColorRect.new()
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.color = Color(1.,.98,.85,0.)
	layer.add_child(flash)
	flash.hide()

func bind(owner_story: Node3D) -> void:
	story = owner_story
	stage = story.stage
	combat = stage.combat
	actor = story.actor
	home = story.home
	rematch_difficulty = 0
	if active:
		active = false
		combat.encounter.publish()
	actor.show()
	field.clear_enemy()
	flash.hide()

func hud_max_hp() -> int:
	return MAX_HP*maxi(1,rematch_difficulty)

func _density(count: int) -> int:
	return roundi(float(count)*COUNT_SCALE[rematch_difficulty])

func _special_gap() -> float:
	return INTERVAL_SCALE[rematch_difficulty]

func _dash_cycle() -> float:
	# Keep the 1.1-second rail warning and dash travel unchanged. Compress
	# only the post-dash wake and recovery to reach the full difficulty cadence.
	return CYCLE*_special_gap()

func _wake_warning() -> float:
	return HOLD*(_dash_cycle()-CHARGE-DASH)/(HOLD+REST)

func _dash_period() -> float:
	return _dash_cycle()*5.+2.3*_special_gap()

func begin(difficulty := 0) -> void:
	if active or not story.duty.present() or combat.current_boss().active or stage.pack.rest_seconds.has("aya"): return
	if stage.pilot.position.distance_to(home)>41.: return
	rematch_difficulty = clampi(difficulty,0,3)
	active = true
	hp = hud_max_hp()
	phase = 1
	immune = 0.
	grazes = 0
	clock = 0.
	last_graze = -1.
	warning = 0.
	velocity = Vector3.ZERO
	previous = combat.encounter.core()
	field.prepare(home,self,stage.mobile or stage.low,rematch_difficulty)
	story.show()
	story._label.hide()
	story._ring_outer.hide()
	story._ring_inner.hide()
	stage._set_tour(false)
	_enter()

func _enter() -> void:
	field.clear_enemy()
	flash.hide()
	actor.show()
	velocity = Vector3.ZERO
	gust = Vector3.ZERO
	drift = Vector3.ZERO
	age = 0.
	timer = 0.
	beat = 0
	plume_time = 1.15
	cycle = -1
	state = 0
	notice = 2.45
	prep = 1.32 if phase%2==0 else .76
	if phase%2==0:
		actor.trigger_spell_cast()
		combat._sound("spell_declare")
		if stage.api: stage.api.spellCutin("aya",TITLES[phase])
	twisters.clear()
	brushed.clear()
	lanes.clear()
	endpoints.clear()
	photo_centers.clear()
	combat.encounter.publish()

func is_targetable() -> bool:
	return active and actor.visible and prep<=0.

func damage(amount: int) -> void:
	if not is_targetable() or amount<=0: return
	var floor_hp := hud_max_hp() - phase*SEGMENT*maxi(1,rematch_difficulty)
	hp=maxi(floor_hp,hp-amount)
	if hp>floor_hp: return
	combat.spell_break(story.position,field,phase==6)
	if phase<6:
		phase+=1
		_enter()
		return
	var at := story.position
	var rematch: bool = rematch_difficulty > 0 or stage.pack.quest_flags.get("aya_defeated",false) == true
	_end()
	combat.pool.burst(at,true,true)
	stage.pack.begin_rest("aya")
	# Keep first-win rewards intact, including pending camera and feather drops.
	if not rematch:
		combat.gale.drop(at)
		stage.pack.mark_quest_flag("aya_defeated")
		stage.quests.on_flag_changed("aya_defeated")
	stage._sync_journal()
	story.hide()
	if rematch:
		if stage.api: stage.api.message("再战胜利 · 射命丸文去休息了")
	else:
		story.trigger_outro()

func _end() -> void:
	active = false
	rematch_difficulty = 0
	field.clear_enemy()
	flash.hide()
	actor.show()
	story.position = home
	story.velocity = Vector3.ZERO
	story._ring_outer.show()
	story._ring_inner.show()
	story._armed = false
	story._cooldown = 2.
	combat.encounter.publish()

func graze() -> void:
	if not active: return
	grazes += 1
	combat.add_power(combat.graze_gain())
	combat.pulse_graze()
	if clock-last_graze>.065:
		last_graze=clock
		combat.pool.burst(combat.encounter.core(),true)
		combat._sound("graze")

func strike() -> void:
	if not active or immune>0.:return
	if combat.shield_absorb(field):
		immune=1.
		return
	immune=1.15
	combat.pool.burst(combat.encounter.core(),true,true)
	if not combat.take_hit(field,false):
		_end()
		combat.cancel()
		combat.pool.clear()
		combat.encounter.field.friendly.count=0
		combat.encounter.field.friendly.publish_bounds()
		stage.respawn_at_last_circle("生命耗尽")

# Apply external forces before the world's normal tree/ground sweep.
func constrain(dt: float) -> void:
	if not active:return
	var pilot: Node = stage.pilot
	var was: Vector3 = pilot.position
	var push := gust+drift
	if not pilot.mounted:push.y=0.
	pilot.position+=push*minf(.09,dt)
	drift*=exp(-dt*6.)
	var offset: Vector3=pilot.position-home
	var flat:=Vector3(offset.x,0.,offset.z)
	var dist:=flat.length()
	var edge:=dist>RADIUS-1.
	if edge:
		var n:=flat.normalized()
		pilot.position-=n*(dist-minf(RADIUS,lerpf(dist,RADIUS-1.,1.-exp(-dt*8.))))
		pilot.velocity-=n*maxf(0.,pilot.velocity.dot(n))
	var y:=clampf(offset.y,-HEIGHT,HEIGHT)
	if y!=offset.y:
		edge=true
		pilot.position.y=home.y+y
		pilot.velocity.y=0.
	if edge and warning<=0.:
		warning=2.5
		if stage.api:stage.api.message("天狗风壁结界封锁中")
	if not was.is_equal_approx(pilot.position):
		var ground: float=stage._camera_floor(pilot.position)
		pilot.position.y=maxf(pilot.position.y,ground+(stage.MODEL_CLEARANCE if pilot.mounted else 0.))

func _safe(p: Vector3) -> Vector3:
	var flat:=Vector3(p.x-home.x,0.,p.z-home.z).limit_length(RADIUS-3.)
	var spot:=home+flat
	spot.y=clampf(maxf(p.y,stage._height(spot.x,spot.z)+3.),home.y-HEIGHT+2.,home.y+HEIGHT-1.)
	return spot

func _steer(dt: float,goal: Vector3,speed: float) -> void:
	var target:=_safe(goal)
	var desired:=((target-story.position)*3.7).limit_length(speed)
	velocity=velocity.lerp(desired,1.-exp(-dt*7.))
	story.position=_safe(story.position+velocity*dt)

func _fan(origin: Vector3,target: Vector3,n: int,spacing: float,speed: float,kind: int,tilt: float) -> void:
	var b:=Wind.frame(target-origin)
	var wing:=b.x*cos(tilt)+b.y*sin(tilt)
	var count:=_density(n)
	var step:=spacing*float(n-1)/maxi(1,count-1)
	for i in count:
		var a: float=(i-(count-1)*.5)*step
		field.fire(origin,(wing*sin(a)-b.z*cos(a))*speed,kind,tilt)

func _ring(origin: Vector3,target: Vector3,n: int,spread: float,speed: float,k: int,angle: float) -> void:
	var b:=Wind.frame(target-origin)
	var count:=_density(n)
	for i in count:
		var a:=TAU*i/count+angle
		field.fire(origin,(-b.z+(b.x*cos(a)+b.y*sin(a))*spread).normalized()*speed,k,a)

func _gale(player: Vector3) -> void:
	if timer>0.:return
	if beat%2==0:
		actor.trigger_fan_slash(1.)
		timer=.42
	else:
		var tilt:=sin(age*1.6)*.85
		if beat%4==1:
			_fan(story.position,player,5,.225,15.,Wind.SLASH,tilt)
		else:
			_ring(story.position,player,14,.42,11.,Wind.MAPLE,age)
			_fan(story.position,player,3,.16,12.,Wind.MAPLE,tilt)
		timer=1.08
	beat+=1

func _whirl(dt: float,old: Vector3,player: Vector3) -> void:
	var count := _density(4)
	if twisters.is_empty():
		for i in count:
			twisters.append(home)
			brushed.append(0)
	var radius:=smoothstep(.0,1.15,age)*1.63
	for i in count:
		var a:=i*TAU/count+age*.30
		var dist:=16.+8.*sin(age*.68+i*1.4)
		# The added columns use the outer ring, giving shots distinct lanes.
		if i>=4: dist += 5.
		var pos:=home+Vector3(cos(a),0.,sin(a))*dist
		var prior:=twisters[i] if age>.12 else pos
		twisters[i]=pos
		if age<1.15:continue
		var diff:=player-pos
		diff.y=0.
		var distance:=Wind.sweep((old-prior)*Vector3(1,0,1),diff)
		gust+=diff.normalized()*5.4*(1.-smoothstep(1.6,8.,distance))
		if distance<radius+Field.NEAR_RADIUS:field.nearby_fire=true
		if distance<=radius+Field.HIT_RADIUS:
			brushed[i]=1
			strike()
			if not active:return
		elif distance<radius+Field.GRAZE_RADIUS and brushed[i]==0:
			brushed[i]=1
			graze()
		elif distance>radius+3.2:brushed[i]=0
	if timer<=0.:
		timer=1.35*_special_gap()
		actor.trigger_fan_slash(.82)
		_fan(story.position,player,7,.16,13.,Wind.SLASH,cos(age)*.74)
	# Stagger the rotating spokes independently of the aimed fan.
	if age>=plume_time:
		plume_time+=.36*_special_gap()
		for p in twisters:
			var point:=Vector3(p.x,player.y,p.z)
			if point.distance_to(player)<5.:continue
			for j in 2:
				var a:=age*2.+PI*j
				var v:=Vector3(cos(a),sin(j+age)*.09,sin(a))
				field.fire(point+v*radius,v*9.6,Wind.MAPLE,a)

func _ravens(player: Vector3) -> void:
	if age>=float(cycle+1)*3.6:
		cycle+=1
		state=0
		lanes.clear()
		endpoints.clear()
		var b:=Wind.frame(player-story.position)
		var count := _density(3)
		for index in count:
			var i := (index-(count-1)*.5) * (1.0 if count<=3 else .67)
			var a:=story.position+b.x*i*5.0+Vector3.UP*(6.+absf(i)*2.)
			var target:=player+b.x*i*3.3
			lanes.append(a)
			endpoints.append(target+a.direction_to(target)*9.)
		actor.trigger_fan_slash(1.)
	if state==0 and age-cycle*3.6>=1.05:
		for i in lanes.size():
			var v:=lanes[i].direction_to(endpoints[i])
			field.fire(lanes[i],v*26.,Wind.CROW,i,lanes[i].distance_to(endpoints[i])/26.)
		state=1
	if timer<=0.:
		timer=.74
		_fan(story.position,player,7,.19,14.,Wind.NEEDLE,age*1.5)

func _vanish(player: Vector3) -> void:
	var interval:=3.36*_special_gap()
	if age>=float(cycle+1)*interval:
		cycle+=1
		state=0
		start=story.position
		var angle:=cycle*2.40+.5
		finish=_safe(home+Vector3(17.*sin(angle),clampf(player.y-home.y+4.,5.,22.),16.*cos(angle)))
		if finish.distance_to(player)<9.:finish=_safe(finish+Vector3.UP*10.)
		actor.trigger_fan_slash(1.)
	var local:=age-cycle*interval
	if state==0 and local>=.36:
		state=1
		actor.hide()
		combat.pool.burst(start,true,true)
		if combat.locked_target==actor:combat.locked_target=null
	if state==1:
		story.position=start.lerp(finish,smoothstep(.36,1.24,local))
		if local>=1.36:
			state=2
			story.position=finish
			actor.show()
			actor.trigger_fan_slash(1.)
			_ring(finish,player,16,.34,11.,Wind.JADE,age)
			_ring(finish,player,20,.64,12.,Wind.MAPLE,-age)
			_fan(finish,player,3,.17,14.,Wind.SLASH,age)

func in_shot(player: Vector3) -> bool:
	if photo_centers.is_empty(): return _in_frame(player,focus)
	for center in photo_centers:
		if _in_frame(player,center): return true
	return false

func _in_frame(player: Vector3, center: Vector3) -> bool:
	var offset:=(player-center)*view
	return absf(offset.x)<=PHOTO.x and absf(offset.y)<=PHOTO.y and absf(offset.z)<=PHOTO.z

func _snapshot(player: Vector3) -> void:
	var interval:=3.65*_special_gap()
	if age>=float(cycle+1)*interval:
		cycle+=1
		state=0
		focus=player
		view=Wind.frame(player-story.position)
		photo_centers=PackedVector3Array([focus])
		if rematch_difficulty==3 or (rematch_difficulty==2 and cycle%2==1):
			var side:=1. if cycle%2==0 else -1.
			photo_centers.append(_safe(focus+view.x*side*7.6))
		combat._sound("charge")
	var local:=age-cycle*interval
	if state==0 and local>=1.:
		state=1
		actor.trigger_camera_snap()
		flash.color=Color(1.,.98,.88,.43)
		flash.show()
		combat._sound("hit")
		if in_shot(player):
			drift=-view.z*24.
			strike()
			if not active:return
		else:graze()
	if timer<=0.:
		timer=.59
		_ring(story.position,player,9,.26+.13*sin(age*3.),10.5,Wind.JADE,age*2.)
		_ring(story.position,player,12,.65,12.,Wind.SUN,-age*2.)

# Fix both endpoints before displaying the rail. No steering during the dash.
func _plan_dash(player: Vector3) -> void:
	start=story.position
	var dir:=start.direction_to(player)
	if dir.length_squared()<.01:dir=Vector3.FORWARD
	finish=player
	for i in range(1,12):
		var candidate:=player+dir*float(i)*1.45
		var flat:=Vector2(candidate.x-home.x,candidate.z-home.z)
		if flat.length()>RADIUS-1. or absf(candidate.y-home.y)>HEIGHT-1. or candidate.y<stage._height(candidate.x,candidate.z)+.8:break
		finish=candidate
	# If a ridge crosses this pass, terminate the warning and dash at its surface.
	var full:=finish
	for i in range(1,25):
		var point:=start.lerp(full,i/24.)
		if point.y<stage._height(point.x,point.z)+.45:
			finish=start.lerp(full,(i-1)/24.)
			break
	view=Wind.frame(finish-start)
	charge_hit=false
	charge_near=false
	state=0
	combat._sound("charge")

func _fantasy(dt: float,old: Vector3,player: Vector3) -> void:
	var cycle_time:=_dash_cycle()
	var t:=fmod(age,_dash_period())
	if t>=5.*cycle_time:
		_steer(dt,home+Vector3(-12.,13.,14.),18.)
		cycle=-1
		state=4
		return
	var index:=floori(t/cycle_time)
	if index!=cycle:
		cycle=index
		_plan_dash(player)
	var local:=t-index*cycle_time
	if local<CHARGE:return
	if state==0:
		state=1
		actor.trigger_fan_slash(1.)
		combat._sound("spark")
	if state==1:
		var u:=clampf((local-CHARGE)/DASH,0.,1.)
		var from:=story.position
		story.position=start.lerp(finish,u)
		var distance:=Wind.sweep(from-old,story.position-player)
		if distance<Field.NEAR_RADIUS:field.nearby_fire=true
		if distance<=Field.HIT_RADIUS+.57 and not charge_hit:
			charge_hit=true
			strike()
			if not active:return
		elif distance<Field.GRAZE_RADIUS+.57:charge_near=true
		if u>=1.:
			state=2
			if charge_near and not charge_hit:graze()
	if state==2 and local>=CHARGE+DASH+_wake_warning():
		state=3
		var n:=_row_size()
		for i in n:
			var point:=start.lerp(finish,(i+.5)/n)
			for side: float in [-1.,1.]:
				field.fire(point,view.x*side*12.,Wind.JADE if i%2 else Wind.SUN,0.,3.6)
	if state==3:
		var side:=1. if cycle%2 else -1.
		_steer(dt,home+Vector3(side*16.,12.,sin(age)*14.),22.)

func _row_size() -> int:
	return _density(clampi(ceili(start.distance_to(finish)/1.28),3,58))

func _tick(dt: float,old: Vector3,player: Vector3) -> void:
	if prep>0.:
		prep=maxf(0.,prep-dt)
		_steer(dt,home+Vector3(-5.,6.,-4.),12.)
		return
	age+=dt
	timer-=dt
	if phase!=6 and not (phase==4 and state!=2):
		var freq:=1.74 if phase in [3,5] else .64
		var lift:=clampf(player.y-home.y+5.,3.,27.)+(8. if phase==2 else 0.)
		_steer(dt,home+Vector3(13.*sin(age*freq),lift+sin(age*1.2)*3.,12.*cos(age*.84)),26. if phase in [3,5] else 12.)
	gust=Vector3.ZERO
	match phase:
		1:_gale(player)
		2:_whirl(dt,old,player)
		3:_ravens(player)
		4:_vanish(player)
		5:_snapshot(player)
		6:_fantasy(dt,old,player)
	if active:field.simulate(dt,old,player)

func step(delta: float) -> void:
	if not active:return
	# Subdivide against the moving waist, including low-FPS crossings.
	var dt:=minf(delta,.25)
	var steps:=maxi(1,ceili(dt*60.))
	var player: Vector3=combat.encounter.core()
	var origin:=story.position
	var prior:=velocity
	field.nearby_fire=false
	immune=maxf(0.,immune-dt)
	warning=maxf(0.,warning-dt)
	notice=maxf(0.,notice-dt)
	clock+=dt
	if flash.visible:
		flash.color.a=maxf(0.,flash.color.a-dt*2.8)
		flash.visible=flash.color.a>0.
	var last:=previous
	for i in steps:
		var next:=previous.lerp(player,float(i+1)/steps)
		_tick(dt/steps,last,next)
		if not active:return
		last=next
	previous=player
	velocity=((story.position-origin)/maxf(.001,dt)).limit_length(90.)
	if actor.visible:
		actor.animate(dt,velocity.limit_length(34.),((velocity-prior)/maxf(.001,dt)).limit_length(45.),player,0.,0.,1.,false)
	_draw()

func _leaves(center: Vector3,n: int,r: float,h: float,speed: float) -> void:
	for i in (n/2 if field.low else n):
		var a:=clock*speed+i*2.399
		var p:=center+Vector3(cos(a)*r,(.5-fposmod(clock*.26+i*.618,1.))*h,sin(a)*r)
		field.quad(p,Basis.from_scale(Vector3.ONE*(.14+.10*absf(sin(a)))),Wind.LEAF,.90,a*2.)

func _draw() -> void:
	field.column(home,RADIUS,HEIGHT*2.,Wind.BARRIER,smoothstep(0.,.63,clock))
	_leaves(home,64,24.,48.,.36)
	if prep<=0.:
		match phase:
			2:
				for p in twisters:
					var r:=1.63*smoothstep(.0,1.15,age)
					field.column(p,maxf(.04,r),HEIGHT*2.,Wind.VORTEX,.91)
					_leaves(Vector3(p.x,previous.y,p.z),16,r+.18,24.,3.8)
			3:
				if state==0:
					for i in lanes.size():
						field.strip(lanes[i],endpoints[i],.52,Wind.RAIL,.82)
			4:
				if state<2:
					var local:=age-cycle*(3.36*_special_gap())
					_leaves(story.position,36,1.56,4.,6.)
					if state==1:
						field.strip(start,story.position,.26,Wind.RAIL,.46)
						if local>=.76:
							var scale:=lerpf(4.,1.,smoothstep(.76,1.36,local))
							field.quad(finish,Wind.frame(finish-previous).scaled_local(Vector3.ONE*scale),Wind.MARK)
							_leaves(finish,20,scale,2.,-5.)
			5:
				if state==0:
					for center in photo_centers: _draw_frame(center)
			6:
				_leaves(home,76,12.,36.,1.35)
				if cycle>=0 and (state==0 or state==1):
					field.strip(start,finish,.80,Wind.RAIL,.94)
					field.quad(start,view.scaled_local(Vector3.ONE*1.8),Wind.MARK)
				if state==0 and cycle>=0:
					var charge:=fmod(age,_dash_period())-cycle*_dash_cycle()
					for i in 4:
						var p:=start.lerp(finish,(i+.1+.70*charge/CHARGE)*.25)
						field.quad(p,view.scaled_local(Vector3.ONE*.94),Wind.MARK,.78)
				if state==1:
					var n:=4 if field.low else 9
					for i in n:
						var u:=float(i+1)/n
						var point:=story.position.lerp(start,u*.79)
						field.quad(point,view.scaled_local(Vector3(1.38,.84,1.)*(1.-.36*u)),Wind.ECHO,.61*(1.-u))
					field.strip(start,story.position,.40,Wind.RAIL,.83)
					_leaves(story.position,16,.95,2.,5.)
				if state==2:
					var n:=_row_size()
					for i in n:
						field.quad(start.lerp(finish,(i+.5)/n),Basis.from_scale(Vector3.ONE*.43),Wind.BAND,.98,0.,float(i%2))
	field.draw_shots()

func _draw_frame(center: Vector3) -> void:
	var pulse:=.067+.025*sin(age*22.)
	var x:=view.x*PHOTO.x
	var y:=view.y*PHOTO.y
	var z:=view.z*PHOTO.z
	for side: float in [-1.,1.]:
		var p: Vector3=center+z*side
		for k: float in [-1.,1.]:
			field.strip(p+x*k-y,p+x*k+y,pulse,Wind.FRAME,1.)
			field.strip(p+y*k-x,p+y*k+x,pulse,Wind.FRAME,1.)
			field.strip(center+x*side+y*k-z,center+x*side+y*k+z,.025,Wind.FRAME,.65)
