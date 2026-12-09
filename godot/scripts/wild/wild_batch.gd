extends RefCounted
## One MultiMesh draw batch rebuilt each frame from pooled logic objects.
var mm := MultiMesh.new()
var node := MultiMeshInstance3D.new()
var count := 0
var pad := 1.5
var _lo := Vector3.ZERO
var _hi := Vector3.ZERO

func _init(parent: Node3D, title: String, mesh: Mesh, capacity: int, bounds_pad := 1.5) -> void:
	pad = bounds_pad
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	# The Compatibility renderer multiplies vertex COLOR by the instance colour.
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = capacity
	for i in capacity:
		mm.set_instance_color(i, Color.WHITE)
	mm.visible_instance_count = 0
	node.name = title
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

func begin() -> void:
	count = 0

func push(xf: Transform3D, data: Color) -> void:
	if count >= mm.instance_count:
		return
	mm.set_instance_transform(count, xf)
	mm.set_instance_custom_data(count, data)
	if count == 0:
		_lo = xf.origin
		_hi = xf.origin
	else:
		_lo = _lo.min(xf.origin)
		_hi = _hi.max(xf.origin)
	count += 1

func finish() -> void:
	mm.visible_instance_count = count
	if count > 0:
		mm.custom_aabb = AABB(_lo, _hi - _lo).grow(pad)
