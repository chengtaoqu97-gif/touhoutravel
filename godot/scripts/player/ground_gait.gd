extends Resource
## One in-place cycle. Values are in the imported skeleton's right-handed model space.
enum Track { PELVIS, SPINE, HEAD, SHIFT, LEFT_ANKLE, LEFT_FOOT, LEFT_ARM, LEFT_FOREARM,
	RIGHT_ANKLE, RIGHT_FOOT, RIGHT_ARM, RIGHT_FOREARM, COUNT }
@export var cycle_distance: float
@export var support_fraction: float
@export var right_contact: float
@export var samples: PackedVector3Array

func sample(phase: float, result: PackedVector3Array) -> void:
	var count := samples.size() / Track.COUNT
	var at := fposmod(phase, 1.0) * count
	var frame := floori(at)
	var next := ((frame + 1) % count) * Track.COUNT
	var mix_weight := at - frame
	for track in Track.COUNT:
		result[track] = samples[frame * Track.COUNT + track].lerp(samples[next + track], mix_weight)
