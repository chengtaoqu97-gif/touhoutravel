extends Node3D
## Shared day/night exposure, height haze and tiered lighting, including GLES3.
const Places := preload("res://scripts/env/landscape.gd")
const QUALITY := preload("res://scripts/env/visual_budget.gd")
const Clock = preload("res://scripts/env/day_cycle.gd")
const TAAController := preload("res://scripts/env/taa_controller.gd")
const SKY_SHADER := preload("res://shaders/sky.gdshader")
const CLOUD_NOISE := preload("res://summer_cloud_noise.png")
const SOLAR_DAY:= Color("#fff1da")
const SOLAR_LOW:= Color("#ffc17a")
const SOLAR_EVENING := Color("#ffb481")
const MOONLIGHT := Color("#b6ccf5")
const RIM_DAY := Color("#8cb6ed")
const RIM_DUSK := Color("#c488b8")
const RIM_NIGHT := Color("#4f68a8")
const CLEAR_AMBIENT := Color("#a4c5ef")
const NIGHT_AMBIENT := Color("#8faae0")
const DAWN_AMBIENT := Color("#cdc7de")
const DUSK_AMBIENT := Color("#c8b2de")
const CLEAR_HAZE:= Color("#86a4bd")
const NIGHT_HAZE := Color("#56698b")
const DAWN_HAZE := Color("#ffdbb6")
const DUSK_HAZE := Color("#c6a4b3")

var film := ShaderMaterial.new()
var frame := ColorRect.new()
var taa := TAAController.new()
var cycle := Clock.new()
var sun := DirectionalLight3D.new()
var moon := DirectionalLight3D.new()
var rim := DirectionalLight3D.new()
var atmosphere := Environment.new()
var sky_material := ShaderMaterial.new()

var submersion := 0.
var water_rays := ColorRect.new()
var shafts := ShaderMaterial.new()
var dusk_arena := 0.
var _perf_tier := 0
var limited_shadows := false
var portable := false
var _moon_is_key := false
var _uniform_tick := 1.0
var _stone_weight := 0.0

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
	# True linear-light HDR pipeline with AgX filmic tonemapping & multi-level HDR Bloom.
	# AgX preserves warm peach SSS skin, golden sunflowers, and scarlet velvet without hue skew.
	atmosphere.tonemap_mode = Environment.TONE_MAPPER_AGX
	atmosphere.tonemap_exposure = 1.06
	atmosphere.tonemap_white = 6.0
	atmosphere.adjustment_enabled = true
	atmosphere.adjustment_saturation = 1.095
	atmosphere.adjustment_contrast = 1.072
	atmosphere.adjustment_color_correction = preload("res://shaders/paint_curve.tres")
	atmosphere.glow_enabled = true
	atmosphere.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	atmosphere.set_glow_level(0, 0.0)
	atmosphere.set_glow_level(1, 0.36)
	atmosphere.set_glow_level(2, 0.72)
	atmosphere.set_glow_level(3, 0.88)
	atmosphere.set_glow_level(4, 0.54)
	atmosphere.set_glow_level(5, 0.24)
	atmosphere.glow_bloom = 0.048
	atmosphere.glow_intensity = 0.66
	atmosphere.glow_strength = 0.90
	atmosphere.glow_hdr_threshold = 1.04
	atmosphere.glow_hdr_scale = 1.32
	atmosphere.glow_hdr_luminance_cap = 7.5
	atmosphere.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	atmosphere.fog_height = 27.0
	atmosphere.fog_enabled=true
	atmosphere.fog_sky_affect=.23
	atmosphere.fog_aerial_perspective=.56
	backdrop.environment=atmosphere
	add_child(backdrop)
	_attach_light(sun,"Sun")
	_attach_light(moon,"Moon")
	rim.name="SkyRimFill"
	rim.shadow_enabled=false
	add_child(rim)
	# Only the main viewport gets this final linear post-processing pass.
	var canvas := CanvasLayer.new()
	add_child(canvas)
	canvas.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film.shader = preload("res://shaders/film_finish.gdshader")
	frame.material = film
	add_child(taa)
	taa.setup(get_viewport(), film)
	canvas.add_child(water_rays)
	water_rays.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	water_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shafts.shader = preload("res://shaders/submerged_light.gdshader")
	water_rays.material = shafts
	water_rays.hide()
	set_perf_tier(2 if OS.has_feature("android") else 1)

func update_taa(cam: Camera3D, allow: bool) -> void:
	var mobile_gpu := portable or OS.has_feature("android")
	var enable := allow and frame.visible and _perf_tier == 0 and not mobile_gpu
	taa.step(cam, enable)

