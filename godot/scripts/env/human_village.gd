extends Node3D



const SURFACE:= preload("res://shaders/village_surfaces.gdshader")
const PATINA:= preload("res://atlas_brush.png")
const Site = preload("res://scripts/env/village_site.gd")
const Colliders = preload("res://scripts/env/village_collision.gd")

const MODEL_NEAR:= "res://architecture/village/human_village.scn"
const MODEL_FAR:= "res://architecture/village/human_village_far.scn"

const SHOW_FAR:= 360.0
const SHOW_NEAR:= 325.0

const FINISH_MAP:= {
	"Kawara tile": 0,
	"Aged keyaki timber": 1,
	"Shikkui lime plaster": 2,
	"Ishigaki cut granite": 3,
	"Vermilion and fabric": 4,
	"Patina bronze": 5,
	"Shoji and glass": 6,
	"Chochin lantern glow": 7,
}

var residents := preload("res://scripts/env/villagers.gd").new()
var _colliders:= Colliders.new()
var near_view: Node3D
var far_view: Node3D
var view: Camera3D
var mesh_bounds:= AABB()
var lantern_lights: Array[OmniLight3D] = []
var _old_far:= false
var _canal: MeshInstance3D
var _distant: MeshInstance3D
var _switch_m := 375.
var _clock:= 0.0
var _finish: ShaderMaterial
var _craft_range := 52.
var _extents: PackedVector3Array
var _facades: Dictionary = {}
var _waiting: Array[int] = []
var _last_eye := Vector3.INF

func place(camera: Camera3D, low_cost: bool = false) -> bool:
	view = camera
	position = Vector3(Site.ORIGIN.x, Site.DECK, Site.ORIGIN.y)
	near_view = _read(MODEL_NEAR, "HumanVillageNear", true)
	if not near_view:
		return false
	mesh_bounds = _bounds(near_view)
	if mesh_bounds.size.length_squared() < 1.0:
		push_error("Human Village model has no measurable meshes")
		return false
	far_view = _read(MODEL_FAR, "HumanVillageFar", false)
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://shaders/canal.gdshader")
	finish.set_shader_parameter("brush", PATINA)
	finish.set_shader_parameter("timber",preload("res://shrine_timber.webp"))
	finish.set_shader_parameter("granite",preload("res://shrine_granite.webp"))
	finish.set_shader_parameter("glaze",preload("res://shrine_clay.webp"))
	finish.set_shader_parameter("banks",preload("res://architecture/village/banks.png"))
	finish.set_shader_parameter("street_light",preload("res://architecture/village/street_light.png"))
	_finish = finish
	# Scaled exterior meshes from Chaotic Pendulum, Gensokyo 3D, 02-Human-Village.
	# Keep the bridge LOD independent of the town. It extends 350 m south.
	if low_cost:
		_switch_m = 235.
		_craft_range = 32.
	for tier in 3:
		var quarter := MeshInstance3D.new()
		quarter.name = ["Canal","CanalDetail","CanalDistant"][tier]
		quarter.mesh = load("res://architecture/village/canal%d.res" % tier)
		quarter.material_override = finish
		quarter.layers |= 4
		if tier == 0:
			_canal = quarter
		elif tier == 2:
			_distant = quarter
			_extents = quarter.mesh.get_meta("craft_extents")
			_distant.visible = false
			_distant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			quarter.visibility_range_end = 178. if low_cost else 206.
			quarter.visibility_range_end_margin = 8.
			quarter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(quarter)
	var willow := MeshInstance3D.new()
	var leaves := ShaderMaterial.new()
	leaves.shader = preload("res://shaders/canal_willow.gdshader")
	leaves.set_shader_parameter("strand",preload("res://willow_strand.png"))
	willow.name = "DroopingWillows"
	willow.mesh = load("res://architecture/village/willows.res")
	willow.layers |= 4
	willow.material_override = leaves
	willow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_canal.add_child(willow)
	_colliders.configure()
	add_child(residents)
	_setup_night_lights(low_cost)
	_update_lod()
	set_process(true)
	return true

func _read(path: String, label: String, upgrade_materials: bool) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var packed:= load(path) as PackedScene
	if not packed:
		return null
	var scene:= packed.instantiate() as Node3D
	if not scene:
		return null
	scene.name = label
	add_child(scene)
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):

		node.layers |= 4
		if upgrade_materials:
			_apply_village_shaders(node)
		else:
			_apply_far_shaders(node)
	return scene

func _pigment_for(kind: int) -> Texture2D:
	match kind:
		0, 2:
			return preload("res://shrine_clay.webp")
		1, 4:
			return preload("res://shrine_timber.webp")
		_:
			return preload("res://shrine_granite.webp")

func _apply_village_shaders(node: MeshInstance3D) -> void:
	if not node.mesh:
		return
	var probes:= preload("res://canopy_probes.png")
	for i in node.mesh.get_surface_count():
		var src:= node.get_active_material(i)
		var key:= src.resource_name if src else ""
		var kind: int = FINISH_MAP.get(key, clampi(i, 0, 7))
		var mat:= ShaderMaterial.new()
		mat.shader = SURFACE
		mat.set_shader_parameter("finish", kind)
		mat.set_shader_parameter("ground_y", Site.DECK)
		mat.set_shader_parameter("village_origin", Site.ORIGIN)
		mat.set_shader_parameter("pigment", _pigment_for(kind))
		mat.set_shader_parameter("patina", PATINA)
		mat.set_shader_parameter("canopy_probes", probes)
		node.set_surface_override_material(i, mat)

