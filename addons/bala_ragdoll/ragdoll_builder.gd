@tool
class_name BalaRagdollBuilder
extends RefCounted
## Generates a [PhysicalBoneSimulator3D] with [PhysicalBone3D] nodes, collision
## shapes, masses and joint limits for a [Skeleton3D].
##
## Humanoid rigs get anatomically sized bodies and joints (hinge knees and
## elbows, cone shoulders/hips/spine). Other rigs (animals, creatures, ropes)
## get a generic capsule-per-bone chain. Can be used in the editor (the nodes
## are saved in the scene) or at runtime.

enum Detail {
	FULL,   ## 15 bodies: hips, torso, head, upper/lower arm, hand, upper/lower leg, foot.
	MEDIUM, ## 11 bodies: hands and feet are merged into the forearm and shin.
	LOW,    ## 9 bodies: one body per arm, best for many ragdolls on mobile.
}

const MIN_SWING := 30.0
const MIN_TWIST := 25.0
const SIMULATOR_NAME := "BalaRagdollSimulator"

## Relative masses (Dempster / Winter body segment tables).
const _MASS := {
	"hips": 0.142, "spine_low": 0.139, "spine_high": 0.216, "head": 0.081,
	"upper_arm": 0.028, "lower_arm": 0.016, "hand": 0.006,
	"upper_leg": 0.100, "lower_leg": 0.0465, "foot": 0.0145,
}

## Default build settings. Any key can be overridden in the [code]settings[/code] Dictionary.
static func default_settings() -> Dictionary:
	return {
		"detail": Detail.MEDIUM,
		"total_mass": 70.0,         # kg
		"thickness": 1.0,           # multiplies every collision radius / width
		"joint_looseness": 1.0,     # multiplies every joint limit
		"collision_layer": 1,
		"collision_mask": 1,
		"friction": 0.8,
		"bounce": 0.0,
		"linear_damp": 0.1,
		"angular_damp": 1.0,
		"overrides": {},            # role -> bone name, see BalaRagdollBoneMap.ROLES
		"knee_elbow_flex_sign": 1.0,
	}


## Builds the ragdoll and returns the new simulator (already added to [param skeleton]).
## When [param scene_owner] is set (editor use), every created node gets it as owner so it is saved.
static func build(skeleton: Skeleton3D, settings: Dictionary = {}, scene_owner: Node = null) -> PhysicalBoneSimulator3D:
	var cfg := default_settings()
	cfg.merge(settings, true)
	if skeleton.get_bone_count() == 0:
		push_error("BalaRagdollBuilder: skeleton '%s' has no bones" % skeleton.name)
		return null

	var map := BalaRagdollBoneMap.detect(skeleton, cfg.overrides)
	var parts: Array
	if BalaRagdollBoneMap.is_humanoid(map):
		parts = _humanoid_parts(skeleton, map, cfg)
	else:
		push_warning("BalaRagdollBuilder: '%s' does not look like a humanoid, building a generic bone chain ragdoll. Found:\n%s" % [skeleton.name, BalaRagdollBoneMap.describe(skeleton, map)])
		parts = _generic_parts(skeleton, cfg)
	if parts.is_empty():
		push_error("BalaRagdollBuilder: no bones usable for a ragdoll in '%s'" % skeleton.name)
		return null

	# Masses: compress the ratio between light and heavy bodies a little (frac^0.6),
	# solvers are much more stable when neighbouring masses are within ~1:10.
	var sum := 0.0
	for p in parts:
		p.w = pow(p.frac, 0.6)
		sum += p.w

	var world_scale := _skeleton_scale(skeleton)
	var sim := PhysicalBoneSimulator3D.new()
	sim.name = SIMULATOR_NAME
	skeleton.add_child(sim)
	if scene_owner:
		sim.owner = scene_owner
		_make_editable(skeleton, scene_owner)

	for p in parts:
		var bone: int = p.bone
		var frame: Transform3D = p.frame   # orthonormal, in "scaled skeleton space"
		var pb := PhysicalBone3D.new()
		pb.name = "Physical Bone " + skeleton.get_bone_name(bone)
		var unscaled := Transform3D(frame.basis.scaled(Vector3.ONE / world_scale), frame.origin / world_scale)
		# Bone rest is in skeleton space; body_offset is relative to the bone.
		var body_offset := skeleton.get_bone_global_rest(bone).affine_inverse() * unscaled
		sim.add_child(pb)
		pb.bone_name = skeleton.get_bone_name(bone)
		pb.body_offset = body_offset
		pb.mass = maxf(0.05, cfg.total_mass * p.w / sum)
		pb.friction = cfg.friction
		pb.bounce = cfg.bounce
		pb.linear_damp = cfg.linear_damp
		pb.angular_damp = cfg.angular_damp
		pb.collision_layer = cfg.collision_layer
		pb.collision_mask = cfg.collision_mask
		pb.set_meta(&"bala_role", p.role)
		if scene_owner:
			pb.owner = scene_owner
		for s in p.shapes:
			var cs := CollisionShape3D.new()
			cs.name = "CollisionShape3D" if p.shapes.size() == 1 else "Shape_" + str(s.name)
			cs.shape = s.shape
			cs.transform = frame.affine_inverse() * (s.xform as Transform3D)
			pb.add_child(cs)
			if scene_owner:
				cs.owner = scene_owner
		_apply_joint(pb, p.joint, frame, skeleton, bone, world_scale)
	return sim


