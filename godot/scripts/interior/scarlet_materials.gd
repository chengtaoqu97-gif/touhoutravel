extends Node3D
## Reversible finish pass on the three imported architectural roots only.
## Original meshes, materials, stairs, navigation, painting and dial are unchanged.
## MultiMesh modules have private, shallow geometry copies only for re-binding.
const Clock = preload("res://scripts/env/day_cycle.gd")
const Finish = preload("res://scripts/interior/stone_and_velvet.gdshader")
const Cabinet = preload("res://scripts/interior/carved_wood.gdshader")
const Leather = preload("res://scripts/interior/reading_room.gdshader")
const Glass = preload("res://scripts/interior/opal_and_lancets.gdshader")
const Quarry = preload("res://architecture/scarlet_interior/finishes/quarry.png")
const Loom = preload("res://architecture/scarlet_interior/finishes/loom.png")
const FIELDS := [
	"res://architecture/scarlet_interior/finishes/vestibule.png",
	"res://architecture/scarlet_interior/finishes/oculus.png",
	"res://architecture/scarlet_interior/finishes/banquet.png"
]
const RECT := [
	Vector4(-28,-42,48,48), Vector4(-36,-36,72,72), Vector4(-24,-48,48,96)
]
const FLOOR := {
	"Honed violet ashlar": 0,
	"Foyer • honed Botticino and rose calcite": 1,
	"Nocturne calcite": 2,
	"Scottish scarlet and gilt wool": 3,
}
const PANEL := {
	"French walnut figure": 0,
	"Textured rose brocade": 1,
	"Painted relief, linen and bookcloth": 2,
	"Engraved antiqued brass": 3,
	"Foyer • woven crimson silk damask": 4,
}
const GLAZE := {
	"Amber crystal": 1,
	"Warm opal flame": 1,
	"Moonstone glass": 2,
	"Ruby fanlight and tracery": 3,
}
var _id := 0
var _field: Texture2D
var _palette := {}
var _floor: Array[ShaderMaterial] = []
var _visit: Node
var _last_step := Vector3.INF
var _last_clock := -1.
var _day := -1.

func _ready() -> void:
	var owner_room := get_parent()
	_id = 1 if owner_room.has_node("ReaderSeat") else (2 if owner_room.has_node("Clock") else 0)
	_field = load(FIELDS[_id]) as Texture2D
	for part: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		var module := str(part.name) in ["Stacks","Bindings","PlaceSetting","Pillars","Arcade","Lustre","Sconce"]
		if not module and part.name in ["VaultRibs","Rail"]: continue
		# The annex assembler consumes module meshes, not per-node overrides.
		# Duplicate each modified module once, before any instances are built.
		if module: part.mesh = part.mesh.duplicate(false) as Mesh
		for slot in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(slot) as StandardMaterial3D
			if source == null: continue
			var mat := _finish(source,part.name)
			if mat == null: continue
			if module: part.mesh.surface_set_material(slot,mat)
			else: part.set_surface_override_material(slot,mat)
	_visit = get_viewport().get_parent()
	if _visit == null or not _visit.has_method("set_clock") or not _visit.has_method("enter_annex"):
		set_process(false)
	else:
		_process(0.)

func _finish(source: StandardMaterial3D, piece: StringName) -> ShaderMaterial:
	var key := source.resource_name
	var books := piece in ["Bindings","Stacks"]
	var fixture := piece in ["Lustre","Sconce"]
	if not fixture and key == "Moonstone glass": return null
	if not books and not FLOOR.has(key) and not PANEL.has(key) and not GLAZE.has(key): return null
	var slot := str(piece)+":"+key if books or fixture else key
	if _palette.has(slot): return _palette[slot]
	var mat := ShaderMaterial.new()
	mat.resource_name = "Scarlet finish: "+slot
	var pigment := source.albedo_texture
	var role: int
	if books:
		mat.shader = Leather
		role = 1 if piece == "Bindings" else (0 if key == "Gilt book backs" else 2)
		pigment = load("res://architecture/scarlet_interior/finishes/bindings.png") as Texture2D
	elif fixture or GLAZE.has(key):
		mat.shader = Glass
		role = GLAZE.get(key,0)
	elif FLOOR.has(key):
		mat.shader = Finish
		role = FLOOR[key]
		if role == 3: pigment = Loom
		_floor.append(mat)
	else:
		mat.shader = Cabinet
		role = PANEL[key]
		if role == 0 or (_id == 1 and role == 2): _floor.append(mat)
		if role == 1: pigment = Loom
	mat.set_shader_parameter("role",role)
	mat.set_shader_parameter("room",_id)
	mat.set_shader_parameter("plan",RECT[_id])
	mat.set_shader_parameter("field",_field)
	mat.set_shader_parameter("quarry",Quarry)
	if pigment != null: mat.set_shader_parameter("pigment",pigment)
	_palette[slot] = mat
	return mat

func _process(_dt: float) -> void:
	# Only the active room is in the tree. A shader-space footprint on the
	# walking surfaces follows the original capsule, including stairs. No decals.
	var walker := _visit.get("walker") as Node3D
	var rider := _visit.get("rider") as Node3D
	if walker and walker.is_inside_tree():
		var pos := walker.global_position if rider and rider.visible else Vector3(0,-999,0)
		if pos != _last_step:
			for mat in _floor: mat.set_shader_parameter("step_at",pos)
			_last_step = pos
	var t: float = fposmod(_visit.get("clock"), Clock.SECONDS)
	if _last_clock >= 0. and absf(_last_clock - t) < .4: return
	_last_clock = t
	var day: float = Clock._tones_at(t).x
	if absf(day-_day) < .004: return
	_day = day
	for mat: ShaderMaterial in _palette.values(): mat.set_shader_parameter("daylight",day)