func reset_taa() -> void:
	taa.reset_history()

func set_flight_blur(strength: float, center: Vector2 = Vector2(0.5, 0.47), chroma: float = 0.42) -> void:
	film.set_shader_parameter(&"radial_blur", clampf(strength, 0.0, 1.0))
	film.set_shader_parameter(&"radial_center", center)
	film.set_shader_parameter(&"radial_chroma", clampf(chroma, 0.0, 1.0))

func _attach_light(light:DirectionalLight3D, label:String) -> void:
	light.name=label
	light.shadow_bias = 0.022
	light.shadow_normal_bias = 0.28
	light.directional_shadow_blend_splits=true
	light.directional_shadow_fade_start = 0.8
	light.light_angular_distance=.52 if light==sun else .70
	add_child(light)

var _last_shadow_size := -1
var _last_shadow_quality := -1

func _apply_shadow_settings(size: int, quality: int) -> void:
	if _last_shadow_quality != quality:
		_last_shadow_quality = quality
		RenderingServer.directional_soft_shadow_filter_set_quality(quality)
	if _last_shadow_size != size:
		_last_shadow_size = size
		RenderingServer.directional_shadow_atlas_set_size(size, true)

## Performance tier: 0 = High desktop, 1 = Balanced mobile/Web, 2 = Ultra-smooth low-end governor.
func set_perf_tier(tier: int) -> void:
	_perf_tier = clampi(tier, 0, 2)
	_uniform_tick = 1.0
	var is_android := OS.has_feature("android")
	var mobile_gpu := portable or is_android
	var quality_strength: float = [0.92, 0.65, 0.3][_perf_tier] if is_android else QUALITY.STRENGTH[_perf_tier]
	RenderingServer.global_shader_parameter_set("genso_visual_quality", quality_strength)
	# Avoid full-screen hint_screen_texture backbuffer copy + RGBA16F HDR glow mipmap chain
	# on mobile GLES3 GPUs where switching to High can OOM or crash the shader driver.
	frame.visible = _perf_tier < 2 and not mobile_gpu
	film.set_shader_parameter("edge_filter", _perf_tier < 2 and not mobile_gpu)
	film.set_shader_parameter("bloom_boost", 0.36 if (_perf_tier == 0 and not mobile_gpu) else (0.24 if (_perf_tier == 1 and not mobile_gpu) else 0.0))
	if _perf_tier > 0 or mobile_gpu:
		taa.disable()
	atmosphere.glow_enabled = _perf_tier == 0 and not mobile_gpu
	rim.visible = _perf_tier == 0 and not mobile_gpu
	# On Android GLES3, keep shadow atlas size (project.godot 1024) and HARD filter
	# permanently fixed so toggling quality never triggers synchronous PCF shader
	# recompilation or shadow FBO reallocation mid-frame.
	if is_android:
		if _last_shadow_quality != RenderingServer.SHADOW_QUALITY_HARD:
			_last_shadow_quality = RenderingServer.SHADOW_QUALITY_HARD
			RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD)
		for light in [sun, moon]:
			light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = [68.0, 58.0, 46.0][_perf_tier]
		moon.directional_shadow_max_distance = [54.0, 46.0, 38.0][_perf_tier]
		return
	# The handheld budget keeps the same atlas and a single caster pass
	# across all tiers. Near architecture carries its own soft contact tint.
	if portable:
		var q := RenderingServer.SHADOW_QUALITY_HARD if (_perf_tier == 2 or limited_shadows) else RenderingServer.SHADOW_QUALITY_SOFT_LOW
		_apply_shadow_settings(1024, q)
		for light in [sun, moon]:
			light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 50.0 if _perf_tier == 2 else 76.0
		moon.directional_shadow_max_distance = 42.0 if _perf_tier == 2 else 54.0
		return
	match _perf_tier:
		0:
			_apply_shadow_settings(2048, RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
			for light in [sun, moon]:
				light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
				light.directional_shadow_split_1 = .085
				light.directional_shadow_split_2 = .235
				light.directional_shadow_split_3 = .49
			sun.directional_shadow_max_distance = 175.0
			moon.directional_shadow_max_distance = 120.0
		1:
			_apply_shadow_settings(1024, RenderingServer.SHADOW_QUALITY_SOFT_LOW)
			for light in [sun, moon]:
				light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				light.directional_shadow_split_1 = .22
			sun.directional_shadow_max_distance = 96.0
			moon.directional_shadow_max_distance = 68.0
		2:
			_apply_shadow_settings(1024, RenderingServer.SHADOW_QUALITY_HARD)
			for light in [sun, moon]:
				light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun.directional_shadow_max_distance = 52.0
			moon.directional_shadow_max_distance = 42.0

# The flat, tightly spaced stone and wooden courses at the two landmarks
# show diagonal self-shadow bands in the portable shadow atlas. Fade the
# local correction out before reaching open-country terrain or combat.
func _masonry_shadows() -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera: return
	var p := Vector2(camera.global_position.x,camera.global_position.z)
	var temple := 1.-smoothstep(69.,131.,p.distance_to(Places.SHRINE))
	var house := 1.-smoothstep(78.,139.,p.distance_to(Places.Scarlet.ORIGIN+Vector2(0.,Places.Scarlet.CENTER_Z)))
	var weight := maxf(temple,house)
	if is_equal_approx(_stone_weight,weight): return
	_stone_weight=weight
	for light: DirectionalLight3D in [sun,moon]:
		light.shadow_bias = lerpf(0.022, 0.087, weight)
		light.shadow_normal_bias = lerpf(0.28, 1.15, weight)

# Six baked azimuths. The southern arc of the sun has double the resolution.
# Keep all angles continuous at due west and at the east wrap.
static func key_path(axis: Vector3, strength: float) -> Vector4:
	var turn := fposmod(atan2(axis.z, axis.x), TAU) / PI
	var sector := 4. * turn if turn <= 1. else 2. + 2. * turn
	return Vector4(sector, axis.y, strength, 1. - smoothstep(.10, .58, axis.y))

# Reproject after camera motion, even when the clock update is throttled.
func _solar_screen() -> Vector4:
	if _perf_tier != 0 or submersion > 0. or dusk_arena > .01: return Vector4.ZERO
	var eye := get_viewport().get_camera_3d()
	if not eye or cycle.solar.y <= 0. or -eye.global_basis.z.dot(cycle.solar) < .35:
		return Vector4.ZERO
	var size := get_viewport().get_visible_rect().size
	if size.x < 1. or size.y < 1.: return Vector4.ZERO
	var uv := eye.unproject_position(eye.global_position+cycle.solar*100.)/size
	var edge := maxf(absf(uv.x-.5),absf(uv.y-.5))
	var fade := 1.-smoothstep(.42,.5,edge)
	return Vector4(uv.x,uv.y,size.aspect(),fade*smoothstep(.0,.10,cycle.solar.y))

func advance(world_time:float, preview:int, dt:float, forest_cover:float, clearance:float) -> int:
	cycle.update(world_time,preview,dt)
	if frame.visible:
		film.set_shader_parameter("solar_screen",_solar_screen())
	# Continue evaluating the gameplay phase every frame, but avoid sending
	# dozens of near-identical sky/fog/light updates at 90–120 Hz on mobile.
	if (_perf_tier > 0 or portable) and dt > 0.0:
		_uniform_tick += dt
		if _uniform_tick < (1.0/30.0): return cycle.phase
	_uniform_tick = 0.0
	_masonry_shadows()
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
	# Keep the same clock and color progression. A cooler skylight balances the
	# directional warmth without making the authored skin and foliage fluorescent.
	# Keep the narrow golden hour bright without lifting the whole sky.
	var raking := 1.-smoothstep(.13,.61,solar.y)
	var sun_energy:= (1.51 + 0.255 * raking) * smoothstep( - 0.066, 0.151, solar.y) * lerpf(0.52, 1.0, daylight)
	var moon_energy:=.86*night*smoothstep(-.085,.29,lunar.y)
	var sun_color:=SOLAR_LOW.lerp(SOLAR_DAY,smoothstep(.055,.51,solar.y)).lerp(SOLAR_EVENING,dusk*.83)
	var sun_shadows:=.97*smoothstep(.016,.32,sun_energy)
	var moon_shadows:=.88*smoothstep(.008,.32,moon_energy)*(1.-smoothstep(.044,.275,sun_energy))
	# At twilight keep both light colors but transfer only one shadow caster.
	# Hysteresis means brief clock-preview blends cannot thrash the atlas.
	if sun_shadows > moon_shadows+.11: _moon_is_key = false
	elif moon_shadows > sun_shadows+.11: _moon_is_key = true
	_set_light(sun,solar,sun_color,sun_energy,0.0 if _moon_is_key else sun_shadows,lerpf(1.62,1.12,smoothstep(.04,.55,solar.y)))
	_set_light(moon,lunar,MOONLIGHT,moon_energy,moon_shadows if _moon_is_key else 0.0,1.58)
	var key_dir := solar if not _moon_is_key else lunar
	var path_weight := moon_vis*.54 if _moon_is_key else solar_vis*smoothstep(.015,.22,sun_energy)
	RenderingServer.global_shader_parameter_set("genso_key_path",key_path(key_dir,path_weight))
	var rim_dir := Vector3(-key_dir.x, maxf(.22, .52 - key_dir.y * .35), -key_dir.z).normalized()
	var rim_color := RIM_NIGHT.lerp(RIM_DAY, daylight).lerp(RIM_DUSK, maxf(dawn, dusk) * .72)
	if _perf_tier == 0 and not portable and not OS.has_feature("android"):
		_set_light(rim, rim_dir, rim_color, lerpf(.125, .168, daylight) + .054 * maxf(dawn, dusk), 0.0, 1.0)
	else:
		rim.visible = false
	var canopy:=forest_cover*(1.0-smoothstep(4.,160.,clearance))
	atmosphere.ambient_light_color=NIGHT_AMBIENT.lerp(CLEAR_AMBIENT,daylight).lerp(DAWN_AMBIENT,dawn*.78).lerp(DUSK_AMBIENT,dusk*.65)
	# Lift shaded eaves when the sun disappears before moonrise. Strong
	# daylight preserves the contrast of the existing cast shadows.
	var twilight := (1.-smoothstep(.015,.28,solar.y))*maxf(dawn,dusk)
	atmosphere.ambient_light_energy=lerpf(.46,.454,daylight)+.046*dawn+.065*dusk+.063*twilight-.023*canopy
	atmosphere.fog_light_color=NIGHT_HAZE.lerp(CLEAR_HAZE,daylight).lerp(DAWN_HAZE,dawn*.83).lerp(DUSK_HAZE,dusk*.86)
	atmosphere.fog_light_energy = lerpf(0.68, 0.8, daylight)
	var altitude_thinning := lerpf(1., .34, smoothstep(100., 1500., clearance))
	var valley_haze := lerpf(.00030, .000209, daylight) * altitude_thinning
	atmosphere.fog_density = lerpf(valley_haze, .00172, canopy) * (1. + .34*dawn + .19*dusk)
	atmosphere.fog_height_density = .00176 + .0028*dawn + .0014*dusk
	atmosphere.fog_sun_scatter = .13 + daylight*(.29+.34*raking) + .16*(dawn+dusk)
	atmosphere.tonemap_exposure = lerpf(1.04, 0.90, daylight) + 0.024 * dawn + 0.048 * twilight - 0.11 * dusk_arena
	# Water absorbs red first. Reuse the existing depth fog instead of a
	# screen copy or a second viewport on mobile. Reset explicitly on exit.
	atmosphere.fog_sky_affect = .23
	atmosphere.fog_aerial_perspective = .56
	water_rays.visible = submersion>0.
	if submersion>0.:
		var deep := smoothstep(0.,13.,submersion)
		var eye := get_viewport().get_camera_3d()
		if eye:
			var facing := eye.global_basis.inverse()*solar
			var aspect := get_viewport().get_visible_rect().size.aspect()
			shafts.set_shader_parameter("shaft",Vector4(facing.x*.68, daylight*(1.-deep*.73),aspect,deep))
			shafts.set_shader_parameter("scroll",Vector2(-eye.rotation.y*.32,world_time))
		atmosphere.fog_light_color = Color("#226e82").lerp(Color("#0c2c42"),deep)
		atmosphere.fog_density = lerpf(.066,.103,deep)
		atmosphere.fog_height_density = 0.
		atmosphere.fog_sky_affect = 1.
		atmosphere.fog_aerial_perspective = 0.
		atmosphere.fog_light_energy = lerpf(.27,.85,daylight)
		atmosphere.fog_sun_scatter = .04
		atmosphere.ambient_light_color = Color("#7bd4df").lerp(Color("#5a97c7"),deep)
		atmosphere.ambient_light_energy = .45 + daylight*.12
		sun.light_color = sun_color.lerp(Color("#60e4ee"),.51+.39*deep)
		sun.light_energy *= .83-.52*deep
	film.set_shader_parameter("warmth", maxf(dawn,dusk))
	return cycle.phase

func _set_light(light:DirectionalLight3D, direction:Vector3, tint:Color, energy:float, shadows:float, blur:float) -> void:
	var up:=Vector3.FORWARD if absf(direction.y)>.992 else Vector3.UP
	light.look_at(light.global_position-direction,up)
	light.light_color=tint
	light.light_energy=energy
	light.shadow_opacity=shadows
	light.shadow_blur=blur
	# Caster choice is stable across twilight; color still blends continuously.
	light.shadow_enabled=shadows>.001 and not limited_shadows
	light.visible=energy>.001
