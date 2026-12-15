extends Node3D
## Outdoor landmark only. No scene transition, rewards, save keys or combat state.
const Site = preload("res://scripts/env/scarlet_site.gd")
const Volumes = preload("res://scripts/env/tree_volumes.gd")
const MANSION := "res://architecture/scarlet/scarlet_mansion"
const GROUNDS := "res://architecture/scarlet/scarlet_grounds"
const SHOW_FAR := 185.0
const SHOW_NEAR := 165.0
const MISS := Vector4(0.,0.,0.,2.)
const FOUNTAIN := Vector2(0.,32.6)
const FOUNTAIN_RADIUS := 4.08
const FOUNTAIN_RIM := .63
# Coarse static scenery only; allow Marisa to mount, fly over, and walk around
# the estate. Main opening, mansion steps, and lane around the fountain remain open.
const SOLIDS := [
	AABB(Vector3(-35.8,-.1,-15.),Vector3(71.6,3.23,1.45)),
	AABB(Vector3(-38.0,-.1,-12.6),Vector3(1.35,3.23,60.0)),
	AABB(Vector3(36.65,-.1,-12.6),Vector3(1.35,3.23,60.0)),
	AABB(Vector3(-36.4,-.1,48.56),Vector3(32.8,3.19,1.10)),
	AABB(Vector3(3.6,-.1,48.56),Vector3(32.8,3.19,1.10)),
	AABB(Vector3(-4.2,0.,45.66),Vector3(.48,2.70,3.52)),
	AABB(Vector3(3.72,0.,45.66),Vector3(.48,2.70,3.52)),
	AABB(Vector3(-3.52,3.68,44.33),Vector3(7.04,.61,1.05)),
	AABB(Vector3(-26.,0.,-10.9),Vector3(52.,14.,17.9)),
	AABB(Vector3(-11.,14.,-8.7),Vector3(22.,18.2,14.7)),
	AABB(Vector3(-26.,14.,-8.2),Vector3(8.0,20.0,15.2)),
	AABB(Vector3(18.,14.,-8.2),Vector3(8.0,20.0,15.2)),
	AABB(Vector3(-5.0,0.,7.),Vector3(10.0,8.4,4.55)),
	AABB(Vector3(-3.84,1.0,14.08),Vector3(1.0,7.4,1.05)),
	AABB(Vector3(2.84,1.0,14.08),Vector3(1.0,7.4,1.05)),
]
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

func place(anchor: Vector3, camera: Camera3D) -> bool:
	original_anchor = anchor
	view = camera
	position = Vector3(anchor.x,Site.DECK,anchor.z)
	near_view = _read(MANSION+".glb","MansionNear")
	if not near_view: return false
	mesh_bounds = _bounds(near_view)
	if mesh_bounds.size.length_squared()<1.:
		push_error("Scarlet model has no measurable meshes")
		return false
	far_view = _read(MANSION+"_far.glb","MansionFar")
	near_grounds = _read(GROUNDS+".glb","GroundsNear")
	far_grounds = _read(GROUNDS+"_far.glb","GroundsFar")
	if not near_grounds or not far_grounds:
		_build_fallback_ground()
	_update_lod()
	set_process(far_view!=null or far_grounds!=null)
	return true

func _read(path: String, label: String) -> Node3D:
	if not ResourceLoader.exists(path): return null
	var packed := load(path) as PackedScene
	if not packed: return null
	var scene := packed.instantiate() as Node3D
	if not scene: return null
	scene.name = label
	add_child(scene)
	# Static landmarks reflect in the lake's detailed mirror (layer 4).
	for node: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		node.layers |= 4
	return scene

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
	var center := Vector2(0.,17.5)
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

func walk_height(world_position: Vector3) -> float:
	var p := world_position-position
	# Six shallow treads, matched to the GLB's modeled front stair.
	if p.z>=10.72 and p.z<=18.41 and absf(p.x)<5.33:
		var tread := 0
		while tread<6 and p.z<=18.43-.48*tread and absf(p.x)<5.33-.175*tread:
			tread+=1
		return Site.DECK+float(tread)*.18
	return Site.DECK

func blocks(world_position: Vector3) -> bool:
	var p := world_position-position
	if absf(p.x)>40. or p.z< -17. or p.z>52. or p.y>42.: return false
	for solid: AABB in SOLIDS:
		if solid.has_point(p): return true
	return p.y<FOUNTAIN_RIM and Vector2(p.x,p.z).distance_squared_to(FOUNTAIN)<FOUNTAIN_RADIUS*FOUNTAIN_RADIUS

func contact(a: Vector3,b: Vector3,radius: float) -> Vector4:
	# The usual flight loop stays fast outside this landmark, including far
	# from the mansion anywhere else on the continuous atlas.
	if minf(a.x,b.x)>position.x+40. or maxf(a.x,b.x)<position.x-40. or minf(a.z,b.z)>position.z+52. or maxf(a.z,b.z)<position.z-17.:
		return MISS
	var p := a-position
	var d := b-a
	var best := MISS
	for solid: AABB in SOLIDS:
		var hit := _box_contact(p,d,solid.grow(radius))
		if hit.w < best.w:
			best = hit
	var offset := Vector2(p.x,p.z)-FOUNTAIN
	var t := Volumes.quadratic_entry(Vector3(offset.x,0.,offset.y),Vector3(d.x,0.,d.z),FOUNTAIN_RADIUS+radius)
	if t < best.w and t<=1. and p.y+d.y*t < FOUNTAIN_RIM+radius:
		var normal := (offset+Vector2(d.x,d.z)*t).normalized()
		best = Vector4(normal.x,0.,normal.y,t)
	if d.y<0. and p.y>=FOUNTAIN_RIM+radius:
		var top := (FOUNTAIN_RIM+radius-p.y)/d.y
		if top<best.w and top<=1. and (offset+Vector2(d.x,d.z)*top).length_squared() < pow(FOUNTAIN_RADIUS+radius,2.):
			best=Vector4(0.,1.,0.,top)
	return best

func _box_contact(p: Vector3,d: Vector3,box: AABB) -> Vector4:
	var earliest := 0.
	var latest := 1.
	var normal := Vector3.ZERO
	var hi := box.end
	for axis in 3:
		if absf(d[axis])<1e-6:
			if p[axis]<box.position[axis] or p[axis]>hi[axis]:
				return MISS
			continue
		var t0 := (box.position[axis]-p[axis])/d[axis]
		var t1 := (hi[axis]-p[axis])/d[axis]
		var t := minf(t0,t1)
		if t>=earliest:
			earliest=t
			normal=Vector3.ZERO
			normal[axis]=-signf(d[axis])
		latest=minf(latest,maxf(t0,t1))
		if earliest>latest: return MISS
	# A migrated save within a new obstacle can move out instead of sticking.
	return MISS if normal==Vector3.ZERO else Vector4(normal.x,normal.y,normal.z,earliest)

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
