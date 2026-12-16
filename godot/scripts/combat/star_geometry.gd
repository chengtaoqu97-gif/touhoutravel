extends RefCounted
# Both bodies use the same watertight topology. Orb normals are smooth; the
# five-point star's alternate shoulders and face normals are stored separately.
# UV.x is the gem's XY morph amount, UV2 stores its octahedral facet normal.
static func _body_ring(i: int, tier: int) -> Vector3:
	if tier == 0: return Vector3.FORWARD
	if tier == 4: return Vector3.BACK
	var z := (tier - 2) * 0.55
	var angle := TAU * i / 10.0
	var radius := sqrt(1.0 - z * z)
	return Vector3(sin(angle) * radius, cos(angle) * radius, z)

static func _star_radius(i: int, p: Vector3) -> float:
	var notch := 1.0 if i % 2 == 0 else 0.46
	return notch * (1.0 - absf(p.z) * 0.28)

static func _body_face(mesh: SurfaceTool, points: PackedVector3Array, weights: Vector3) -> void:
	# SurfaceTool uses Godot's clockwise outside winding.
	var a := points[0] * Vector3(weights.x, weights.x, 0.57)
	var b := points[1] * Vector3(weights.y, weights.y, 0.57)
	var c := points[2] * Vector3(weights.z, weights.z, 0.57)
	var facet := (c - a).cross(b - a).normalized().octahedron_encode()
	for j in 3:
		mesh.set_normal(points[j])
		mesh.set_uv(Vector2(weights[j], 0.0))
		mesh.set_uv2(facet)
		mesh.add_vertex(points[j])

static func _tail_ring(i: int, ring: int) -> Vector3:
	if ring == 3: return Vector3.BACK
	var f := [0.0, 0.32, 0.67]
	var width := [1.0, 0.57, 0.23]
	var angle := TAU * i / 6.0 + ring * 0.17
	var radius: float = width[ring]
	return Vector3(radius * sin(angle), radius * cos(angle), f[ring])

static func _tail_face(mesh: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	# Cross section stays hexagonal; store the facet's outward unit vector.
	var normal := (c - a).cross(b - a)
	normal.z = 0.0
	normal = normal.normalized()
	for p: Vector3 in [a, b, c]:
		mesh.set_normal(normal)
		mesh.set_uv(Vector2(p.z, 1.0))
		mesh.set_uv2(Vector2.ZERO)
		mesh.add_vertex(p)

static func create() -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Tail first so the opaque centre of each shell covers its join.
	for i in 6:
		for ring in 3:
			var a := _tail_ring(i, ring)
			var b := _tail_ring(i + 1, ring)
			var c := _tail_ring(i, ring + 1)
			var d := _tail_ring(i + 1, ring + 1)
			_tail_face(mesh, a, b, c)
			if ring != 2: _tail_face(mesh, b, d, c)
	for i in 10:
		for tier in 4:
			var a := _body_ring(i, tier)
			var b := _body_ring(i + 1, tier)
			var c := _body_ring(i, tier + 1)
			var d := _body_ring(i + 1, tier + 1)
			var w := Vector4(_star_radius(i, a), _star_radius(i + 1, b),
				_star_radius(i, c), _star_radius(i + 1, d))
			if tier != 0: _body_face(mesh, PackedVector3Array([a, b, c]), Vector3(w.x,w.y,w.z))
			if tier != 3: _body_face(mesh, PackedVector3Array([b, d, c]), Vector3(w.y,w.w,w.z))
	return mesh.commit()
