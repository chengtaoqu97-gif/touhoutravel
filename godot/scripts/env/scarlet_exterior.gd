extends Node3D
## Outdoor landmark only. No scene transition, rewards, save keys or combat state.
const SURFACE := preload("res://shaders/scarlet_surfaces.gdshader")
const WASH := preload("res://atlas_brush.png")
const COAT := {"Ox-blood brick":0, "Crimson scale tiles":1, "Ashlar plinth":2,
	"Lawn":3, "Pale gravel":4, "Ruby stained glass":5, "Gate brick":6,
	"Clipped hedge":7, "Limestone and iron":8}
const Site = preload("res://scripts/env/scarlet_site.gd")
const Colliders = preload("res://scripts/env/scarlet_collision.gd")
const Motion = preload("res://scripts/env/scarlet_motion.gd")
const MANSION := "res://architecture/scarlet/scarlet_mansion"
const GROUNDS := "res://architecture/scarlet/scarlet_grounds"
# Near-distance grows with view scale, to keep the same projected screen area
# rather than making the red arch and clock lose details too close.
const SHOW_FAR := 185.0*Site.SPAN
const SHOW_NEAR := 165.0*Site.SPAN
var _colliders := Colliders.new()
var motion: Node3D
var near_view: Node3D
var far_view: Node3D
var near_grounds: Node3D
var far_grounds: Node3D
var view: Camera3D
var mesh_bounds := AABB()
var support_top := Site.DECK
var original_anchor := Vector3.ZERO
var _old_far := false
var _clock := 0.
var _brick: StandardMaterial3D

func place(anchor: Vector3, camera: Camera3D) -> bool:
	original_anchor = anchor
	view = camera
	position = Vector3(anchor.x,Site.DECK,anchor.z)
	near_view = _read(MANSION+".glb","MansionNear",Site.MANSION_SCALE)
	if not near_view: return false
	mesh_bounds = _bounds(near_view)
	if mesh_bounds.size.length_squared()<1.:
		push_error("Scarlet model has no measurable meshes")
		return false
	far_view = _read(MANSION+"_far.glb","MansionFar",Site.MANSION_SCALE)
	near_grounds = _read(GROUNDS+".glb","GroundsNear",Site.GROUNDS_SCALE)
	far_grounds = _read(GROUNDS+"_far.glb","GroundsFar",Site.GROUNDS_SCALE)
	if not near_grounds or not far_grounds:
		_build_fallback_ground()
	_colliders.configure(Site.MANSION_SCALE,Site.GROUNDS_SCALE)
	motion=Motion.new()
	motion.name="ExteriorMotion"
	add_child(motion)
	motion.setup(Site.MANSION_SCALE,Site.GROUNDS_SCALE)
	_update_lod()
	set_process(far_view!=null or far_grounds!=null)
	return true

func _read(path: String, label: String, factor: Vector3) -> Node3D:
	if not ResourceLoader.exists(path): return null
	var packed := load(path) as PackedScene
	if not packed: return null
	var scene := packed.instantiate() as Node3D
	if not scene: return null
	scene.name = label
	scene.scale=factor
	add_child(scene)
	# Static landmarks reflect in the lake's detailed mirror (layer 4).
	for node: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		node.layers |= 4
		if label == "MansionNear" or label == "GroundsNear":
			_finish_surfaces(node)
	return scene

