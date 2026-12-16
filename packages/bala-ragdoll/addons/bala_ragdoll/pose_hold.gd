@tool
class_name BalaRagdollPoseHold
extends SkeletonModifier3D
## Holds a captured skeleton pose. Its [member SkeletonModifier3D.influence]
## blends between the animated pose (0) and the held pose (1); BalaRagdoll uses
## it to fade smoothly from the ragdoll back to animation when getting up.

## Global bone poses in skeleton space, indexed by bone id.
var held_global_poses: Array[Transform3D] = []


## Captures the skeleton's current global poses.
func capture() -> void:
	var sk := get_skeleton()
	if not sk:
		return
	held_global_poses.resize(sk.get_bone_count())
	for i in sk.get_bone_count():
		held_global_poses[i] = sk.get_bone_global_pose(i)


## Sets the held poses directly (skeleton space).
func set_global_poses(poses: Array[Transform3D]) -> void:
	held_global_poses = poses.duplicate()


func _process_modification() -> void:
	_apply()


func _process_modification_with_delta(_delta: float) -> void:
	_apply()


func _apply() -> void:
	var sk := get_skeleton()
	if not sk or held_global_poses.size() != sk.get_bone_count():
		return
	# Convert to local poses so parents and children stay consistent.
	for i in sk.get_bone_count():
		var p := sk.get_bone_parent(i)
		var local: Transform3D
		if p == -1:
			local = held_global_poses[i]
		else:
			local = held_global_poses[p].affine_inverse() * held_global_poses[i]
		sk.set_bone_pose_position(i, local.origin)
		sk.set_bone_pose_rotation(i, local.basis.get_rotation_quaternion())
		sk.set_bone_pose_scale(i, local.basis.get_scale())