## Removes every PhysicalBoneSimulator3D (and legacy PhysicalBone3D) under [param skeleton].
## A skeleton inside an instanced model (.glb, .tscn) only keeps added children
## when that instance has "Editable Children" on, so it is switched on.
static func _make_editable(skeleton: Node, scene_owner: Node) -> void:
	var n := skeleton.owner
	while n and n != scene_owner and scene_owner.is_ancestor_of(n):
		if not scene_owner.is_editable_instance(n):
			scene_owner.set_editable_instance(n, true)
		n = n.owner


static func clear(skeleton: Skeleton3D) -> void:
	for c in skeleton.get_children():
		if c is PhysicalBoneSimulator3D or c is PhysicalBone3D:
			skeleton.remove_child(c)
			c.queue_free()


## Re-creates every joint so that its neutral pose is the skeleton REST pose,
## whatever pose the character was in when the bones entered the tree.
static func rebase_joints_to_rest(sim: PhysicalBoneSimulator3D) -> void:
	var skeleton := sim.get_skeleton()
	if not skeleton:
		return
	var bones := get_physical_bones(sim)
	var sk_xf := skeleton.global_transform
	for pb in bones:
		var id := pb.get_bone_id()
		if id == -1:
			continue
		pb.global_transform = (sk_xf * skeleton.get_bone_global_rest(id) * pb.body_offset).orthonormalized()
	for pb in bones:
		var jt := pb.joint_type
		if jt == PhysicalBone3D.JOINT_TYPE_NONE:
			continue
		var params := {}
		for prop in pb.get_property_list():
			if String(prop.name).begins_with("joint_constraints/"):
				params[prop.name] = pb.get(prop.name)
		var off := pb.joint_offset
		pb.joint_type = PhysicalBone3D.JOINT_TYPE_NONE
		pb.joint_type = jt
		pb.joint_offset = off
		for k in params:
			pb.set(k, params[k])


static func get_physical_bones(sim: Node) -> Array[PhysicalBone3D]:
	var out: Array[PhysicalBone3D] = []
	for c in sim.get_children():
		if c is PhysicalBone3D:
			out.append(c)
	return out


# ------------------------------------------------------------------ humanoid

