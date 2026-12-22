extends RefCounted
## Coordinates are in metres at the feet. A shallow shelf remains walkable.
const CAPACITY := 30.0
const SURFACE_OFFSET := 1.12
const SWIM_SPEED := 1.42
const EYE_LEVEL := 1.38
var active := false
var submerged := false
var recovering := false
var oxygen := CAPACITY
var depth := 0.0
var stroke := 0.0
var effort := 0.0

func reset() -> void:
	active = false
	submerged = false
	recovering = false
	depth = 0.
	oxygen = CAPACITY
	effort = 0.
	stroke = 0.

func enter(pilot: Node3D, surface: float, bed: float) -> void:
	active = true
	pilot.grounded = false
	pilot.velocity.y = 0.
	pilot.position.y = maxf(bed, surface - SURFACE_OFFSET)

func step(pilot: Node3D, dt: float, axes: Vector2, vertical: float, surface: float,
		floor_height: Callable, blocked: Callable) -> void:
	var elapsed := dt
	dt = minf(.12,dt)
	axes = axes.limit_length()
	vertical = clampf(vertical,-1.,1.)
	var control := Basis(Vector3.UP, pilot.yaw) * Vector3(axes.x,0.,axes.y)
	var plane := surface - SURFACE_OFFSET
	var top_speed := SWIM_SPEED
	if recovering:
		vertical = 1.
		top_speed *= .5
	var climb := vertical * (2.60 if recovering else 1.32)
	# A released dive control holds depth, with mild positive buoyancy near the surface.
	if absf(vertical)<.01 and pilot.position.y>plane-.42:
		climb = clampf((plane-pilot.position.y)*4.,-.6,.72)
	var wish := control * top_speed + Vector3.UP * climb
	if not recovering: wish = wish.limit_length(SWIM_SPEED)
	pilot.velocity = pilot.velocity.lerp(wish, 1.-exp(-dt*4.6))
	var before := pilot.position
	for direction in [Vector3.RIGHT,Vector3.BACK]:
		var next: Vector3 = pilot.position + direction * pilot.velocity.dot(direction) * dt
		if not blocked.call(next): pilot.position = next
	var bed := float(floor_height.call(pilot.position))
	pilot.position.y = maxf(bed, minf(plane, before.y + pilot.velocity.y * dt))
	if pilot.position.y >= plane and pilot.velocity.y > 0. or pilot.position.y <= bed and pilot.velocity.y < 0.:
		pilot.velocity.y = 0.
	# Separate entry and exit thresholds prevent mode chatter on a gently sloping shore.
	if bed >= -.86:
		pilot.position.y = bed
		pilot.velocity.y = 0.
		pilot.grounded = true
		reset()
		return
	breathe(elapsed,pilot.position.y,surface,EYE_LEVEL)
	var direction := Vector2(pilot.velocity.x,pilot.velocity.z)
	if direction.length_squared() > .02 and not pilot.first_person:
		pilot.ground_heading = lerp_angle(pilot.ground_heading,atan2(-direction.x,-direction.y),1.-exp(-dt*7.))
	elif pilot.first_person:
		pilot.ground_heading = pilot.yaw
	pilot.view_pivot.rotation = Vector3(0,pilot.ground_heading,0)
	pilot._refresh_aim()
	effort = lerpf(effort,clampf(direction.length()/SWIM_SPEED,0.,1.),1.-exp(-dt*5.))
	stroke = fposmod(stroke+dt*(2.7+effort*2.3+absf(vertical)*.55),TAU)
	if pilot.rider_visual and pilot.rider_visual.has_method("pose_swim"):
		pilot.rider_visual.pose_swim(dt,stroke,effort,pilot.velocity.y,submerged)


# A broom is anchored at the saddle, a swimmer at the feet. Both measure
# air from the eye line, independently of the third-person camera.
func breathe(elapsed: float, height: float, surface: float, eyes: float) -> void:
	depth = maxf(0.,surface - height - eyes)
	submerged = depth > (.006 if submerged else .045)
	oxygen = clampf(oxygen + elapsed * (-1. if submerged else 5.), 0., CAPACITY)
	if oxygen <= 0.: recovering = true
	if recovering and not submerged and oxygen >= CAPACITY*.25: recovering = false
