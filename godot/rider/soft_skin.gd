@tool
extends EditorScenePostImport
## Bake the extra skin once at import. The source GLB, facial morph targets,
## socket indices and original bind transforms stay intact.
var _rig: Skeleton3D
var _skin: Skin
var _bind: Dictionary = {}

func _post_import(scene: Node) -> Object:
	var body := scene.find_child("身", true, false) as MeshInstance3D
	if body == null or body.skin == null:
		return scene
	_rig = body.get_node(body.skeleton) as Skeleton3D
	if _rig == null or _rig.find_bone("Skirt00.Fr") < 0:
		return scene
	_skin = body.skin
	for i in _skin.get_bind_count():
		_bind[String(_skin.get_bind_name(i))] = i
	for side: String in [".L", ".R"]:
		var sign_x := 1. if side == ".L" else -1.
		var upper := "DEF-upper_arm" + side
		_attach("SoftArm" + side, upper, Vector3(0., .105, 0.))
		_attach("SoftCalf" + side, "DEF-shin" + side, Vector3(0., .145, 0.))
		_attach("Sleeve" + side, upper, Vector3(0., .045, 0.))
		_attach("Cuff" + side, "Sleeve" + side, Vector3(0., .065, 0.))
		_attach("Ribbon" + side, "Bowknot" + side, Vector3(0., .104, 0.))
		var waist := "DEF-spine.002"
		var frame := _rig.get_bone_global_rest(_rig.find_bone(waist))
		_attach("Waist" + side, waist, frame.affine_inverse() * Vector3(.061 * sign_x, 1.04, .012))
	_rig.reset_bone_poses()
	for part in ["身", "衬衫", "外套", "束带", "蝴蝶结", "帽", "裙"]:
		_bake(scene.find_child(part, true, false))
	return scene

func _attach(label: String, parent: String, offset: Vector3) -> void:
	var id := _rig.add_bone(label)
	_rig.set_bone_parent(id, _rig.find_bone(parent))
	_rig.set_bone_rest(id, Transform3D(Basis.IDENTITY, offset))
	_bind[label] = _skin.get_bind_count()
	_skin.add_named_bind(label, _rig.get_bone_global_rest(id).affine_inverse())

# Move a fraction of a parent's original influence to its deform child.
# Keep the strongest four weights (the mobile vertex format) and normalize.
func _split(w: Dictionary, parent: String, child: String, amount: float) -> void:
	var fraction: float = w.get(_bind[parent], 0.) * amount
	if fraction > .0001:
		w[_bind[parent]] -= fraction
		w[_bind[child]] = fraction

func _write_weights(a: Array, i: int, w: Dictionary) -> void:
	var keys := w.keys()
	keys.sort_custom(func(x, y): return w[x] > w[y])
	var sum := 0.
	for k in mini(4, keys.size()):
		sum += w[keys[k]]
	for k in 4:
		a[Mesh.ARRAY_BONES][i*4+k] = keys[k] if k < keys.size() else 0
		a[Mesh.ARRAY_WEIGHTS][i*4+k] = w[keys[k]] / sum if k < keys.size() else 0.

func _weights(a: Array, i: int, part: String, p: Vector3, uv: Vector2) -> void:
	var side := ".L" if p.x > 0. else ".R"
	var w := {}
	for k in range(i*4, i*4+4):
		if a[Mesh.ARRAY_WEIGHTS][k] > .0001:
			w[a[Mesh.ARRAY_BONES][k]] = a[Mesh.ARRAY_WEIGHTS][k]
	var arm := "DEF-upper_arm" + side
	var along := absf(p.x) * .766 - p.y * .643 + .707
	if part == "身":
		_split(w, arm, "SoftArm" + side, .76 * smoothstep(.05,.12,along) * (1.-smoothstep(.14,.19,along)))
		_split(w, "DEF-shin" + side, "SoftCalf" + side, .78 * smoothstep(.18,.32,p.y) * (1.-smoothstep(.36,.464,p.y)))
	if part == "衬衫" and uv.x < .342:
		_split(w, arm, "Sleeve" + side, smoothstep(.005,.089,along))
		_split(w, "Sleeve" + side, "Cuff" + side, smoothstep(.082,.143,along))
	if part == "蝴蝶结":
		_split(w, "Bowknot" + side, "Ribbon" + side, 1.-smoothstep(.813,.93,p.y))
	var waist := smoothstep(.012,.073,absf(p.x)) * (1.-smoothstep(.015,.082,absf(p.y-1.027)))
	_split(w, "DEF-spine.002", "Waist" + side, waist * .7)
	_write_weights(a, i, w)

# Split coarse hat and cloth panels once. Project the midpoint towards the
# two tangent planes, retaining UV splits, hard edges and interpolated skin.
func _mid(a: Array, edges: Dictionary, i: int, j: int) -> int:
	var edge := Vector2i(mini(i,j), maxi(i,j))
	if edges.has(edge): return edges[edge]
	var u: Vector3 = a[Mesh.ARRAY_VERTEX][i]
	var v: Vector3 = a[Mesh.ARRAY_VERTEX][j]
	var n: Vector3 = a[Mesh.ARRAY_NORMAL][i]
	var m: Vector3 = a[Mesh.ARRAY_NORMAL][j]
	var delta := v - u
	var bend := (m * m.dot(delta) - n * n.dot(delta)) * .119
	var index: int = a[Mesh.ARRAY_VERTEX].size()
	edges[edge] = index
	a[Mesh.ARRAY_VERTEX].append((u + v) * .5 + bend.limit_length(.004))
	a[Mesh.ARRAY_NORMAL].append((n+m).normalized())
	a[Mesh.ARRAY_TEX_UV].append((a[Mesh.ARRAY_TEX_UV][i]+a[Mesh.ARRAY_TEX_UV][j])*.5)
	var w := {}
	for end in [i,j]:
		for k in range(end*4, end*4+4):
			var id: int = a[Mesh.ARRAY_BONES][k]
			w[id] = w.get(id, 0.) + a[Mesh.ARRAY_WEIGHTS][k]
	a[Mesh.ARRAY_BONES].resize((index+1)*4)
	a[Mesh.ARRAY_WEIGHTS].resize((index+1)*4)
	_write_weights(a, index, w)
	return index