static func _humanoid_parts(sk: Skeleton3D, map: Dictionary, cfg: Dictionary) -> Array:
	var s := _skeleton_scale(sk)
	var P := func(bone: int) -> Vector3: return sk.get_bone_global_rest(bone).origin * s
	var detail: int = cfg.detail
	# A two-piece spine looked nicer but the light middle piece made the solver
	# tear joints apart in some hard falls, so the torso is one body.
	var split_spine: bool = cfg.get("split_spine", false)
	var thick: float = cfg.thickness
	var loose: float = cfg.joint_looseness

	var hips: int = map.hips
	var head: int = map.head
	var spine: Array = map.spine
	var hips_p: Vector3 = P.call(hips)
	var head_p: Vector3 = P.call(head)
	var up := (head_p - hips_p).normalized()
	var lateral: Vector3 = P.call(map.l_upper_leg) - P.call(map.r_upper_leg)
	var hip_width := lateral.length()
	lateral = (lateral - up * lateral.dot(up)).normalized()
	var forward := lateral.cross(up).normalized()
	var foot_p: Vector3 = P.call(map.l_foot) if map.l_foot != -1 else P.call(map.l_lower_leg) - up * (P.call(map.l_upper_leg) - P.call(map.l_lower_leg)).length()
	var height := maxf((head_p - foot_p).dot(up) * 1.17, 0.01)
	var shoulder_width: float = (P.call(map.l_upper_arm) - P.call(map.r_upper_arm)).length()
	var neck_p: Vector3 = P.call(map.neck) if map.neck != -1 else head_p

	var parts := []
	var mk := func(role: String, bone: int, a: Vector3, b: Vector3, frac: float) -> Dictionary:
		return {"role": role, "bone": bone, "a": a, "b": b, "frame": _frame(a, b, forward, up), "frac": frac, "shapes": [], "joint": {}}

	# Pelvis ---------------------------------------------------------------
	var legs_mid: Vector3 = (P.call(map.l_upper_leg) + P.call(map.r_upper_leg)) * 0.5
	var spine_start: Vector3 = P.call(spine[0]) if not spine.is_empty() else hips_p + up * height * 0.06
	var pelvis_h := maxf((spine_start - legs_mid).dot(up) * 1.3, height * 0.08)
	var pelvis_center: Vector3 = (legs_mid + spine_start) * 0.5
	var hip_part: Dictionary = mk.call("hips", hips, pelvis_center - up * pelvis_h * 0.5, pelvis_center + up * pelvis_h * 0.5, _MASS.hips)
	var pw := maxf(hip_width * 1.75, height * 0.12) * thick
	hip_part.shapes.append(_box_shape("pelvis", hip_part.frame, Vector3(pw, pelvis_h, pw * 0.62)))
	hip_part.joint = {"type": PhysicalBone3D.JOINT_TYPE_NONE}
	parts.append(hip_part)

	# Torso ----------------------------------------------------------------
	var torso_top := neck_p
	if not spine.is_empty():
		var segments := []
		if split_spine and spine.size() >= 2:
			var mid := int(ceil(spine.size() / 2.0))
			segments.append({"bone": spine[0], "a": P.call(spine[0]), "b": P.call(spine[mid]), "frac": _MASS.spine_low, "w": 0.8, "swing": 25.0, "twist": 20.0})
			segments.append({"bone": spine[mid], "a": P.call(spine[mid]), "b": torso_top, "frac": _MASS.spine_high, "w": 0.95, "swing": 20.0, "twist": 15.0})
		else:
			segments.append({"bone": spine[0], "a": P.call(spine[0]), "b": torso_top, "frac": _MASS.spine_low + _MASS.spine_high, "w": 0.9, "swing": 30.0, "twist": 25.0})
		for seg in segments:
			var part: Dictionary = mk.call("spine", seg.bone, seg.a, seg.b, seg.frac)
			var len := maxf((seg.b - seg.a).length(), 0.01)
			var w := maxf(shoulder_width * seg.w, height * 0.12) * thick
			part.shapes.append(_box_shape("torso", part.frame, Vector3(w, len, w * 0.6)))
			part.joint = _cone(seg.swing * loose, seg.twist * loose)
			parts.append(part)
	else:
		# No spine bones: stretch the pelvis up to the neck.
		hip_part.frac += _MASS.spine_low + _MASS.spine_high

	# Head -----------------------------------------------------------------
	var head_dir := (head_p - neck_p).normalized() if neck_p.distance_to(head_p) > 0.001 else up
	var head_len := height * 0.13
	for c in sk.get_bone_children(head):
		var d: float = (P.call(c) - head_p).dot(head_dir)
		if d > height * 0.08 and d < height * 0.25:
			head_len = d
	var head_part: Dictionary = mk.call("head", head, head_p, head_p + head_dir * head_len, _MASS.head)
	var sphere := SphereShape3D.new()
	sphere.radius = head_len * 0.5 * thick
	head_part.shapes.append({"name": "head", "shape": sphere, "xform": Transform3D(head_part.frame.basis, head_p + head_dir * head_len * 0.5)})
	head_part.joint = _cone(35.0 * loose, 45.0 * loose)
	parts.append(head_part)

	# Arms and legs --------------------------------------------------------
	var flex_sign: float = cfg.knee_elbow_flex_sign
	for side in ["l", "r"]:
		var ua: int = map[side + "_upper_arm"]
		var la: int = map[side + "_lower_arm"]
		var hand: int = map[side + "_hand"]
		var ua_p: Vector3 = P.call(ua)
		var la_p: Vector3 = P.call(la) if la != -1 else ua_p + (ua_p - P.call(sk.get_bone_parent(ua))).normalized() * height * 0.16
		var hand_p: Vector3 = P.call(hand) if hand != -1 else la_p + (la_p - ua_p).normalized() * height * 0.15
		var fore_dir := (hand_p - la_p).normalized()
		var hand_tip: Vector3 = hand_p + fore_dir * (hand_p - la_p).length() * 0.6

		if detail == Detail.LOW or la == -1:
			var arm: Dictionary = mk.call("upper_arm", ua, ua_p, hand_tip, _MASS.upper_arm + _MASS.lower_arm + _MASS.hand)
			_add_capsule(arm, "upper_arm", ua_p, la_p, 0.19 * thick)
			_add_capsule(arm, "lower_arm", la_p, hand_tip, 0.12 * thick)
			arm.joint = _cone(80.0 * loose, 60.0 * loose)
			parts.append(arm)
		else:
			var upper: Dictionary = mk.call("upper_arm", ua, ua_p, la_p, _MASS.upper_arm)
			_add_capsule(upper, "upper_arm", ua_p, la_p, 0.19 * thick)
			upper.joint = _cone(80.0 * loose, 60.0 * loose)
			parts.append(upper)
			var full := detail == Detail.FULL and hand != -1
			var lower: Dictionary = mk.call("lower_arm", la, la_p, hand_p, _MASS.lower_arm + (0.0 if full else _MASS.hand))
			_add_capsule(lower, "lower_arm", la_p, hand_p, 0.16 * thick)
			if not full:
				_add_capsule(lower, "hand", hand_p, hand_tip, 0.25 * thick)
			lower.joint = _hinge(la_p - ua_p, fore_dir, forward, up, -5.0, 140.0 * minf(loose, 1.1), flex_sign)
			parts.append(lower)
			if full:
				var hp: Dictionary = mk.call("hand", hand, hand_p, hand_tip, _MASS.hand)
				_add_capsule(hp, "hand", hand_p, hand_tip, 0.3 * thick)
				hp.joint = _cone(60.0 * loose, 45.0 * loose)
				parts.append(hp)

		var ul: int = map[side + "_upper_leg"]
		var ll: int = map[side + "_lower_leg"]
		var foot: int = map[side + "_foot"]
		var toes: int = map[side + "_toes"]
		var ul_p: Vector3 = P.call(ul)
		var ll_p: Vector3 = P.call(ll)
		var foot_pt: Vector3 = P.call(foot) if foot != -1 else ll_p + (ll_p - ul_p).normalized() * (ll_p - ul_p).length() * 0.95
		var toe_pt: Vector3
		if toes != -1:
			toe_pt = P.call(toes)
			toe_pt += (toe_pt - foot_pt).normalized() * height * 0.035
		else:
			var ground := foot_pt - up * foot_pt.dot(up) + up * (foot_p.dot(up) * 0.25)
			toe_pt = ground + forward * height * 0.1
		var thigh: Dictionary = mk.call("upper_leg", ul, ul_p, ll_p, _MASS.upper_leg)
		_add_capsule(thigh, "upper_leg", ul_p, ll_p, 0.17 * thick)
		thigh.joint = _cone(65.0 * loose, 25.0 * loose)
		parts.append(thigh)

		var full_foot := detail == Detail.FULL and foot != -1
		var shin: Dictionary = mk.call("lower_leg", ll, ll_p, foot_pt, _MASS.lower_leg + (0.0 if full_foot else _MASS.foot))
		_add_capsule(shin, "lower_leg", ll_p, foot_pt, 0.13 * thick)
		var foot_frame := _frame(foot_pt, toe_pt, up, forward)
		var foot_len := (toe_pt - foot_pt).length()
		var foot_size := Vector3(height * 0.055 * thick, foot_len * 1.1, height * 0.045 * thick)
		var foot_xf := Transform3D(foot_frame.basis, (foot_pt + toe_pt) * 0.5 - up * height * 0.01)
		if not full_foot:
			var bs := BoxShape3D.new()
			bs.size = foot_size
			shin.shapes.append({"name": "foot", "shape": bs, "xform": foot_xf})
		shin.joint = _hinge(ll_p - ul_p, (foot_pt - ll_p).normalized(), -forward, up, -5.0, 140.0 * minf(loose, 1.1), flex_sign)
		parts.append(shin)
		if full_foot:
			var fp := {"role": "foot", "bone": foot, "frame": foot_frame, "frac": _MASS.foot, "shapes": [], "joint": {}}
			var bs2 := BoxShape3D.new()
			bs2.size = foot_size
			fp.shapes.append({"name": "foot", "shape": bs2, "xform": foot_xf})
			# Ankle as a hinge: small cone limits are unstable in the physics solvers.
			fp.joint = _hinge(foot_pt - ll_p, (toe_pt - foot_pt).normalized(), up, up, -35.0 * minf(loose, 1.5), 35.0 * minf(loose, 1.5), 1.0)
			parts.append(fp)

	# Parents must be created before children (joints look up their parent body).
	parts.sort_custom(func(a, b): return _depth(sk, a.bone) < _depth(sk, b.bone))
	return parts


