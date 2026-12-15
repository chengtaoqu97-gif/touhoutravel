extends SceneTree
## godot --headless --path godot --script ../tests/visual_budget.gd
const Budget := preload("res://scripts/env/visual_budget.gd")
const Lighting := preload("res://scripts/env/day_lighting.gd")
const Clouds := preload("res://scripts/env/cloud_banks.gd")
var errors := 0
func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, name: String) -> void:
	print("PASS " if ok else "FAIL ", name)
	if not ok: errors+=1

func run() -> void:
	var b := Budget.new()
	check(b.configure("auto",false,false)==1 and b.best_allowed==0,"desktop auto starts without expensive features")
	check(b.configure("auto",true,false)==2 and b.best_allowed==1,"portable auto starts smooth and may recover to balanced")
	check(b.configure("high",false,false)==0 and not b.locked,"high opts into all effects with fallbacks")
	for _i in 100: b.advance(1./60.,0)
	b.advance(.72,0)
	for _i in 9: b.advance(.046,0)
	check(b.tier==0,"startup/input stalls and a short spike do not thrash tiers")
	for _i in 34: b.advance(.050,172)
	check(b.tier==2,"sustained dense-frame pressure drops expensive settings")
	for _i in 520: b.advance(.016,185)
	check(b.tier==2,"no visual escalation in active barrage")
	for _i in 300: b.advance(.016,0)
	check(b.tier==2,"wait for a long interval of sustained headroom")
	for _i in 110: b.advance(.016,0)
	check(b.tier==1,"one-step recovery after sustained headroom")
	for _i in 70: b.advance(.016,0)
	check(b.tier==1,"avoid simultaneous scene/shadow reprime")
	b.configure("high",false,false)
	for _i in 55: b.advance(.29,0)
	check(b.tier==2,"consistent very long frames lower the budget too")
	b.configure("low",false,false)
	for _i in 1000: b.advance(.016,0)
	check(b.tier==2,"smooth choice is always respected")
	b.configure("high",true,true)
	for _i in 1000: b.advance(.016,0)
	check(b.tier==2,"Android safe-start stays smooth")
	b.configure("high",false,false,0)
	for _i in 120: b.advance(.054,655)
	check(b.tier==0,"local preview can fix the tier for comparable screenshots")
	var cap := Budget.scale_for(0,Vector2i(3840,2160),false,false)
	check(is_equal_approx(cap,.5),"4K desktop is capped to 1080p pixels")
	var phone := Budget.scale_for(2,Vector2i(2560,1440),true,false)
	check(is_equal_approx(phone,.5),"QHD portable gets 720p maximum 3D pixels")
	var light := Lighting.new()
	root.add_child(light)
	light.set_perf_tier(0)
	check(light.frame.visible and light.atmosphere.glow_enabled,"refined tier enables existing finish pass and glow")
	light.set_perf_tier(1)
	check(light.frame.visible and not light.atmosphere.glow_enabled and not light.rim.visible,"balanced limits glow and fill lights")
	light.set_perf_tier(2)
	check(not light.frame.visible and not light.atmosphere.glow_enabled,"smooth runs without the fullscreen extra pass")
	var two := false
	for t in range(0,600,7):
		light.advance(float(t),-1,.1,.6,5.)
		two = two or light.sun.shadow_enabled and light.moon.shadow_enabled
	check(not two,"at most one light renders shadows across full daylight cycle")
	var cloud := Clouds.new()
	root.add_child(cloud)
	cloud.setup(false,5000.,0.)
	cloud.roll(1.)
	cloud.advance(20.,20.)
	var high: int = cloud.batches[0].visible_instance_count
	cloud.set_perf_tier(2)
	check(cloud.batches[0].visible_instance_count < high and is_equal_approx(cloud.density,1.0),"smooth renders fewer cloud banks without changing weather")
	light.queue_free()
	cloud.queue_free()
	await process_frame
	quit(errors)