func _apply_far_shaders(node: MeshInstance3D) -> void:
	if not node.mesh:
		return
	var far_kinds:= [0, 2, 4, 7]
	var probes:= preload("res://canopy_probes.png")
	for i in node.mesh.get_surface_count():
		var kind: int = far_kinds[clampi(i, 0, far_kinds.size() - 1)]
		var mat:= ShaderMaterial.new()
		mat.shader = SURFACE
		mat.set_shader_parameter("finish", kind)
		mat.set_shader_parameter("ground_y", Site.DECK)
		mat.set_shader_parameter("village_origin", Site.ORIGIN)
		mat.set_shader_parameter("pigment", _pigment_for(kind))
		mat.set_shader_parameter("patina", PATINA)
		mat.set_shader_parameter("canopy_probes", probes)
		node.set_surface_override_material(i, mat)

func _setup_night_lights(low_cost: bool) -> void:
	lantern_lights.clear()
	var spots:= [
		Vector3(3.84, 3.6, 8.0),
		Vector3(140.0, Site.IZAKAYA_DECK - Site.DECK + 3.2, -92.5),
		Vector3(-25., 3.4, 5.),
		Vector3(13., 3.5, 26.),
		Vector3(0.0, 4.6, 98.0),
		Vector3(0.0, Site.BRIDGE_CROWN_Y - Site.DECK + 3.0, 351.0),
		Vector3(16.5, 3.3, -18.5),
		Vector3(-11.5, 3.2, -23.0),
	]
	var count:= 3 if low_cost else spots.size()
	for i in count:
		var light:= OmniLight3D.new()
		light.position = spots[i]
		light.light_color = Color("#ff9d52") if i != 1 else Color("#ff763b")
		light.omni_range = 16.5 if i == 1 else 14.0
		light.omni_attenuation = 1.65
		light.shadow_enabled = false
		light.visible = false
		add_child(light)
		lantern_lights.append(light)

func set_lantern_glow(glow: float) -> void:
	var vis:= glow > 0.004 and not _old_far
	for i in lantern_lights.size():
		var l:= lantern_lights[i]
		l.visible = vis
		l.light_energy = glow * (1.15 if i == 1 else 0.92)

func _bounds(root: Node3D) -> AABB:
	var inv:= global_transform.affine_inverse()
	var result:= AABB()
	var any:= false
	for child: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if not child.mesh:
			continue
		var b:= (inv * child.global_transform) * child.get_aabb()
		result = result.merge(b) if any else b
		any = true
	return result

func walk_height(world_position: Vector3) -> float:
	return _colliders.walk_height(world_position)

func blocks(world_position: Vector3) -> bool:
	return _colliders.contains(world_position - global_position)

func contact(a: Vector3, b: Vector3, radius: float) -> Vector4:
	return _colliders.sweep(a - global_position, b - a, radius)

# Spatial cells share a single material. Retain a margin to avoid reloading a
# shop every time the player crosses an alley; prime the nearest accents first.
func _queue_craft() -> void:
	var eye := to_local(view.global_position)
	if _last_eye.distance_squared_to(eye)<4.: return
	if _last_eye.is_finite() and _last_eye.length_squared()>62500. and eye.length_squared()>62500.:
		_last_eye = eye
		return
	_last_eye = eye
	_waiting.clear()
	var distances := PackedFloat32Array()
	distances.resize(_extents.size())
	for i in _extents.size():
		var bound := _extents[i]
		var distance := eye.distance_to(Vector3(bound.x,3.,bound.z))-bound.y
		distances[i] = distance
		if _facades.has(i):
			if distance > _craft_range+18.:
				_facades[i].queue_free()
				_facades.erase(i)
		elif distance < _craft_range:
			_waiting.append(i)
	_waiting.sort_custom(func(a:int,b:int)->bool: return distances[a]>distances[b])

func _load_craft() -> void:
	if _waiting.is_empty(): return
	var index: int = _waiting.pop_back()
	var piece := MeshInstance3D.new()
	piece.mesh = load("res://architecture/village/craft/block%02d.res"%index)
	piece.layers |= 4
	piece.material_override = _finish
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_canal.add_child(piece)
	_facades[index] = piece

func _process(dt: float) -> void:
	_load_craft()
	_clock += dt
	if _clock < 0.2:
		return
	_clock = 0.0
	_update_lod()

func _update_lod() -> void:
	if not is_instance_valid(view):
		return
	_queue_craft()
	var threshold:= SHOW_NEAR if _old_far else SHOW_FAR
	var d_plaza:= view.global_position.distance_squared_to(global_position + Vector3(0.0, 6.0, 0.0))
	var canal_threshold := _switch_m - (25. if _distant.visible else 0.)
	_distant.visible = d_plaza > canal_threshold * canal_threshold
	_canal.visible = not _distant.visible
	var d_bridge:= view.global_position.distance_squared_to(global_position + Vector3(0.0, -10.0, 351.0))
	var d_izakaya:= view.global_position.distance_squared_to(global_position + Vector3(140.0, -2.0, -92.0))
	var min_d2:= minf(d_plaza, minf(d_bridge, d_izakaya))
	_old_far = min_d2 > threshold * threshold
	if far_view:
		far_view.visible = _old_far
		near_view.visible = not _old_far