# ------------------------------------------------------------------ generic

static func _generic_parts(sk: Skeleton3D, cfg: Dictionary) -> Array:
	var s := _skeleton_scale(sk)
	var parts := []
	var thick: float = cfg.thickness
	var loose: float = cfg.joint_looseness
	var first := true
	for i in sk.get_bone_count():
		if BalaRagdollBoneMap._is_skipped(sk.get_bone_name(i)):
			continue
		var kids := sk.get_bone_children(i)
		var a := sk.get_bone_global_rest(i).origin * s
		var b := Vector3.INF
		for c in kids:
			if not BalaRagdollBoneMap._is_skipped(sk.get_bone_name(c)):
				b = sk.get_bone_global_rest(c).origin * s
				break
		if b == Vector3.INF:
			if kids.is_empty():
				continue
			b = sk.get_bone_global_rest(kids[0]).origin * s
		var len := a.distance_to(b)
		if len < 0.001:
			continue
		var p := {"role": "generic", "bone": i, "frame": _frame(a, b, Vector3.FORWARD, Vector3.UP), "frac": len, "shapes": [], "joint": {}}
		_add_capsule(p, "bone", a, b, 0.2 * thick)
		p.joint = {"type": PhysicalBone3D.JOINT_TYPE_NONE} if first else _cone(35.0 * loose, 20.0 * loose)
		first = false
		parts.append(p)
	parts.sort_custom(func(x, y): return _depth(sk, x.bone) < _depth(sk, y.bone))
	return parts


