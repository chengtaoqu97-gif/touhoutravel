extends SceneTree
## Godot 4.6.3 --headless --path godot --script ../tests/skill_power.gd
const World := preload("res://world.tscn")
var failed := 0
func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failed += 1

func run() -> void:
	var w: Node = World.instantiate()
	w.audio_enabled = false
	root.add_child(w)
	w.set_process(false)
	var c: Node = w.combat
	var b: Node = c.encounter
	var shots: RefCounted = c.pool._shots
	c.auto_fire=false
	c.direction=Vector3.FORWARD
	c.muzzle=Transform3D.IDENTITY
	for amount in [0.,10.,99.,100.,199.99,200.]:
		c.power = amount
		c.pool.clear()
		c._shoot()
		var count := 5 if amount==200. else 3
		var lateral := 0.
		var directions := {}
		var colors := {}
		for i in shots.count:
			lateral += shots.velocities[i].x
			directions[shots.velocities[i]] = true
			colors[c.pool.SHOT_COLORS[shots.kinds[i]]] = true
		check(shots.count==count and directions.size()==count and colors.size()==count and absf(lateral)<.0001 and c.power==amount,"%.2f P: %d distinct symmetric primary stars, no cost" % [amount,count])
	check(shots.mesh.use_colors and shots.mesh.mesh is ArrayMesh and shots.mesh.mesh.get_faces().size()==270,"volumetric star geometry, not a camera-facing quad")
	var no_hit := func(_a: Vector3,_b: Vector3): return {}
	var before: int = c.pool.shots_fired
	var peak := 0
	for i in 75:
		c._shoot()
		peak = maxi(peak,shots.count)
		c.pool._step_shots(c.RATE,no_hit,Callable())
	check(c.pool.shots_fired-before==375 and peak>=85 and peak<=shots.mesh.instance_count,"sustained full power 7.5Hz, no lost lanes (%d live)" % peak)
	c.pool.clear()
	w.pack.set_skill_equipped("laser", false)
	w.pack.set_skill_equipped("spark", false)
	w.pack.ice_unlocked=true
	w.pack.moon_unlocked=true
	w.pack.wind_unlocked=true
	w.pack.set_skill_equipped("ice", true)
	w.pack.set_skill_equipped("moon", true)
	w.pack.set_skill_equipped("wind", true)
	w.pack.unlock_rainbow()
	# Re-equip laser/spark only for their own tests below, swapping out others as needed.
	w.pack.set_skill_equipped("moon", false)
	w.pack.set_skill_equipped("wind", false)
	w.pack.set_skill_equipped("laser", true)
	w.pack.set_skill_equipped("spark", true)
	c.hp=2
	for id in ["ice","moon","wind","rainbow","laser","heal","spark"]:
		c.power=9.99
		w._command(["combat",id])
		check(c.power==9.99 and c.hp==2 and c.mode=="idle" and b.field.friendly.count==0 and c.gale.cooldown==0. and c.rainbow.cooldown==0.,"insufficient P rejects "+id)
	c.power=99.
	w._command(["combat","spark"])
	check(c.mode=="idle" and c.power==99. and c.spark_cd==0.,"99 P cannot pay Spark cost")
	c.power=100.
	w._command(["combat","spark"])
	check(c.mode=="charge" and c.power==0. and c.spark_cd==4.,"Spark consumes 100 P")
	c.power=100.
	w._command(["combat","spark"])
	check(c.mode=="charge" and c.power==100.,"repeat touch while charging costs nothing")
	c.cancel()
	c.power=10.
	c.command("laser")
	check(c.mode=="laser" and c.power==0.,"laser charges once on activation")
	c.command("laser")
	check(c.mode=="idle" and c.power==0. and c.laser_cd==7.,"laser can be stopped for free at zero P")
	c.power=20.
	c.command("laser")
	check(c.mode=="idle" and c.power==20.,"rejected cooldown does not charge")
	c.power=49.
	c.command("heal")
	check(c.hp==2 and c.power==49.,"heal denied at 49 P")
	c.power=50.
	c.command("heal")
	check(c.hp==3 and c.power==0.,"heal costs exactly 50 P")
	c.power=50.
	c.command("heal")
	check(c.hp==3 and c.power==50.,"full health never charged")
	w.pack.set_skill_equipped("laser",false)
	w.pack.set_skill_equipped("spark",false)
	w.pack.set_skill_equipped("moon",true)
	w.pack.set_skill_equipped("wind",true)
	c.power=100.
	w.pack.set_skill_equipped("ice",false)
	c.command("ice")
	check(c.power==100. and b.field.friendly.count==0,"unequipped skill does not debit")
	w.pack.set_skill_equipped("ice",true)
	var pool: RefCounted = b.field.friendly
	pool.count=pool.positions.size()-3
	c.command("ice")
	check(pool.count==pool.positions.size()-3 and b.ice_cd==0. and c.power==100.,"full pool rejects partial volley with no debit or cooldown")
	pool.count=pool.positions.size()
	c.command("moon")
	check(c.rumia.moon_cd==0. and c.power==100.,"failed moon spawn never charges")
	pool.count=0
	w.paused=true
	c.command("ice")
	w.paused=false
	w.dialogue_active=true
	c.command("wind")
	w.dialogue_active=false
	check(c.power==100. and c.gale.cooldown==0. and b.ice_cd==0.,"pause and dialogue prevent skill input")
	for id in ["ice","moon","wind","rainbow"]:
		var p: float = c.power
		w._command(["combat",id])
		w._command(["combat",id])
		check(c.power==p-10.,"touch "+id+": 10 P once, repeated tap ignored")
	check(pool.count==6 and c.gale.active and c.rainbow.casting,"all four accepted actions create their attacks")
	check(c.spend_skill_power("book") and c.power==50.,"library uses the same 10 P contract")
	c.power=0.
	c.wild.buffs.reset()
	b.graze()
	check(c.power==5.,"graze adds one to existing 4 P")
	c.wild.buffs.start_luck()
	b.graze()
	check(c.power==12.,"daily fortune gives 4 × 1.5 + 1, bonus not multiplied")
	c.power=198.9
	b.graze()
	check(c.power==200. and c.basic_shot_count()==5,"graze clamps at 200, empowering next shot")
	w.queue_free()
	for i in 5: await process_frame
	quit(failed)