func _finish_surfaces(node: MeshInstance3D) -> void:
	if not node.mesh: return
	for i in node.mesh.get_surface_count():
		var source := node.get_active_material(i) as StandardMaterial3D
		if not source: continue
		var key := source.resource_name
		if not COAT.has(key): continue
		var kind: int = COAT[key]
		# Reuse the house's brickwork on the perimeter of the same estate,
		# compensating for the courtyard export's different vertical scale.
		if kind == 0: _brick = source
		if kind == 6 and _brick: source = _brick
		if kind != 8 and not source.albedo_texture: continue
		if kind <= 2 and not source.normal_texture: continue
		var coat := ShaderMaterial.new()
		coat.shader = SURFACE
		coat.set_shader_parameter("finish",kind)
		coat.set_shader_parameter("ground_y",Site.DECK)
		if kind == 8:
			coat.set_shader_parameter("pigment",preload("res://shrine_granite.webp"))
		else:
			coat.set_shader_parameter("pigment",source.albedo_texture)
		coat.set_shader_parameter("patina",WASH)
		if kind == 3: coat.set_shader_parameter("grit",preload("res://terrain_grass.webp"))
		if kind == 4: coat.set_shader_parameter("grit",preload("res://terrain_gravel.webp"))
		if kind <= 2: coat.set_shader_parameter("relief",source.normal_texture)
		node.set_surface_override_material(i,coat)

func _bounds(root: Node3D) -> AABB:
	var inverse := global_transform.affine_inverse()
	var result := AABB()
	var any := false
	for child: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if not child.mesh: continue
		var bounds := (inverse * child.global_transform) * child.get_aabb()
		result = result.merge(bounds) if any else bounds
		any = true
	return result

func _material(tint: String, tile: Texture2D) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(tint)
	paint.albedo_texture = tile
	paint.roughness = .91
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return paint

func _surface(label: String, vertices: PackedVector3Array, indices: PackedInt32Array,
		uvs: PackedVector2Array, paint: Material) -> MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(paint)
	for i in indices:
		surface.set_uv(uvs[i])
		surface.add_vertex(vertices[i])
	surface.generate_normals()
	surface.index()
	var piece := MeshInstance3D.new()
	piece.name = label
	piece.mesh = surface.commit()
	piece.layers = 4
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)
	return piece

func _build_fallback_ground() -> void:
	var boundary := Site.footprint()
	var center := Vector2(0.,Site.CENTER_Z)
	var inner := PackedVector3Array([Vector3(0.,0.,center.y)])
	var inner_uv := PackedVector2Array([center*.23])
	var inner_indices := PackedInt32Array()
	for i in boundary.size():
		var pt := boundary[i]
		inner.append(Vector3(pt.x,0.,pt.y))
		inner_uv.append(pt*.23)
		inner_indices.append_array(PackedInt32Array([0,i+1,(i+1)%boundary.size()+1]))
	_surface("LevelCourtyardDeck",inner,inner_indices,inner_uv,
		_material("849073",preload("res://terrain_grass.webp")))

func set_world_time(seconds: float) -> void:
	if is_instance_valid(motion):
		motion.set_world_time(seconds)

func walk_height(world_position: Vector3) -> float:
	# Exact stair envelope from the visible six treads and their nosing. The
	# world itself remains unscaled; only author-space distances are converted.
	var p := (world_position-global_position)/Site.MANSION_SCALE
	if p.z>=10.72 and p.z<=18.43 and absf(p.x)<5.33:
		var tread := 0
		while tread<6 and p.z<=18.43-.48*tread and absf(p.x)<5.33-.175*tread:
			tread+=1
		return Site.DECK+float(tread)*.18*Site.MANSION_SCALE.y
	return Site.DECK

func blocks(world_position: Vector3) -> bool:
	return _colliders.contains(world_position-global_position)

func contact(a: Vector3,b: Vector3,radius: float) -> Vector4:
	return _colliders.sweep(a-global_position,b-a,radius)

func _process(dt: float) -> void:
	_clock += dt
	if _clock < .18: return
	_clock = 0.
	_update_lod()

func _update_lod() -> void:
	if not is_instance_valid(view): return
	var center := global_position+Vector3.UP*(mesh_bounds.size.y*.38)
	var threshold := SHOW_NEAR if _old_far else SHOW_FAR
	_old_far = view.global_position.distance_squared_to(center)>threshold*threshold
	if far_view:
		far_view.visible = _old_far
		near_view.visible = not _old_far
	if near_grounds and far_grounds:
		far_grounds.visible = _old_far
		near_grounds.visible = not _old_far
	if is_instance_valid(motion):
		motion.set_near_detail(not _old_far)