# ------------------------------------------------------------------ helpers

static func _skeleton_scale(sk: Skeleton3D) -> float:
	if not sk.is_inside_tree():
		return 1.0
	var sc := sk.global_transform.basis.get_scale()
	if absf(sc.x - sc.y) > 0.01 * sc.x or absf(sc.x - sc.z) > 0.01 * sc.x:
		push_warning("BalaRagdollBuilder: skeleton has non-uniform scale %s, the ragdoll may look wrong" % sc)
	return maxf((absf(sc.x) + absf(sc.y) + absf(sc.z)) / 3.0, 0.0001)


static func _depth(sk: Skeleton3D, bone: int) -> int:
	var d := 0
	var p := sk.get_bone_parent(bone)
	while p != -1:
		d += 1
		p = sk.get_bone_parent(p)
	return d


## Orthonormal frame centred on segment a->b, Y along the segment, Z towards [param ref].
static func _frame(a: Vector3, b: Vector3, ref: Vector3, alt_ref: Vector3) -> Transform3D:
	var y := (b - a)
	if y.length() < 0.0001:
		y = Vector3.UP
	y = y.normalized()
	var r := ref if absf(ref.normalized().dot(y)) < 0.9 else alt_ref
	var z := (r - y * r.dot(y)).normalized()
	var x := y.cross(z).normalized()
	return Transform3D(Basis(x, y, z), (a + b) * 0.5)


