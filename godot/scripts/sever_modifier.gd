class_name SeverModifier
extends SkeletonModifier3D
## Runs after the animation each frame and shrinks severed bones to nothing (or partially, while regrowing).

var scales := {}  # bone index -> 0..1


func set_scale_of(bone: int, s: float) -> void:
	if s >= 0.999:
		scales.erase(bone)
	else:
		scales[bone] = s


func _process_modification() -> void:
	_apply()


func _process_modification_with_delta(_delta: float) -> void:
	_apply()


func _apply() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for b: int in scales:
		sk.set_bone_pose_scale(b, Vector3.ONE * maxf(scales[b], 0.0001))
