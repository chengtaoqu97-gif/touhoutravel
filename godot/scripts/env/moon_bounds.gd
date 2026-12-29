extends "res://scripts/env/village_collision.gd"
## The same convex rider/camera sweep as the village, in each building's local axes.
var temple:=false
var treads:=PackedFloat32Array()

func setup(is_temple:bool,steps:PackedFloat32Array) -> void:
	temple=is_temple
	treads=steps
	if temple:
		_myouren()
	else:
		_eientei()
	envelope=pieces[0].bounds
	for h in pieces:envelope=envelope.merge(h.bounds)

func _myouren() -> void:
	for side:float in [-1.,1.]:
		for z:float in [48.,57.,66.]:
			_house(9.2*side,z,6.25,8.03,5.78,8.18,false)
		_house(side*21.9,-6.,7.8,10.9,5.72,8.18,false)
		_box(18.38*side,34.,23.5,.54,-.22,2.14)
		_box(30.*side,9.5,.54,49.,-.22,2.14)
		_box(4.72*side,34.,3.94,4.35,-.1,5.18)
		_box(9.48*side,4.29,4.65,4.79,-.15,1.74)
	_box(0.,34.,14.08,5.63,4.36,9.04)
	_hip(0.,34.,8.9,13.34,17.48,9.04,11.42,1.2)
	_box(0.,-5.,20.17,12.04,1.71,6.96)
	_hip(0.,-5.1,6.42,13.38,26.62,19.41,18.02,1.07)
	_round(-21.,8.,-.15,5.04,2.21,2.1)
	_hip(-21.,8.,4.95,8.56,7.94,7.92,4.25,.45)
	# The hull stays above the ground path. The deck is reached via its starboard stairs.
	_hip(38.4,49.26,15.1,19.12,4.8,22.,8.25,29.8)
	_box(38.4,57.1,5.93,9.62,19.19,22.84)
	_box(38.45,48.5,.48,.48,19.,39.2)

func _eientei() -> void:
	_house(0.,-5.,20.,10.,3.66,8.24,true,.56)
	_house(16.,12.,7.85,12.09,3.38,7.18,false,.54)
	_house(16.,-16.,7.85,12.,3.41,7.12,false,.54)
	_house(-16.,5.,7.87,12.1,3.47,7.05,false,.54)
	_house(-13.,65.23,5.92,4.85,2.42,4.27,true,-2.47)
	_box(-5.96,27.,30.2,.25,-.24,1.67)
	_box(17.4,27.,9.25,.25,-.24,1.67)
	_box(-21.,8.5,.24,37.,-.24,1.68)
	_box(22.,-.22,.24,45.5,-.24,1.68)
	for x:float in [9.46,12.54]:_box(x,27.,.35,.51,-.15,3.75)
	_hip(11.,27.,3.36,5.43,5.62,3.12,3.94,.38)
	_hip(11.,1.1,3.48,5.57,3.95,48.0,.38,46.2)
	_box(10.,-16.,.15,12.,.6,3.26)
	_hip(-1.,2.07,3.81,6.1,7.21,4.14,2.2,3.3)
	for x:float in [-3.76,1.76]:_box(x,3.72,.22,.22,.6,3.78)

func walk_height(p:Vector3) -> float:
	if not temple:
		if absf(p.x-11.)<1.04 and p.z>=-22. and p.z<=25.:
			return .6*(1.-smoothstep(24.,25.,p.z))
		if absf(p.x)<10.04 and p.z>=-10. and p.z<=1.78:return .6
		if absf(p.x+1.)<3.14 and p.z>=1.7 and p.z<4.98:return .60
		return -1000.
	if absf(p.x)<3.27 and p.z>=3. and p.z<6.94:
		return 1.80*clampf((6.93-p.z)/3.88,0.,1.)
	if absf(p.x)<11.95 and p.z>=-13.94 and p.z<=3.04:return 1.8
	if p.x>13.9 and p.z>32. and p.z<73.:
		if p.x>34.16 and p.x<42.4 and p.z>34. and p.z<63.8 and p.y>18.16: return 19.2
		for i in range(0,treads.size(),5):
			if p.x<treads[i]-.035 or p.z<treads[i+1]-.035 or p.x>treads[i+2]+.035 or p.z>treads[i+3]+.035:continue
			var y:=treads[i+4]
			if p.y>y-.52:return y
	return -1000.