static func _box_shape(n: String, frame: Transform3D, size: Vector3) -> Dictionary:
	var bs := BoxShape3D.new()
	bs.size = size
	return {"name": n, "shape": bs, "xform": frame}


## Adds a capsule from a to b to [param part]; radius is a fraction of the segment length.
static func _add_capsule(part: Dictionary, n: String, a: Vector3, b: Vector3, radius_ratio: float) -> void:
	var len := maxf(a.distance_to(b), 0.01)
	var cap := CapsuleShape3D.new()
	cap.radius = maxf(len * radius_ratio, 0.005)
	cap.height = maxf(len, cap.radius * 2.0 + 0.001)
	var f := _frame(a, b, part.frame.basis.z, part.frame.basis.x)
	part.shapes.append({"name": n, "shape": cap, "xform": f})


static func _cone(swing_deg: float, twist_deg: float) -> Dictionary:
	# Very tight cone limits make GodotPhysics jitter and blow up, so keep a floor.
	return {"type": PhysicalBone3D.JOINT_TYPE_CONE, "swing": clampf(swing_deg, MIN_SWING, 175.0), "twist": clampf(twist_deg, MIN_TWIST, 175.0)}


## Hinge whose positive rotation moves the child segment from [param dir] towards [param flex_towards].
static func _hinge(parent_dir: Vector3, dir: Vector3, flex_towards: Vector3, up: Vector3, lower: float, upper: float, flex_sign: float) -> Dictionary:
	# Godot's hinge measures its angle the opposite way round, hence flex x dir.
	var axis := flex_towards.normalized().cross(dir.normalized())
	if axis.length() < 0.2:
		axis = flex_towards.normalized().cross(parent_dir.normalized())
	if axis.length() < 0.2:
		axis = up.cross(dir.normalized())
	return {"type": PhysicalBone3D.JOINT_TYPE_HINGE, "axis": axis.normalized() * flex_sign, "lower": lower, "upper": upper}


static func _apply_joint(pb: PhysicalBone3D, j: Dictionary, frame: Transform3D, sk: Skeleton3D, bone: int, world_scale: float) -> void:
	var t: int = j.get("type", PhysicalBone3D.JOINT_TYPE_NONE)
	pb.joint_type = t
	if t == PhysicalBone3D.JOINT_TYPE_NONE:
		return
	var origin := sk.get_bone_global_rest(bone).origin * world_scale
	var basis: Basis
	if t == PhysicalBone3D.JOINT_TYPE_HINGE:
		var z: Vector3 = j.axis
		var xdir := frame.basis.y
		var x := (xdir - z * xdir.dot(z)).normalized()
		basis = Basis(x, z.cross(x).normalized(), z)
	else:
		# Cone twist: X is the twist axis, along the bone.
		var x := frame.basis.y
		var yref := frame.basis.z
		var y := (yref - x * yref.dot(x)).normalized()
		basis = Basis(x, y, x.cross(y).normalized())
	# joint_offset is relative to the body; the engine pins its origin to the bone origin.
	pb.joint_offset = frame.affine_inverse() * Transform3D(basis, origin)
	match t:
		PhysicalBone3D.JOINT_TYPE_CONE:
			pb.set("joint_constraints/swing_span", j.swing)
			pb.set("joint_constraints/twist_span", j.twist)
			pb.set("joint_constraints/softness", 0.8)
			pb.set("joint_constraints/relaxation", 1.0)
		PhysicalBone3D.JOINT_TYPE_HINGE:
			pb.set("joint_constraints/angular_limit_enabled", true)
			pb.set("joint_constraints/angular_limit_lower", j.lower)
			pb.set("joint_constraints/angular_limit_upper", j.upper)
