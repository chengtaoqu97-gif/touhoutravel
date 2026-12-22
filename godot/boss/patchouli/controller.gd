extends Node3D
## Original Patchouli character asset. Add to scene before calling load_pose().
## Center at ReaderSeat's world transform and keep the shared actor scale uniform.
## Godot asset forward is +Z, ground is local Y=0.
signal visual_changed(is_seated: bool, lod_tier: int)
signal clip_ended(clip: StringName)

const CastMotion = preload("res://scripts/boss/cast_motion.gd")
const Outline = preload("patchouli_outline.gd")
const CAST_RELEASE_SECONDS: float = 16.0 / 30.0
const FRONT := Vector3(0.0, 0.0, 1.0)

@export var asset_dir: String = "res://boss/patchouli"
@export var outline_near: bool = true
@export var shadows_near: bool = true

var model: Node3D = null
var animation_player: AnimationPlayer = null
var seated: bool = false
var tier: int = -1

func _find_player(scene: Node) -> AnimationPlayer:
	for n in scene.find_children("*", "AnimationPlayer", true, false):
		if n is AnimationPlayer:
			return n as AnimationPlayer
	return null

func _find_skeleton(scene: Node) -> Skeleton3D:
	for n in scene.find_children("*", "Skeleton3D", true, false):
		if n is Skeleton3D:
			return n as Skeleton3D
	return null

func _set_quality() -> void:
	if not is_instance_valid(model):
		return
	if outline_near:
		Outline.enable(model)
	else:
		Outline.disable(model)
	var cast_shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if tier == 0 and shadows_near else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for n in model.find_children("*", "MeshInstance3D", true, false):
		if n is MeshInstance3D:
			(n as MeshInstance3D).cast_shadow = cast_shadow

func set_outline_enabled(enabled: bool) -> void:
	outline_near = enabled
	_set_quality()

func _idle_for(is_seated: bool) -> StringName:
	return &"read_loop" if is_seated else &"idle"

func _normalize_read_loop(player: AnimationPlayer) -> void:
	# Godot's GLTF importer consumes the _loop suffix as a loop hint.
	if player.has_animation(&"read_loop") or not player.has_animation(&"read"):
		return
	var original := player.get_animation_library(&"")
	var local := AnimationLibrary.new()
	for key in original.get_animation_list():
		var k := &"read_loop" if key == &"read" else key
		local.add_animation(k, original.get_animation(key).duplicate() as Animation)
	player.remove_animation_library(&"")
	player.add_animation_library(&"", local)

func load_pose(is_seated: bool, lod_tier: int = 0) -> bool:
	var target_tier := clampi(lod_tier, 0, 1)
	if is_instance_valid(model) and seated == is_seated and tier == target_tier:
		return true
	var previous_clip: StringName = &""
	var previous_time: float = 0.0
	var was_running: bool = false
	if is_instance_valid(animation_player) and seated == is_seated:
		previous_clip = animation_player.assigned_animation
		if animation_player.has_animation(previous_clip):
			previous_time = animation_player.current_animation_position
			was_running = animation_player.is_playing()
	var label := "reading" if is_seated else "standing"
	var path := asset_dir.path_join("%s-lod%d.glb" % [label, target_tier])
	var resource := load(path) as PackedScene
	if resource == null:
		push_error("Patchouli asset missing: %s" % path)
		return false
	var replacement := resource.instantiate() as Node3D
	if replacement == null:
		return false
	var replacement_player := _find_player(replacement)
	var replacement_rig := _find_skeleton(replacement)
	if replacement_player != null and is_seated:
		_normalize_read_loop(replacement_player)
	if replacement_player == null or replacement_rig == null or not replacement_player.has_animation(_idle_for(is_seated)):
		replacement.free()
		push_error("Patchouli asset has no required skin or animation library")
		return false
	if is_instance_valid(model):
		remove_child(model)
		model.queue_free()
	replacement.name = "Seated" if is_seated else "Standing"
	add_child(replacement)
	model = replacement
	animation_player = replacement_player
	seated = is_seated
	tier = target_tier
	_set_quality()
	CastMotion.new().bind(model,replacement_rig,CastMotion.Role.PATCHOULI,animation_player)
	var idle_clip := _idle_for(seated)
	animation_player.get_animation(idle_clip).loop_mode = Animation.LOOP_LINEAR
	animation_player.animation_finished.connect(_on_clip_finished)
	if previous_clip != &"" and animation_player.has_animation(previous_clip):
		animation_player.play(previous_clip, 0.0)
		animation_player.seek(minf(previous_time, animation_player.get_animation(previous_clip).length), true)
		if not was_running:
			animation_player.pause()
	else:
		animation_player.play(idle_clip, 0.0)
		animation_player.advance(0.0)
	visual_changed.emit(seated, tier)
	return true

func play_clip(clip: StringName, blend: float = 0.12) -> bool:
	if not is_instance_valid(animation_player) or not animation_player.has_animation(clip):
		return false
	animation_player.play(clip, maxf(0.0, blend))
	return true

func skeleton() -> Skeleton3D:
	return _find_skeleton(model) if is_instance_valid(model) else null

func detach_chair() -> Node3D:
	# Optional staging prop. Only valid while the seated resource is loaded.
	if not seated or not is_instance_valid(model):
		return null
	var chair := model.find_child("Seat", true, false) as Node3D
	if chair == null:
		return null
	chair.reparent(self, true)
	chair.name = "DetachedChair"
	return chair

func _on_clip_finished(clip: StringName) -> void:
	clip_ended.emit(clip)

