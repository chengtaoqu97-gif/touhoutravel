extends Node3D
## Lighting and atmospheric configuration for the single-threaded Web project.
const Clock = preload("res://scripts/env/day_cycle.gd")
const SKY_SHADER := preload("res://shaders/sky.gdshader")
const CLOUD_NOISE := preload("res://summer_cloud_noise.png")
const SOLAR_DAY := Color("#f1e3ca")
const SOLAR_LOW := Color("#edcfac")
const SOLAR_EVENING := Color("#dcab89")
const MOONLIGHT := Color("#bfcbe1")
const CLEAR_AMBIENT := Color("#c6cbd0")
const NIGHT_AMBIENT := Color("#a8b1c9")
const DAWN_AMBIENT := Color("#d1cdd1")
const DUSK_AMBIENT := Color("#b9b5c3")
const CLEAR_HAZE := Color("#9eafbb")
const NIGHT_HAZE := Color("#657188")
const DAWN_HAZE := Color("#c1c9d2")
const DUSK_HAZE := Color("#a496a7")

var film := ShaderMaterial.new()
var cycle := Clock.new()
var sun := DirectionalLight3D.new()
var moon := DirectionalLight3D.new()
var atmosphere := Environment.new()
var sky_material := ShaderMaterial.new()

var dusk_arena := 0.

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
	atmosphere.tonemap_exposure = 0.98
	atmosphere.tonemap_white = 3.4
	atmosphere.adjustment_enabled = true
	atmosphere.adjustment_saturation = 0.84
	atmosphere.adjustment_contrast = 1.02
	atmosphere.adjustment_color_correction = preload("res://shaders/paint_curve.tres")
	atmosphere.glow_enabled = true
	atmosphere.glow_bloom = 0.0
	atmosphere.glow_intensity = 0.37
	atmosphere.glow_hdr_threshold = 1.16
	atmosphere.glow_hdr_scale = 0.55
	atmosphere.glow_hdr_luminance_cap = 3.4
	atmosphere.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	atmosphere.fog_height = 22.0
	atmosphere.fog_enabled=true
	atmosphere.fog_sky_affect=.28
	atmosphere.fog_aerial_perspective=.24
	backdrop.environment=atmosphere
	add_child(backdrop)
	_attach_light(sun,"Sun")
	_attach_light(moon,"Moon")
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
	light.shadow_bias=.034
	light.shadow_normal_bias=.54
	light.directional_shadow_blend_splits=true
	light.directional_shadow_fade_start=.78
	light.light_angular_distance=.45 if light==sun else .65
	add_child(light)

func set_profile(mobile_profile:bool) -> void:
	film.set_shader_parameter("edge_filter", mobile_profile)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if mobile_profile else RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	RenderingServer.directional_shadow_atlas_set_size(1024 if mobile_profile else 2048,true)
	for light in [sun,moon]:
		light.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL if mobile_profile else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		light.directional_shadow_split_1=.12
		light.directional_shadow_split_2=.26
		light.directional_shadow_split_3=.50
	sun.directional_shadow_max_distance=55.0 if mobile_profile else 154.0
	moon.directional_shadow_max_distance=47.0 if mobile_profile else 109.0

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
	var sun_energy:=1.08*smoothstep(-.093,.154,solar.y)*lerpf(.49,1.,daylight)
	var moon_energy:=.52*night*smoothstep(-.09,.31,lunar.y)
	var sun_color:=SOLAR_LOW.lerp(SOLAR_DAY,smoothstep(.07,.47,solar.y)).lerp(SOLAR_EVENING,dusk*.64)
	var sun_shadows:=.94*smoothstep(.012,.34,sun_energy)
	var moon_shadows:=.77*smoothstep(.006,.35,moon_energy)*(1.-smoothstep(.045,.26,sun_energy))
	_set_light(sun,solar,sun_color,sun_energy,sun_shadows,lerpf(2.12,1.55,smoothstep(.03,.54,solar.y)))
	_set_light(moon,lunar,MOONLIGHT,moon_energy,moon_shadows,2.25)
	atmosphere.ambient_light_color=NIGHT_AMBIENT.lerp(CLEAR_AMBIENT,daylight).lerp(DAWN_AMBIENT,dawn*.76).lerp(DUSK_AMBIENT,dusk*.58)
	atmosphere.ambient_light_energy=lerpf(.46,.37,daylight)+.045*dawn+.045*dusk
	atmosphere.fog_light_color=NIGHT_HAZE.lerp(CLEAR_HAZE,daylight).lerp(DAWN_HAZE,dawn*.77).lerp(DUSK_HAZE,dusk*.76)
	atmosphere.fog_light_energy=lerpf(.60,.70,daylight)
	var canopy:=forest_cover*(1.0-smoothstep(8.,175.,clearance))
	var altitude_thinning := lerpf(1., .42, smoothstep(180., 1650., clearance))
	var valley_haze := lerpf(.00036, .00040, daylight) * altitude_thinning
	atmosphere.fog_density = lerpf(valley_haze, .00119, canopy) * (1. + .18*dawn + .07*dusk)
	atmosphere.fog_height_density = .0017 + .0012*dawn
	atmosphere.fog_sun_scatter = .072 + .075*daylight + .078*(dawn+dusk)
	atmosphere.tonemap_exposure=.98-.105*dusk_arena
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
