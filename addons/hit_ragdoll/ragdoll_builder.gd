class_name RagdollBuilder
extends RefCounted
## Skeleton3D үшін PhysicalBoneSimulator3D мен PhysicalBone3D денелерін кодпен жасайды.
## Builds a PhysicalBoneSimulator3D + PhysicalBone3D bodies for any Skeleton3D from its rest pose.
##
## Әр сүйектің пішіні сүйектің ұзындығынан шығады (капсула, тұлғаға қорап, басқа шар).
## Shapes come from bone lengths: capsules for limbs, boxes for the torso, a sphere for leaf bones.
## Тізе мен шынтақ – hinge, қалғаны – cone буын. Knees/elbows are hinges, the rest cone-twist.

## Hinge (бір осьті) буын болатын сүйек аттарындағы сөздер. Name keywords for hinge joints.
var hinge_keywords := PackedStringArray(["LowerLeg", "Shin", "Calf", "Knee", "LowerArm", "Forearm", "Elbow"])
## Аяқ сүйектерін тану сөздері (буын шектеуі үшін). Keywords that mark leg bones.
var leg_keywords := PackedStringArray(["Leg", "Thigh", "Shin", "Calf", "Knee"])
## Иық/қол сүйектері. Keywords that mark arm bones.
var arm_keywords := PackedStringArray(["Arm", "Shoulder", "Elbow", "Forearm"])
## Бас пен мойын. Head and neck keywords.
var head_keywords := PackedStringArray(["Head", "Neck"])

## Сүйек аты -> радиус (метр). Optional radius overrides per bone.
var radius_overrides: Dictionary = {}
## Барлық денелердің жалпы массасы (кг). Total ragdoll mass in kg.
var total_mass := 65.0
var collision_layer := 4
var collision_mask := 1
## Hinge буынның бүгілу шегі (градус). Hinge bend range, degrees.
var hinge_bend_limit := 140.0
## Тізе мен шынтақ қай бағытта бүгіледі: модель X осі бойынша +1 немесе -1.
## Bend sign around the model X axis for knees (+1) and elbows (-1) in a +Z-facing rig.
var knee_bend_sign := 1.0
var elbow_bend_sign := -1.0


## Симуляторды skeleton ішіне қосады (skeleton сахнада болуы керек).
## Adds the simulator under [param skeleton], which must be inside the tree.
## bones бос болса, сүйектер автоматты таңдалады. Empty [param bones] = automatic choice.
func build(skeleton: Skeleton3D, bones: PackedStringArray = PackedStringArray()) -> PhysicalBoneSimulator3D:
	var sim := PhysicalBoneSimulator3D.new()
	sim.name = "PhysicalBoneSimulator3D"
	skeleton.add_child(sim)
	var chosen := bones if not bones.is_empty() else _auto_bones(skeleton)
	var specs: Array[Dictionary] = []
	var volume_sum := 0.0
	for bone_name in chosen:
		var idx := skeleton.find_bone(bone_name)
		if idx < 0:
			push_warning("HitRagdoll: bone '%s' not found" % bone_name)
			continue
		var spec := _shape_spec(skeleton, idx)
		specs.append(spec)
		volume_sum += spec.volume
	# Денелер сүйектердің тыныштық (rest) қалпында тұрады, буындар сол қалыпқа байланады.
	# Bodies start at the rest pose, so joint limits are measured from rest.
	var skel_xf := skeleton.global_transform
	for spec in specs:
		var pb := PhysicalBone3D.new()
		pb.name = "Physical_" + String(spec.name).replace(".", "_")
		pb.bone_name = spec.name
		pb.collision_layer = collision_layer
		pb.collision_mask = collision_mask
		pb.mass = maxf(total_mass * spec.volume / maxf(volume_sum, 0.0001), 0.5)
		pb.friction = 0.8
		pb.linear_damp = 0.15
		pb.angular_damp = 1.2
		pb.body_offset = spec.body_offset
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		cs.shape = spec.shape
		cs.transform = spec.shape_xf
		pb.add_child(cs)
		sim.add_child(pb)
		pb.global_transform = skel_xf * spec.rest_global * spec.body_offset
		# Буынды дене орнына қойылғаннан кейін бекітеміз. Set the joint after placing the body.
		_setup_joint(skeleton, pb, spec)
	return sim


func _has_kw(bone_name: String, kws: PackedStringArray) -> bool:
	for k in kws:
		if bone_name.containsn(k):
			return true
	return false


func _auto_bones(skeleton: Skeleton3D) -> PackedStringArray:
	var out := PackedStringArray()
	for i in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(i)
		var kids := skeleton.get_bone_children(i)
		if kids.is_empty():
			if n.containsn("Head"):
				out.append(n)
			continue
		if n.containsn("Hand") or n.containsn("Foot") or n.containsn("Finger") or n.containsn("Toe"):
			continue
		var main := _main_child(skeleton, i)
		if skeleton.get_bone_rest(main).origin.length() >= 0.06 or skeleton.get_bone_parent(i) < 0:
			out.append(n)
	return out


## Сүйектің негізгі баласы: тұлғада жоғары қарайтыны. Main child: the most "up" one.
func _main_child(skeleton: Skeleton3D, idx: int) -> int:
	var kids := skeleton.get_bone_children(idx)
	var best := kids[0]
	var best_score := -INF
	for k in kids:
		var o := skeleton.get_bone_rest(k).origin
		var score := o.normalized().y + o.length() * 0.01
		if score > best_score:
			best_score = score
			best = k
	return best


