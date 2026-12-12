extends Node3D
## Lighting and atmospheric configuration for the single-threaded Web project.
const Clock = preload("res://scripts/env/day_cycle.gd")
const SKY_SHADER := preload("res://shaders/sky.gdshader")
const CLOUD_NOISE := preload("res://summer_cloud_noise.png")
const SOLAR_DAY := Color("#fff0d4")
const SOLAR_LOW := Color("#ffcf94")
const SOLAR_EVENING := Color("#f29662")
const MOONLIGHT := Color("#b6ccf5")
const RIM_DAY := Color("#8ec0f2")
const RIM_DUSK := Color("#c488b8")
const RIM_NIGHT := Color("#4f68a8")
const CLEAR_AMBIENT := Color("#b8c8d8")
const NIGHT_AMBIENT := Color("#8ea0c8")
const DAWN_AMBIENT := Color("#d8c8cf")
const DUSK_AMBIENT := Color("#c0a8bd")
const CLEAR_HAZE := Color("#9fb7c9")
const NIGHT_HAZE := Color("#556684")
const DAWN_HAZE := Color("#d4c8ce")
const DUSK_HAZE := Color("#b9969e")

var film := ShaderMaterial.new()
var cycle := Clock.new()
var sun := DirectionalLight3D.new()
var moon := DirectionalLight3D.new()
var rim := DirectionalLight3D.new()
var atmosphere := Environment.new()
var sky_material := ShaderMaterial.new()

var dusk_arena := 0.
var _perf_tier := 0
var _mobile_profile := false

func _ready() -> void:
	name="SummerLighting"
	var backdrop:=WorldEnvironment.new()
	backdrop.name="SkyAndAtmosphere"
	sky_material.shader=SKY_SHADER
	sky_material.set_shader_parameter("cloud_noise", CLOUD_NOISE)
	atmosphere.background_mode=Environment.BG_SKY
	atmosphere.sky=Sky.new()
	atmosphere.sky.sky_material=sky_material
	atmosphere.sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	atmosphere.sky.radiance_size=Sky.RADIANCE_SIZE_32
	atmosphere.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	atmosphere.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	# GLES3 performs ACES and grading after its downsampled glow chain.
	atmosphere.tonemap_mode = Environment.TONE_MAPPER_ACES
	atmosphere.tonemap_exposure = 1.05
	atmosphere.tonemap_white = 3.8
	atmosphere.adjustment_enabled = true
	atmosphere.adjustment_saturation = 1.06
	atmosphere.adjustment_contrast = 1.08
	atmosphere.adjustment_color_correction = preload("res://shaders/paint_curve.tres")
	atmosphere.glow_enabled = true
	atmosphere.glow_bloom = 0.14
	atmosphere.glow_intensity = 0.56
	atmosphere.glow_hdr_threshold = 1.02
	atmosphere.glow_hdr_scale = 0.85
	atmosphere.glow_hdr_luminance_cap = 4.2
	atmosphere.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	atmosphere.fog_height = 28.0
	atmosphere.fog_enabled=true
	atmosphere.fog_sky_affect=.34
	atmosphere.fog_aerial_perspective=.32
	backdrop.environment=atmosphere
	add_child(backdrop)
	_attach_light(sun,"Sun")
	_attach_light(moon,"Moon")
	rim.name="SkyRimFill"
	rim.shadow_enabled=false
	add_child(rim)
	# Only the main viewport gets this final display-space pass.
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var frame := ColorRect.new()
	canvas.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film.shader = preload("res://shaders/film_finish.gdshader")
	frame.material = film
	set_profile(false)

func _attach_light(light:DirectionalLight3D, label:String) -> void:
	light.name=label
	light.shadow_bias=.024
	light.shadow_normal_bias=.44
	light.directional_shadow_blend_splits=true
	light.directional_shadow_fade_start=.82
	light.light_angular_distance=.52 if light==sun else .70
	add_child(light)

func set_profile(mobile_profile:bool) -> void:
	_mobile_profile = mobile_profile
	set_perf_tier(1 if mobile_profile else 0)

## Performance tier: 0 = High desktop, 1 = Balanced mobile/Web, 2 = Ultra-smooth low-end governor.
func set_perf_tier(tier: int) -> void:
	_perf_tier = clampi(tier, 0, 2)
	film.set_shader_parameter("edge_filter", _perf_tier == 1)
	atmosphere.glow_enabled = _perf_tier < 2
	rim.visible = _perf_tier < 2
	match _perf_tier:
		0:
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
			for light in [sun, moon]:
				light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
				light.directional_shadow_split_1 = .14
				light.directional_shadow_split_2 = .30
				light.directional_shadow_split_3 = .56
			sun.directional_shadow_max_distance = 220.0
			moon.directional_shadow_max_distance = 155.0
		1:
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
			for light in [sun, moon]:
				light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				light.directional_shadow_split_1 = .22
			sun.directional_shadow_max_distance = 76.0
			moon.directional_shadow_max_distance = 62.0
		2:
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
			for light in [sun, moon]:
				light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun.directional_shadow_max_distance = 48.0
			moon.directional_shadow_max_distance = 40.0

