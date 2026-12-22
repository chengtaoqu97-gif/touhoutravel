extends RefCounted
## Survey separate willow sites instead of spanning the waterline with slabs.
const Geography = preload("res://scripts/env/landscape.gd")

static func populate(geo: Geography, nature: Node, willow: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 50731
	var arms := [
		[Vector2.ZERO,Vector2(700,820),-.61,.39],
		[Vector2.ZERO,Vector2(700,820),2.38,3.36],
		[Vector2(-135,-1180),Vector2(550,690),-2.88,-2.17],
		[Vector2(-135,-1180),Vector2(550,690),-.99,-.31],
	]
	for arm: Array in arms:
		var center: Vector2 = arm[0]
		var radii: Vector2 = arm[1]
		for i in 32:
			var angle := lerpf(arm[2],arm[3],i/31.)
			var reach := radii*Vector2(cos(angle),sin(angle))
			var lo := .60
			var hi := 1.52
			if geo.height(center+reach*lo)>0. or geo.height(center+reach*hi)<0.: continue
			for j in 12:
				var mid := (lo+hi)*.5
				if geo.height(center+reach*mid)<0.: lo=mid
				else: hi=mid
			var shore := center+reach*hi
			var d := reach.normalized()
			if i%4==1:
				var p := shore+d*rng.randf_range(5.,19.)
				if geo.height(p)>.17 and geo.road_clearance(p)>5. and not geo.Scarlet.excludes_tree(p,4.):
					nature.add_tree(geo.point(p),rng.randf_range(6.8,12.4),willow)
			# Low, broken masses are visible beyond the near-field flower bands.
			if rng.randf()<.37 or geo.Scarlet.excludes_tree(shore,5.): continue
			if nature.compact and i%3!=1: continue
			var tangent := d.orthogonal()
			for j in (3 if nature.compact else 6):
				var at := shore+tangent*rng.randf_range(-5.,5.)+d*rng.randf_range(.8,6.6)
				if geo.road_clearance(at)<5. or geo.height(at)<-.22: continue
				if j<(1 if nature.compact else 2):
					var scale := rng.randf_range(.9,2.1)
					nature.add_rock(geo.point(at),Vector3(1.26,.61,.97)*scale)
				elif geo.height(at)<.41: nature.add_reeds(geo.point(at),rng.randf_range(.8,1.42))
				else: nature.add_shrub(geo.point(at),rng.randf_range(1.2,2.45))
