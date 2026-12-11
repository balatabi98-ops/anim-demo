class_name RagdollPoseBlend
extends SkeletonModifier3D
## Ragdoll-дің соңғы қалпын сақтап, анимацияға біртіндеп ауысады (орнынан тұрғанда).
## Holds a snapshot of the ragdoll pose and fades from it into the animated pose (used for get-up).

## 1 = толық сақталған қалып, 0 = таза анимация. 1 = snapshot, 0 = animation.
var weight := 0.0

var _poses := {} # bone index -> Transform3D (local pose)


func set_snapshot(local_poses: Dictionary) -> void:
	_poses = local_poses


func clear() -> void:
	_poses = {}
	weight = 0.0


func _process_modification_with_delta(_delta: float) -> void:
	var skel := get_skeleton()
	if skel == null or weight <= 0.0 or _poses.is_empty():
		return
	# Жұмсақ қисық: басында баяу, соңында баяу. Smoothstep feels more natural.
	var w := weight * weight * (3.0 - 2.0 * weight)
	for idx in _poses:
		var snap: Transform3D = _poses[idx]
		var anim_rot := skel.get_bone_pose_rotation(idx)
		var anim_pos := skel.get_bone_pose_position(idx)
		skel.set_bone_pose_rotation(idx, anim_rot.slerp(snap.basis.get_rotation_quaternion(), w))
		skel.set_bone_pose_position(idx, anim_pos.lerp(snap.origin, w))