func _round_panels(a: Array, part: String) -> void:
	var edges := {}
	var faces := PackedInt32Array()
	var old: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for k in range(0, old.size(), 3):
		var x := old[k]
		var y := old[k+1]
		var z := old[k+2]
		var uv: Vector2 = a[Mesh.ARRAY_TEX_UV][x]
		# Only refine the brim, crown and sleeves. Avoid dense lace.
		if (part == "帽" and (uv.x < .5 or (uv.y > .233 and uv.x > .66))) or (part == "衬衫" and uv.x > .342):
			faces.append_array(PackedInt32Array([x,y,z]))
			continue
		var xy := _mid(a, edges, x, y)
		var yz := _mid(a, edges, y, z)
		var zx := _mid(a, edges, z, x)
		faces.append_array(PackedInt32Array([x,xy,zx, xy,y,yz, zx,yz,z, xy,yz,zx]))
	a[Mesh.ARRAY_INDEX] = faces

# Sculpt shallow flutes in bind space. Both petticoat and apron follow the
# same folds. Store their self-shading in vertex colour, not a screen effect.
func _pleat(a: Array, i: int, p: Vector3, uv: Vector2) -> Color:
	var radial := Vector3(p.x, 0., p.z + .021)
	var tangent := Vector3(radial.z, 0., -radial.x).normalized()
	var t := clampf((.98 - p.y) / .50, 0., 1.)
	var phase := atan2(radial.x, radial.z) * 14. + .87 * t + sin(p.x * 13.)
	var fold := cos(phase) + .26 * cos(phase*2.)
	var apron := uv.y < .1
	var radius := t * (.008 if apron else .013)
	var n: Vector3 = a[Mesh.ARRAY_NORMAL][i]
	var slope := (sin(phase) + .52 * sin(phase * 2.)) * radius * 12. / maxf(.08,radial.length())
	a[Mesh.ARRAY_VERTEX][i] = p + radial.normalized() * (radius * fold + (.002 if apron else 0.))
	a[Mesh.ARRAY_NORMAL][i] = (n + tangent * slope * n.dot(radial.normalized())).normalized()
	var occlusion := .86 + .11 * fold * smoothstep(.0,.34,t) + .025 * t
	return Color(occlusion, 1., 1.)

# The apron and lace are open sheets, with no reverse triangles for a
# silhouette pass. Mark their actual free edges for a thin inner stroke.
func _mark_edges(a: Array, colors: PackedColorArray) -> void:
	var faces: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var edges := {}
	for i in range(0, faces.size(), 3):
		for k in 3:
			var x := faces[i+k]
			var y := faces[i+(k+1)%3]
			var edge := Vector2i(mini(x,y), maxi(x,y))
			if edges.has(edge):
				edges.erase(edge)
			else:
				edges[edge] = true
	var boundary := PackedVector3Array()
	for edge: Vector2i in edges:
		for i in [edge.x, edge.y]:
			var point: Vector3 = a[Mesh.ARRAY_VERTEX][i]
			if point.y < .605 or (a[Mesh.ARRAY_TEX_UV][i].y < .1 and point.y < .975):
				boundary.append(point)
	# Approximate distance in bind space for the inset seam. Constant cost
	# on the device, no dependency on camera direction or triangle density.
	for i in colors.size():
		var p: Vector3 = a[Mesh.ARRAY_VERTEX][i]
		if p.y > 1.: continue
		var d2 := .045*.045
		for point in boundary:
			d2 = minf(d2,p.distance_squared_to(point))
		colors[i].g = sqrt(d2) / .045

func _bake(part: MeshInstance3D) -> void:
	var src := part.mesh
	var a := src.surface_get_arrays(0)
	a[Mesh.ARRAY_COLOR] = null
	a[Mesh.ARRAY_TANGENT] = null
	if part.name in [&"帽", &"蝴蝶结", &"衬衫"]:
		_round_panels(a, part.name)
	var colors := PackedColorArray()
	for i in a[Mesh.ARRAY_VERTEX].size():
		var p: Vector3 = a[Mesh.ARRAY_VERTEX][i]
		var uv: Vector2 = a[Mesh.ARRAY_TEX_UV][i]
		if part.name == &"裙":
			colors.append(_pleat(a, i, p, uv))
		elif part.name != &"帽":
			_weights(a, i, part.name, p, uv)
	if not colors.is_empty():
		_mark_edges(a, colors)
		a[Mesh.ARRAY_COLOR] = colors
	var result := ImporterMesh.new()
	result.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, src.surface_get_material(0))
	result.generate_lods(60., 25., [])
	part.mesh = result.get_mesh()
	part.skin = _skin