func advance(world_time:float, preview:int, dt:float, forest_cover:float, clearance:float) -> int:
	cycle.update(world_time,preview,dt)
	var daylight:=cycle.tones.x
	var dawn:=cycle.tones.y
	var dusk:=cycle.tones.z
	var night:=1.0-daylight
	var solar:=cycle.solar
	var lunar:=cycle.lunar
	var solar_vis:=smoothstep(-.038,.021,solar.y)
	var moon_vis:=smoothstep(-.019,.039,lunar.y)*smoothstep(.021,.56,night)
	RenderingServer.global_shader_parameter_set("genso_sun_direction",solar)
	RenderingServer.global_shader_parameter_set("genso_moon_direction",lunar)
	RenderingServer.global_shader_parameter_set("genso_daylight",daylight)
	RenderingServer.global_shader_parameter_set("genso_dawn",dawn)
	RenderingServer.global_shader_parameter_set("genso_dusk",dusk)
	RenderingServer.global_shader_parameter_set("genso_night",night)
	RenderingServer.global_shader_parameter_set("genso_sun_visibility",solar_vis)
	RenderingServer.global_shader_parameter_set("genso_moon_visibility",moon_vis)
	var sun_energy:=1.42*smoothstep(-.093,.154,solar.y)*lerpf(.54,1.,daylight)
	var moon_energy:=.76*night*smoothstep(-.09,.31,lunar.y)
	var sun_color:=SOLAR_LOW.lerp(SOLAR_DAY,smoothstep(.07,.47,solar.y)).lerp(SOLAR_EVENING,dusk*.72)
	var sun_shadows:=.98*smoothstep(.010,.30,sun_energy)
	var moon_shadows:=.86*smoothstep(.005,.30,moon_energy)*(1.-smoothstep(.045,.26,sun_energy))
	_set_light(sun,solar,sun_color,sun_energy,sun_shadows,lerpf(1.85,1.25,smoothstep(.03,.54,solar.y)))
	_set_light(moon,lunar,MOONLIGHT,moon_energy,moon_shadows,1.85)
	var key_dir := solar if sun_energy >= moon_energy else lunar
	var rim_dir := Vector3(-key_dir.x, maxf(.22, .52 - key_dir.y * .35), -key_dir.z).normalized()
	var rim_color := RIM_NIGHT.lerp(RIM_DAY, daylight).lerp(RIM_DUSK, maxf(dawn, dusk) * .72)
	if _perf_tier < 2:
		_set_light(rim, rim_dir, rim_color, lerpf(.22, .30, daylight) + .06 * maxf(dawn, dusk), 0.0, 1.0)
	else:
		rim.visible = false
	atmosphere.ambient_light_color=NIGHT_AMBIENT.lerp(CLEAR_AMBIENT,daylight).lerp(DAWN_AMBIENT,dawn*.78).lerp(DUSK_AMBIENT,dusk*.65)
	atmosphere.ambient_light_energy=lerpf(.34,.28,daylight)+.045*dawn+.045*dusk
	atmosphere.fog_light_color=NIGHT_HAZE.lerp(CLEAR_HAZE,daylight).lerp(DAWN_HAZE,dawn*.82).lerp(DUSK_HAZE,dusk*.82)
	atmosphere.fog_light_energy=lerpf(.68,.84,daylight)
	var canopy:=forest_cover*(1.0-smoothstep(8.,175.,clearance))
	var altitude_thinning := lerpf(1., .42, smoothstep(180., 1650., clearance))
	var valley_haze := lerpf(.00038, .00044, daylight) * altitude_thinning
	atmosphere.fog_density = lerpf(valley_haze, .00138, canopy) * (1. + .24*dawn + .16*dusk)
	atmosphere.fog_height_density = .0024 + .0018*dawn + .0012*dusk
	atmosphere.fog_sun_scatter = .18 + .20*daylight + .26*(dawn+dusk)
	atmosphere.tonemap_exposure=1.05-.11*dusk_arena
	return cycle.phase

func _set_light(light:DirectionalLight3D, direction:Vector3, tint:Color, energy:float, shadows:float, blur:float) -> void:
	var up:=Vector3.FORWARD if absf(direction.y)>.992 else Vector3.UP
	light.look_at(light.global_position-direction,up)
	light.light_color=tint
	light.light_energy=energy
	light.shadow_opacity=shadows
	light.shadow_blur=blur
	# Only switch the caster at zero contribution. Twilight blends both lights.
	light.shadow_enabled=shadows>.001
	light.visible=energy>.001