func _shape_spec(skeleton: Skeleton3D, idx: int) -> Dictionary:
	var n := skeleton.get_bone_name(idx)
	var rest_global := skeleton.get_bone_global_rest(idx)
	var kids := skeleton.get_bone_children(idx)
	var dir := Vector3.UP
	var length := 0.0
	var lateral := 0.0
	if kids.is_empty():
		var parent := skeleton.get_bone_parent(idx)
		if parent >= 0:
			dir = skeleton.get_bone_rest(idx).origin.normalized()
		if dir.length_squared() < 0.5:
			dir = Vector3.UP
		length = 0.0
	else:
		var main := _main_child(skeleton, idx)
		var o := skeleton.get_bone_rest(main).origin
		length = o.length()
		dir = o / maxf(length, 0.0001)
		for k in kids:
			if k == main:
				continue
			var ko := skeleton.get_bone_rest(k).origin
			lateral = maxf(lateral, (ko - dir * ko.dot(dir)).length())

	var spec := {"name": n, "rest_global": rest_global, "dir": dir, "length": length}
	var shape: Shape3D
	var center := Vector3.ZERO
	var volume := 0.0
	var radius: float = radius_overrides.get(n, -1.0)
	if kids.is_empty():
		if radius <= 0.0:
			radius = 0.1
		var s := SphereShape3D.new()
		s.radius = radius
		shape = s
		center = dir * radius * 0.9
		length = radius * 2.0
		volume = 4.18879 * radius * radius * radius
	elif lateral > 0.05:
		# Тұлға: жамбас пен кеуде қорап. Torso pieces (hips, chest) become boxes.
		var w := lateral * 2.0 * 0.95
		var h := maxf(length, 0.16)
		var d := w * 0.55 if radius <= 0.0 else radius * 2.0
		var b := BoxShape3D.new()
		b.size = Vector3(w, h, d)
		shape = b
		center = dir * length * 0.5
		volume = w * h * d
	else:
		if radius <= 0.0:
			radius = clampf(length * 0.2, 0.035, 0.12)
		var c := CapsuleShape3D.new()
		c.radius = radius
		c.height = maxf(length, radius * 2.0 + 0.01)
		shape = c
		center = dir * length * 0.5
		volume = PI * radius * radius * c.height
	spec.shape = shape
	spec.volume = volume
	spec.length = length
	# Дененің осі сүйек бағытымен (Y) сәйкес. Body Y axis follows the bone.
	var basis := _basis_y_along(dir)
	spec.body_offset = Transform3D(basis, center)
	spec.shape_xf = Transform3D()
	return spec


## Y осі dir бағытына қарайтын базис. Basis whose Y axis points along dir.
func _basis_y_along(dir: Vector3) -> Basis:
	var y := dir.normalized()
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x := ref.cross(y).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)


func _setup_joint(skeleton: Skeleton3D, pb: PhysicalBone3D, spec: Dictionary) -> void:
	var idx := skeleton.find_bone(spec.name)
	if skeleton.get_bone_parent(idx) < 0:
		pb.joint_type = PhysicalBone3D.JOINT_TYPE_NONE
		return
	var n: String = spec.name
	# Буын сүйектің басында (bone origin). Joint sits at the bone head.
	var body: Transform3D = spec.body_offset
	var joint_pos_body := body.affine_inverse() * Vector3.ZERO
	if _has_kw(n, hinge_keywords):
		# Hinge осі = Z. Біз оны сүйектің бүйір (X) осіне қоямыз. Hinge axis (Z) = bone-space X.
		# joint_offset алдымен, joint_type кейін: түрін бергенде буын қайта құрылады.
		# Set joint_offset first: assigning joint_type rebuilds the joint.
		var j_bone := Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0))
		pb.joint_offset = Transform3D(body.basis.inverse() * j_bone, joint_pos_body)
		pb.joint_type = PhysicalBone3D.JOINT_TYPE_HINGE
		var sign := knee_bend_sign if _has_kw(n, leg_keywords) else elbow_bend_sign
		# Hinge бұрышы модельдің X бұрышына қарсы таңбамен өлшенеді (тексерілген).
		# The joint angle runs opposite to the bone's X rotation (measured), so limits flip.
		var lo := -hinge_bend_limit if sign > 0.0 else 0.0
		var hi := 0.0 if sign > 0.0 else hinge_bend_limit
		pb.set("joint_constraints/angular_limit_enabled", true)
		pb.set("joint_constraints/angular_limit_lower", lo - 3.0)
		pb.set("joint_constraints/angular_limit_upper", hi + 3.0)
	else:
		# Cone осі = X. Оны сүйек бағытына қоямыз. Twist axis (X) along the bone.
		var dir: Vector3 = spec.dir
		var y := _basis_y_along(dir)
		var j_bone := Basis(dir, y.z, y.x) # X = dir
		pb.joint_offset = Transform3D(body.basis.inverse() * j_bone, joint_pos_body)
		pb.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
		var swing := 35.0
		var twist := 20.0
		if _has_kw(n, head_keywords):
			swing = 35.0
			twist = 30.0
		elif _has_kw(n, arm_keywords):
			swing = 75.0
			twist = 35.0
		elif _has_kw(n, leg_keywords):
			swing = 55.0
			twist = 12.0
		pb.set("joint_constraints/swing_span", swing)
		pb.set("joint_constraints/twist_span", twist)
