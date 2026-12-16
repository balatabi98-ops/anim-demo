extends SceneTree
## Automated tests for Bala Ragdoll. Run headless:
##   godot --headless --path . -s res://tests/run_tests.gd
## Exit code 0 = all passed. Prints a PASS/FAIL line per check.

## Which character the tests use. Default: the example mannequin. The test rig
## (tests/fixtures/box_character.tscn, simple named bones) is run with
## BALA_CHARACTER=res://tests/fixtures/box_character.tscn
var CHARACTER := "res://examples/character.tscn"
const BOX_CHARACTER := "res://tests/fixtures/box_character.tscn"

var _fails := 0
var _passes := 0
var _world: Node3D
var _current := ""


func _initialize() -> void:
	print("Godot %s | physics engine: %s" % [Engine.get_version_info().string, ProjectSettings.get_setting("physics/3d/physics_engine")])
	var tests := [
		"test_bone_map_mannequin", "test_bone_map_conventions", "test_build_detail_levels",
		"test_bodies_match_rest_pose", "test_full_ragdoll_falls_and_settles", "test_impulse_direction",
		"test_inherit_velocity", "test_gentle_collapse", "test_hit_reaction_partial", "test_recover_blends_back",
		"test_budget_limits_active", "test_sleep_wake_on_hit", "test_freeze_mode", "test_explode",
		"test_from_collider_and_hitboxes", "test_joint_limits", "test_joint_guard", "test_scaled_character",
		"test_generic_rig", "test_saved_scene_build", "test_reset_and_reuse", "test_demo_scene",
		"test_performance",
	]
	if OS.get_environment("BALA_CHARACTER") != "":
		CHARACTER = OS.get_environment("BALA_CHARACTER")
	print("Character: " + CHARACTER)
	var only := OS.get_environment("BALA_TEST")
	if only != "":
		tests = Array(only.split(","))
	for t in tests:
		_current = t
		_world = Node3D.new()
		_world.name = "World_" + t
		root.add_child(_world)
		_add_floor()
		await call(t)
		_world.queue_free()
		await process_frame
		await physics_frame
	print("\n%d passed, %d failed" % [_passes, _fails])
	quit(1 if _fails > 0 else 0)


# ------------------------------------------------------------------ helpers

func check(cond: bool, what: String) -> void:
	if cond:
		_passes += 1
		print("PASS [%s] %s" % [_current, what])
	else:
		_fails += 1
		print("FAIL [%s] %s" % [_current, what])


func _add_floor() -> void:
	var floor := StaticBody3D.new()
	floor.name = "Floor"
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(200, 1, 200)
	cs.shape = bs
	cs.position = Vector3(0, -0.5, 0)
	floor.add_child(cs)
	_world.add_child(floor)


func spawn(pos := Vector3.ZERO, props := {}) -> CharacterBody3D:
	var ch: CharacterBody3D = load(CHARACTER).instantiate()
	var r: BalaRagdoll = ch.get_node("BalaRagdoll")
	for k in props:
		if k == "walk" or k == "walk_speed" or k == "scale":
			ch.set(k, props[k])
		else:
			r.set(k, props[k])
	ch.position = pos
	_world.add_child(ch)
	return ch


func rag(ch: Node) -> BalaRagdoll:
	return ch.get_node("BalaRagdoll")


## Name of the bone the ragdoll found for a role ("head", "l_hand" ...), so the
## tests work on any rig.
func B(r: BalaRagdoll, role: String) -> StringName:
	return r.skeleton.get_bone_name(r._map[role])


## Rest pose basis of a bone in skeleton space.
func rest_basis(r: BalaRagdoll, role: String) -> Basis:
	return r.skeleton.get_bone_global_rest(r._map[role]).basis.orthonormalized()


func frames(n: int) -> void:
	for i in n:
		await physics_frame


## Records the visible (post-modifier) global pose of a bone every skeleton update.
func watch_bone(sk: Skeleton3D, bone_name: String) -> Dictionary:
	var rec := {"pose": Transform3D(), "count": 0}
	var id := sk.find_bone(bone_name)
	sk.skeleton_updated.connect(func():
		rec.pose = sk.global_transform * sk.get_bone_global_pose(id)
		rec.count += 1)
	return rec


func lowest_body_y(r: BalaRagdoll) -> float:
	var m := INF
	for pb in r.get_physical_bones():
		m = minf(m, pb.global_position.y)
	return m


func max_body_spread(r: BalaRagdoll) -> float:
	var c := r.get_ragdoll_position()
	var m := 0.0
	for pb in r.get_physical_bones():
		m = maxf(m, pb.global_position.distance_to(c))
	return m


func make_skeleton(names: Dictionary, extra: Array = [], scale := 1.0) -> Skeleton3D:
	# Same layout as the mannequin, renamed. names: mannequin name -> new name ("" = skip bone).
	var layout := [
		["Hips", "", Vector3(0, 0.95, 0)], ["Spine", "Hips", Vector3(0, 1.05, 0)], ["Chest", "Spine", Vector3(0, 1.25, 0)],
		["Neck", "Chest", Vector3(0, 1.48, 0)], ["Head", "Neck", Vector3(0, 1.58, 0)],
	]
	for side in [["Left", 1.0], ["Right", -1.0]]:
		var n: String = side[0]
		var s: float = side[1]
		layout += [
			[n + "Shoulder", "Chest", Vector3(0.05 * s, 1.44, 0)], [n + "UpperArm", n + "Shoulder", Vector3(0.18 * s, 1.44, 0)],
			[n + "LowerArm", n + "UpperArm", Vector3(0.46 * s, 1.44, 0)], [n + "Hand", n + "LowerArm", Vector3(0.72 * s, 1.44, 0)],
			[n + "UpperLeg", "Hips", Vector3(0.1 * s, 0.9, 0)], [n + "LowerLeg", n + "UpperLeg", Vector3(0.1 * s, 0.5, 0)],
			[n + "Foot", n + "LowerLeg", Vector3(0.1 * s, 0.09, 0)], [n + "Toes", n + "Foot", Vector3(0.1 * s, 0.03, 0.13)],
		]
	layout += extra
	var sk := Skeleton3D.new()
	var pos := {}
	for e in layout:
		var nm: String = names.get(e[0], e[0])
		if nm == "":
			continue
		var parent: String = names.get(e[1], e[1]) if e[1] != "" else ""
		var idx := sk.add_bone(nm)
		var p := -1 if parent == "" else sk.find_bone(parent)
		if p != -1:
			sk.set_bone_parent(idx, p)
		pos[nm] = e[2] * scale
		var parent_pos: Vector3 = pos[parent] if p != -1 else Vector3.ZERO
		sk.set_bone_rest(idx, Transform3D(Basis(), (e[2] * scale) - parent_pos))
	sk.reset_bone_poses()
	return sk


# ------------------------------------------------------------------ tests

func test_bone_map_mannequin() -> void:
	var ch := spawn()
	await frames(2)
	var r := rag(ch)
	var map := r._map
	check(BalaRagdollBoneMap.is_humanoid(map), "mannequin detected as humanoid")
	var sk := r.skeleton
	var box := CHARACTER == BOX_CHARACTER
	var expect := {"hips": "Hips", "head": "Head", "neck": "Neck", "l_upper_arm": "LeftUpperArm", "r_lower_arm": "RightLowerArm",
		"l_hand": "LeftHand", "l_upper_leg": "LeftUpperLeg", "r_lower_leg": "RightLowerLeg", "l_foot": "LeftFoot", "r_toes": "RightToes"} if box else {"hips": "DEF-hips", "head": "DEF-head", "neck": "DEF-neck",
		"l_upper_arm": "DEF-upper_arm.L", "r_lower_arm": "DEF-forearm.R", "l_hand": "DEF-hand.L", "l_upper_leg": "DEF-thigh.L",
		"r_lower_leg": "DEF-shin.R", "l_foot": "DEF-foot.L", "r_toes": "DEF-toe.R"}
	var ok := true
	for role in expect:
		if map[role] == -1 or sk.get_bone_name(map[role]) != expect[role]:
			ok = false
			print("   role %s -> %s" % [role, sk.get_bone_name(map[role]) if map[role] != -1 else "-"])
	check(ok, "every role mapped to the right bone")
	check(r.get_bone_for_role("l_lower_arm") == StringName(expect.r_lower_arm).replace("Right", "Left").replace(".R", ".L") \
			and r.get_bone_for_role("spine") == &"" and r.get_bone_for_role("tail") == &"", "get_bone_for_role() names the bone for a body part")
	if box:
		check((map.spine as Array).size() == 2, "spine chain = Spine, Chest")
	else:
		check((map.spine as Array).size() == 3, "spine chain = DEF-spine.001 .. .003")


func test_bone_map_conventions() -> void:
	var conventions := {
		"Mixamo": [{"Hips": "mixamorig_Hips", "Spine": "mixamorig_Spine", "Chest": "mixamorig_Spine1", "Neck": "mixamorig_Neck", "Head": "mixamorig_Head",
			"LeftShoulder": "mixamorig_LeftShoulder", "LeftUpperArm": "mixamorig_LeftArm", "LeftLowerArm": "mixamorig_LeftForeArm", "LeftHand": "mixamorig_LeftHand",
			"RightShoulder": "mixamorig_RightShoulder", "RightUpperArm": "mixamorig_RightArm", "RightLowerArm": "mixamorig_RightForeArm", "RightHand": "mixamorig_RightHand",
			"LeftUpperLeg": "mixamorig_LeftUpLeg", "LeftLowerLeg": "mixamorig_LeftLeg", "LeftFoot": "mixamorig_LeftFoot", "LeftToes": "mixamorig_LeftToeBase",
			"RightUpperLeg": "mixamorig_RightUpLeg", "RightLowerLeg": "mixamorig_RightLeg", "RightFoot": "mixamorig_RightFoot", "RightToes": "mixamorig_RightToeBase"},
			[["mixamorig_HeadTop_End", "Head", Vector3(0, 1.8, 0)], ["mixamorig_LeftHandIndex1", "LeftHand", Vector3(0.8, 1.44, 0.02)]], {}],
		"Unreal": [{"Hips": "pelvis", "Spine": "spine_01", "Chest": "spine_02", "Neck": "neck_01", "Head": "head",
			"LeftShoulder": "clavicle_l", "LeftUpperArm": "upperarm_l", "LeftLowerArm": "lowerarm_l", "LeftHand": "hand_l",
			"RightShoulder": "clavicle_r", "RightUpperArm": "upperarm_r", "RightLowerArm": "lowerarm_r", "RightHand": "hand_r",
			"LeftUpperLeg": "thigh_l", "LeftLowerLeg": "calf_l", "LeftFoot": "foot_l", "LeftToes": "ball_l",
			"RightUpperLeg": "thigh_r", "RightLowerLeg": "calf_r", "RightFoot": "foot_r", "RightToes": "ball_r"},
			[["lowerarm_twist_01_l", "LeftLowerArm", Vector3(0.6, 1.44, 0)]], {}],
		"Biped": [{"Hips": "Bip01 Pelvis", "Spine": "Bip01 Spine", "Chest": "Bip01 Spine1", "Neck": "Bip01 Neck", "Head": "Bip01 Head",
			"LeftShoulder": "Bip01 L Clavicle", "LeftUpperArm": "Bip01 L UpperArm", "LeftLowerArm": "Bip01 L Forearm", "LeftHand": "Bip01 L Hand",
			"RightShoulder": "Bip01 R Clavicle", "RightUpperArm": "Bip01 R UpperArm", "RightLowerArm": "Bip01 R Forearm", "RightHand": "Bip01 R Hand",
			"LeftUpperLeg": "Bip01 L Thigh", "LeftLowerLeg": "Bip01 L Calf", "LeftFoot": "Bip01 L Foot", "LeftToes": "Bip01 L Toe0",
			"RightUpperLeg": "Bip01 R Thigh", "RightLowerLeg": "Bip01 R Calf", "RightFoot": "Bip01 R Foot", "RightToes": "Bip01 R Toe0"}, [], {}],
		"VRM": [{"Hips": "J_Bip_C_Hips", "Spine": "J_Bip_C_Spine", "Chest": "J_Bip_C_Chest", "Neck": "J_Bip_C_Neck", "Head": "J_Bip_C_Head",
			"LeftShoulder": "J_Bip_L_Shoulder", "LeftUpperArm": "J_Bip_L_UpperArm", "LeftLowerArm": "J_Bip_L_LowerArm", "LeftHand": "J_Bip_L_Hand",
			"RightShoulder": "J_Bip_R_Shoulder", "RightUpperArm": "J_Bip_R_UpperArm", "RightLowerArm": "J_Bip_R_LowerArm", "RightHand": "J_Bip_R_Hand",
			"LeftUpperLeg": "J_Bip_L_UpperLeg", "LeftLowerLeg": "J_Bip_L_LowerLeg", "LeftFoot": "J_Bip_L_Foot", "LeftToes": "J_Bip_L_ToeBase",
			"RightUpperLeg": "J_Bip_R_UpperLeg", "RightLowerLeg": "J_Bip_R_LowerLeg", "RightFoot": "J_Bip_R_Foot", "RightToes": "J_Bip_R_ToeBase"}, [], {}],
		"Rigify+overrides": [{"Hips": "DEF-spine", "Spine": "DEF-spine.001", "Chest": "DEF-spine.003", "Neck": "DEF-spine.004", "Head": "DEF-spine.006",
			"LeftShoulder": "DEF-shoulder.L", "LeftUpperArm": "DEF-upper_arm.L", "LeftLowerArm": "DEF-forearm.L", "LeftHand": "DEF-hand.L",
			"RightShoulder": "DEF-shoulder.R", "RightUpperArm": "DEF-upper_arm.R", "RightLowerArm": "DEF-forearm.R", "RightHand": "DEF-hand.R",
			"LeftUpperLeg": "DEF-thigh.L", "LeftLowerLeg": "DEF-shin.L", "LeftFoot": "DEF-foot.L", "LeftToes": "DEF-toe.L",
			"RightUpperLeg": "DEF-thigh.R", "RightLowerLeg": "DEF-shin.R", "RightFoot": "DEF-foot.R", "RightToes": "DEF-toe.R"}, [],
			{"head": "DEF-spine.006", "neck": "DEF-spine.004"}],
	}
	for conv in conventions:
		var c: Array = conventions[conv]
		var names: Dictionary = c[0]
		var sk := make_skeleton(names, c[1])
		var holder := Node3D.new()
		holder.position = Vector3(randf_range(-30, 30), 0, randf_range(-30, 30))
		_world.add_child(holder)
		holder.add_child(sk)
		var map := BalaRagdollBoneMap.detect(sk, c[2])
		var ok := BalaRagdollBoneMap.is_humanoid(map)
		var wrong := []
		for role_bone in [["hips", "Hips"], ["head", "Head"], ["l_upper_arm", "LeftUpperArm"], ["l_lower_arm", "LeftLowerArm"], ["r_hand", "RightHand"],
				["l_upper_leg", "LeftUpperLeg"], ["l_lower_leg", "LeftLowerLeg"], ["r_foot", "RightFoot"], ["r_toes", "RightToes"]]:
			var got: int = map[role_bone[0]]
			if got == -1 or sk.get_bone_name(got) != names[role_bone[1]]:
				wrong.append("%s=%s" % [role_bone[0], sk.get_bone_name(got) if got != -1 else "-"])
		check(ok and wrong.is_empty(), "%s names mapped %s" % [conv, "" if wrong.is_empty() else str(wrong)])
		var sim := BalaRagdollBuilder.build(sk, {"detail": BalaRagdollBuilder.Detail.MEDIUM, "overrides": c[2]})
		check(sim != null and BalaRagdollBuilder.get_physical_bones(sim).size() == 11, "%s builds 11 bodies" % conv)
		# Make sure it actually falls as a ragdoll.
		await frames(2)
		sim.physical_bones_start_simulation()
		await frames(90)
		var low := INF
		var high := -INF
		for pb in BalaRagdollBuilder.get_physical_bones(sim):
			low = minf(low, pb.global_position.y)
			high = maxf(high, pb.global_position.y)
		check(low > -0.1 and high < 0.9, "%s ragdoll lies on the floor (y %.2f..%.2f)" % [conv, low, high])


func test_build_detail_levels() -> void:
	for d in [[BalaRagdollBuilder.Detail.FULL, 15], [BalaRagdollBuilder.Detail.MEDIUM, 11], [BalaRagdollBuilder.Detail.LOW, 9]]:
		var ch := spawn(Vector3(randf_range(-20, 20), 0, 5), {"detail": d[0], "total_mass": 80.0})
		await frames(2)
		var r := rag(ch)
		var bones := r.get_physical_bones()
		check(bones.size() == d[1], "detail %d builds %d bodies (got %d)" % [d[0], d[1], bones.size()])
		var mass := 0.0
		var joints_ok := true
		var origin_ok := true
		var roots := 0
		for pb in bones:
			mass += pb.mass
			if pb.joint_type == PhysicalBone3D.JOINT_TYPE_NONE:
				roots += 1
			# Joint must sit on the bone origin (= the body's offset back to the bone).
			if pb.joint_offset.origin.distance_to(pb.body_offset.affine_inverse().origin) > 0.001:
				origin_ok = false
			if pb.get_child_count() == 0:
				joints_ok = false
		check(absf(mass - 80.0) < 0.5, "masses add up to total_mass (%.2f)" % mass)
		check(roots == 1, "exactly one root body without joint")
		check(origin_ok and joints_ok, "joints on bone origins and every body has a shape")
		ch.queue_free()


func test_bodies_match_rest_pose() -> void:
	var ch := spawn(Vector3.ZERO, {"keep_hitboxes": true, "detail": BalaRagdollBuilder.Detail.FULL})
	await frames(2)
	var r := rag(ch)
	var sk := r.skeleton
	var anim: AnimationPlayer = ch.get_node("Mannequin/AnimationPlayer")
	anim.stop()
	sk.reset_bone_poses()
	await frames(3)
	var ok := true
	for pb in r.get_physical_bones():
		var id := pb.get_bone_id()
		var a := (sk.global_transform * sk.get_bone_global_rest(id)).origin
		var child_pos := a
		var kids := sk.get_bone_children(id)
		if not kids.is_empty():
			child_pos = (sk.global_transform * sk.get_bone_global_rest(kids[0])).origin
		# Body centre should be near the segment from this bone to its child.
		var d := Geometry3D.get_closest_point_to_segment(pb.global_position, a, child_pos).distance_to(pb.global_position)
		if d > 0.12:
			ok = false
			print("   %s centre %.3f m off its bone" % [pb.name, d])
		var sc := pb.global_transform.basis.get_scale()
		if not sc.is_equal_approx(Vector3.ONE):
			ok = false
			print("   %s has scale %s" % [pb.name, sc])
	check(ok, "every body sits on its bone and is not scaled")


func test_full_ragdoll_falls_and_settles() -> void:
	var ch := spawn()
	await frames(10)
	var r := rag(ch)
	var head := watch_bone(r.skeleton, B(r, "head"))
	var settled := [false]
	r.ragdoll_settled.connect(func(): settled[0] = true)
	r.ragdoll(Vector3(0, 0, -40), ch.global_position + Vector3(0, 1.4, 0))
	check(r.state == BalaRagdoll.State.RAGDOLL and BalaRagdoll.active_count() == 1, "state RAGDOLL, 1 active")
	await frames(5)
	var shape: CollisionShape3D = ch.get_node("CollisionShape3D")
	check(shape.disabled, "character capsule disabled while ragdolled")
	await frames(85)
	check(r.get_ragdoll_position().y < 0.5, "hips fell (y=%.2f)" % r.get_ragdoll_position().y)
	check(head.pose.origin.y < 0.6, "the skinned mesh follows: head bone y=%.2f" % head.pose.origin.y)
	var waited := 0
	while not settled[0] and waited < 600:
		await physics_frame
		waited += 1
	check(settled[0], "settled after %.1f s" % ((90 + waited) / 60.0))
	check(r.state == BalaRagdoll.State.SETTLED and BalaRagdoll.active_count() == 0, "state SETTLED, budget released")
	check(lowest_body_y(r) > -0.05, "no body under the floor (lowest %.3f)" % lowest_body_y(r))
	check(max_body_spread(r) < 1.3, "body did not explode (spread %.2f m)" % max_body_spread(r))
	var before := r.get_ragdoll_position()
	await frames(60)
	check(r.get_ragdoll_position().distance_to(before) < 0.01, "stays still once settled")


func test_impulse_direction() -> void:
	for dir in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK]:
		var start := Vector3(randf_range(-40, 40), 0, randf_range(-40, 40))
		var ch := spawn(start)
		await frames(5)
		var r := rag(ch)
		var p0 := r.get_ragdoll_position()
		r.ragdoll(dir * 120.0, start + Vector3(0, 1.2, 0))
		await frames(40)
		var moved := (r.get_ragdoll_position() - p0)
		moved.y = 0
		check(moved.dot(dir) > 0.15, "impulse %s pushes the body that way (%.2f m)" % [dir, moved.dot(dir)])


func test_inherit_velocity() -> void:
	var ch := spawn(Vector3(0, 0, -30), {"walk": true, "walk_speed": 4.0})
	await frames(40)
	var r := rag(ch)
	var p0 := r.get_ragdoll_position()
	r.ragdoll()
	await frames(20)
	var moved := r.get_ragdoll_position() - p0
	check(moved.z > 0.6, "running character keeps its momentum (%.2f m forward)" % moved.z)
	var ch2 := spawn(Vector3(5, 0, -30), {"walk": true, "walk_speed": 4.0, "inherit_velocity": false})
	await frames(40)
	var r2 := rag(ch2)
	var q0 := r2.get_ragdoll_position()
	r2.ragdoll()
	await frames(20)
	check((r2.get_ragdoll_position() - q0).z < moved.z * 0.6, "inherit_velocity=false drops it")


func test_gentle_collapse() -> void:
	# A weak push or none at all must still end lying down, not folded over on
	# straight legs (knee_buckle). Same start as a character that just got up.
	var low := []
	for i in 8:
		var start := Vector3(i * 4.0 - 14.0, 0, 60)
		var ch := spawn(start)
		await frames(20 + i * 3)
		var r := rag(ch)
		var dir := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0)
		r.ragdoll(dir * (0.0 if i % 4 == 0 else 15.0))
		await frames(120)
		low.append(r.get_ragdoll_position().y)
		ch.queue_free()
	var worst: float = low.max()
	check(worst < 0.5, "8 gentle deaths all end lying down (highest hips %.2f m)" % worst)


func test_hit_reaction_partial() -> void:
	var ch := spawn()
	await frames(10)
	var r := rag(ch)
	var sk := r.skeleton
	var started := [&""]
	r.hit_reaction_started.connect(func(b): started[0] = b)
	var hand := watch_bone(sk, B(r, "l_hand"))
	await frames(2)
	var hand_before: Vector3 = hand.pose.origin
	r.hit(Vector3(0, 0, -15), Vector3.INF, B(r, "l_lower_arm"))
	check(r.state == BalaRagdoll.State.HIT_REACTION, "hit() while alive starts a flinch")
	var sim_ok := true
	for pb in r.get_physical_bones():
		var role: String = pb.get_meta(&"bala_role")
		var left_arm := [r._map.l_upper_arm, r._map.l_lower_arm, r._map.l_hand]
		var should := role in ["upper_arm", "lower_arm", "hand"] and pb.get_bone_id() in left_arm
		if pb.is_simulating_physics() != should:
			sim_ok = false
			print("   %s simulating=%s" % [pb.name, pb.is_simulating_physics()])
	check(sim_ok, "only the left arm is simulated (reacted on %s)" % started[0])
	await frames(10)
	check(hand.pose.origin.distance_to(hand_before) > 0.05, "the hand visibly moved (%.2f m)" % hand.pose.origin.distance_to(hand_before))
	check(ch.global_position.distance_to(Vector3.ZERO) < 0.05, "character stays standing in place")
	await frames(int(r.hit_reaction_time * 60) + 5)
	check(r.state == BalaRagdoll.State.ANIMATED, "flinch ended, back to ANIMATED")
	var any_sim := false
	for pb in r.get_physical_bones():
		any_sim = any_sim or pb.is_simulating_physics()
	check(not any_sim and not (ch.get_node("CollisionShape3D") as CollisionShape3D).disabled, "no body simulating, capsule still enabled")
	# Torso hit flinches the upper body, legs stay animated.
	r.hit(Vector3(10, 0, 0), ch.global_position + Vector3(0, 1.0, 0))
	var legs_sim := false
	var spine_sim := false
	for pb in r.get_physical_bones():
		var role: String = pb.get_meta(&"bala_role")
		if role in ["upper_leg", "lower_leg"] and pb.is_simulating_physics():
			legs_sim = true
		if role == "spine" and pb.is_simulating_physics():
			spine_sim = true
	check(spine_sim and not legs_sim, "torso hit flinches the upper body only")
	await frames(40)


func test_recover_blends_back() -> void:
	var ch := spawn(Vector3(3, 0, 3))
	await frames(10)
	var r := rag(ch)
	var head := watch_bone(r.skeleton, B(r, "head"))
	r.ragdoll(Vector3(30, 0, 0), ch.global_position + Vector3(0, 1.3, 0))
	await frames(150)
	r.settle()
	var hips := r.get_ragdoll_position()
	var face_up := r.is_face_up()
	var got := [false, false]
	r.recovery_started.connect(func(fu): got[0] = true)
	r.recovered.connect(func(): got[1] = true)
	await process_frame
	var head_lying: float = head.pose.origin.y
	r.recover(0.5)
	check(got[0] and r.state == BalaRagdoll.State.RECOVERING, "recover() starts RECOVERING (face_up=%s)" % face_up)
	var flat := ch.global_position - hips
	flat.y = 0
	check(flat.length() < 0.05, "character root moved under the ragdoll hips (%.3f m)" % flat.length())
	check(absf(ch.global_position.y) < 0.05, "root snapped to the floor (y=%.3f)" % ch.global_position.y)
	await process_frame
	await process_frame
	check(head.pose.origin.y < head_lying + 0.35, "first frames still look like the ragdoll (head y=%.2f)" % head.pose.origin.y)
	await frames(15)
	var head_mid: float = head.pose.origin.y
	await frames(25)
	await process_frame
	check(got[1] and r.state == BalaRagdoll.State.ANIMATED, "recovered signal, back to ANIMATED")
	check(head.pose.origin.y > 1.45 and head_mid < head.pose.origin.y, "head rises smoothly back to standing (%.2f -> %.2f)" % [head_mid, head.pose.origin.y])
	await frames(3)
	check(not (ch.get_node("CollisionShape3D") as CollisionShape3D).disabled, "capsule re-enabled")
	var anim: AnimationPlayer = ch.get_node("Mannequin/AnimationPlayer")
	check(anim.is_playing() and anim.current_animation == "Idle", "idle animation playing again")
	# The same character can die again after getting up.
	r.ragdoll(Vector3(0, 0, 20))
	await frames(60)
	check(r.get_ragdoll_position().y < 0.5, "can ragdoll again after recovering (hips y=%.2f)" % r.get_ragdoll_position().y)


func test_budget_limits_active() -> void:
	var list := []
	for i in 5:
		var ch := spawn(Vector3(i * 3.0 - 6.0, 0, 10), {"max_active_ragdolls": 3})
		list.append(ch)
	await frames(5)
	for ch in list:
		rag(ch).ragdoll()
		await frames(2)
	check(BalaRagdoll.active_count() == 3, "only 3 ragdolls active (got %d)" % BalaRagdoll.active_count())
	check(rag(list[0]).state == BalaRagdoll.State.SETTLED and rag(list[1]).state == BalaRagdoll.State.SETTLED, "the oldest two were settled")
	check(rag(list[4]).state == BalaRagdoll.State.RAGDOLL, "the newest is simulating")
	await frames(30)


func test_sleep_wake_on_hit() -> void:
	var ch := spawn(Vector3(-10, 0, -10))
	await frames(5)
	var r := rag(ch)
	r.ragdoll()
	await frames(120)
	r.settle()
	await frames(10)
	var p0 := r.get_ragdoll_position()
	check(r.state == BalaRagdoll.State.SETTLED, "settled")
	r.ragdoll(Vector3(0, 250, 300))
	check(r.state == BalaRagdoll.State.RAGDOLL, "ragdoll() on a settled corpse wakes it")
	await frames(30)
	check(r.get_ragdoll_position().distance_to(p0) > 0.3, "corpse was pushed (%.2f m)" % r.get_ragdoll_position().distance_to(p0))


func test_freeze_mode() -> void:
	var ch := spawn(Vector3(10, 0, -10), {"settle_mode": BalaRagdoll.SettleMode.FREEZE})
	await frames(5)
	var r := rag(ch)
	r.ragdoll()
	await frames(100)
	r.settle()
	await frames(5)
	var static_ok := true
	for pb in r.get_physical_bones():
		if PhysicsServer3D.body_get_mode(pb.get_rid()) != PhysicsServer3D.BODY_MODE_STATIC:
			static_ok = false
	check(static_ok, "FREEZE turns bodies static")
	var p0 := r.get_ragdoll_position()
	await frames(30)
	check(r.get_ragdoll_position().distance_to(p0) < 0.001, "frozen corpse does not move")
	r.ragdoll(Vector3(0, 250, 300))
	await frames(30)
	check(r.get_ragdoll_position().distance_to(p0) > 0.3, "hit unfreezes it (%.2f m, state %d)" % [r.get_ragdoll_position().distance_to(p0), r.state])


func test_explode() -> void:
	var chars := []
	for a in 4:
		var ang := a * PI / 2.0
		chars.append(spawn(Vector3(cos(ang), 0, sin(ang)) * 2.0 + Vector3(0, 0, 20)))
	await frames(5)
	var centre := Vector3(0, 0.5, 20)
	var before := []
	for ch in chars:
		before.append(rag(ch).get_ragdoll_position())
	for ch in chars:
		rag(ch).explode(centre, 400.0, 6.0)
	await frames(30)
	var ok := true
	for i in chars.size():
		var now := rag(chars[i]).get_ragdoll_position()
		var away: Vector3 = now - before[i]
		away.y = 0
		var out: Vector3 = before[i] - centre
		out.y = 0
		if away.dot(out.normalized()) < 0.3:
			ok = false
	check(ok, "explode() knocks every character away from the blast")


func test_from_collider_and_hitboxes() -> void:
	var ch := spawn(Vector3(0, 0, 40), {"keep_hitboxes": true})
	var ch2 := spawn(Vector3(5, 0, 40))
	await frames(5)
	var r := rag(ch)
	check(BalaRagdoll.from_collider(ch) == r, "from_collider(character body) finds the ragdoll")
	check(BalaRagdoll.from_collider(r.get_physical_bones()[3]) == r, "from_collider(physical bone) finds it")
	check(BalaRagdoll.from_collider(_world) == null, "from_collider(other) is null")
	var space := _world.get_world_3d().direct_space_state
	var hy := r.get_body_for_bone(B(r, "head")).global_position.y
	var q := PhysicsRayQueryParameters3D.create(Vector3(0, hy, 45), Vector3(0, hy, 35), 1)
	var res := space.intersect_ray(q)
	check(not res.is_empty() and res.collider is PhysicalBone3D and (res.collider as PhysicalBone3D).bone_name == B(r, "head"), "keep_hitboxes: raycast hits the head hitbox")
	var q2 := PhysicsRayQueryParameters3D.create(Vector3(5, hy, 45), Vector3(5, hy, 35), 1)
	check(space.intersect_ray(q2).is_empty(), "keep_hitboxes=false: no hitboxes while animated (cheap)")


func test_joint_limits() -> void:
	# Many random falls: knees and elbows must only bend the natural way.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var worst_knee := 0.0
	var worst_elbow := 0.0
	var max_knee := 0.0
	var worst_gap := 0.0
	for trial in 10:
		var start := Vector3(trial * 4.0 - 16.0, 0, -50)
		var ch := spawn(start, {"detail": BalaRagdollBuilder.Detail.FULL})
		await frames(3)
		var r := rag(ch)
		var sk := r.skeleton
		# Rest frames, so the angles work for rigs whose bones are rotated (Rigify, Mixamo ...).
		var rb := {}
		for role in ["l_upper_leg", "l_lower_leg", "r_upper_leg", "r_lower_leg", "l_upper_arm", "l_lower_arm", "r_upper_arm", "r_lower_arm"]:
			rb[role] = rest_basis(r, role)
		var imp := Vector3(rng.randf_range(-1, 1), rng.randf_range(0, 0.6), rng.randf_range(-1, 1)).normalized() * rng.randf_range(30, 120)
		r.ragdoll(imp, start + Vector3(0, rng.randf_range(0.3, 1.6), 0))
		for i in 150:
			await physics_frame
			if i > 3:
				worst_gap = maxf(worst_gap, _max_gap(r))
			for s in ["l", "r"]:
				var thigh := r._bone_global(r.get_body_for_bone(B(r, s + "_upper_leg")))
				var shin := r._bone_global(r.get_body_for_bone(B(r, s + "_lower_leg")))
				# Knee flexion = shin swinging from straight down towards the back (-Z),
				# measured in the thigh's own frame.
				var t0: Basis = rb[s + "_upper_leg"]
				var s0: Basis = rb[s + "_lower_leg"]
				var rel := thigh.basis.orthonormalized().inverse() * shin.basis.orthonormalized()
				var v := rel * (s0.inverse() * Vector3.DOWN)
				var knee := rad_to_deg(atan2(v.dot(t0.inverse() * Vector3.FORWARD), v.dot(t0.inverse() * Vector3.DOWN)))
				worst_knee = minf(worst_knee, knee)
				max_knee = maxf(max_knee, knee)
				var ua := r._bone_global(r.get_body_for_bone(B(r, s + "_upper_arm")))
				var la := r._bone_global(r.get_body_for_bone(B(r, s + "_lower_arm")))
				var u0: Basis = rb[s + "_upper_arm"]
				var l0: Basis = rb[s + "_lower_arm"]
				var rel2 := ua.basis.orthonormalized().inverse() * la.basis.orthonormalized()
				var out := Vector3.RIGHT if s == "l" else Vector3.LEFT
				var d := rel2 * (l0.inverse() * out)
				# Elbow: forearm must not bend backwards (towards -Z) past straight.
				var back := rad_to_deg(atan2(d.dot(u0.inverse() * Vector3.FORWARD), d.dot(u0.inverse() * out)))
				# A forearm folded flat onto the upper arm reads as +-180 deg, so
				# only half-open arms count (a real backward bend passes 30-120 deg first).
				if d.dot(u0.inverse() * out) > -0.5:
					worst_elbow = maxf(worst_elbow, back)
		ch.queue_free()
	check(worst_knee > -30.0, "knees never bend backwards more than 30 deg (worst %.1f deg, max flex %.0f)" % [worst_knee, max_knee])
	check(worst_elbow < 30.0, "elbows never bend backwards more than 30 deg (worst %.1f deg)" % worst_elbow)
	check(worst_gap < 0.25, "joints never tear apart in 10 hard falls (worst gap %.3f m)" % worst_gap)


func test_joint_guard() -> void:
	# Tear an arm off by force (what a physics blow-up looks like): the guard
	# must put it back on its joint and stop the parts flying away.
	var ch := spawn(Vector3(20, 0, -20))
	await frames(5)
	var r := rag(ch)
	r.ragdoll(Vector3(0, 0, -30))
	await frames(20)
	var arm := r.get_body_for_bone(B(r, "l_lower_arm"))
	var xf := arm.global_transform
	xf.origin += Vector3(0, 2.0, 1.5)
	PhysicsServer3D.body_set_state(arm.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, xf)
	arm.linear_velocity = Vector3(0, 40, 0)
	await frames(2)
	await frames(8)
	check(r._guard_hits >= 1, "the guard noticed the torn arm (%d)" % r._guard_hits)
	check(_max_gap(r) < 0.1, "every joint whole again after 10 frames (gap %.3f m)" % _max_gap(r))
	check(max_body_spread(r) < 1.3, "nothing flew off (spread %.2f m)" % max_body_spread(r))
	ch.queue_free()


func test_scaled_character() -> void:
	var ch := spawn(Vector3(-20, 0, 20), {"scale": Vector3.ONE * 2.0})
	await frames(5)
	var r := rag(ch)
	var ok := true
	for pb in r.get_physical_bones():
		if not pb.global_transform.basis.get_scale().is_equal_approx(Vector3.ONE):
			ok = false
	check(ok, "bodies stay unscaled on a 2x character")
	var ch1 := spawn(Vector3(-30, 0, 20))
	await frames(5)
	var r1 := rag(ch1)
	var r_small: float = (r1.get_body_for_bone(B(r1, "head")).get_child(0).shape as SphereShape3D).radius
	ch1.queue_free()
	var head := r.get_body_for_bone(B(r, "head"))
	var sphere: SphereShape3D = head.get_child(0).shape
	check(absf(sphere.radius - 2.0 * r_small) < 0.01, "head sphere scaled with the character (r=%.3f, 1x %.3f)" % [sphere.radius, r_small])
	r.ragdoll()
	await frames(150)
	check(lowest_body_y(r) > -0.05 and r.get_ragdoll_position().y < 1.0, "2x character falls and lies on the floor")


func test_generic_rig() -> void:
	# A 6-bone tail / snake: not a humanoid, gets a generic capsule chain.
	var sk := Skeleton3D.new()
	var prev := -1
	for i in 6:
		var b := sk.add_bone("Segment%d" % i)
		if prev != -1:
			sk.set_bone_parent(b, prev)
		sk.set_bone_rest(b, Transform3D(Basis(), Vector3(0, 2.0, 0) if i == 0 else Vector3(0.35, 0, 0)))
		prev = b
	sk.reset_bone_poses()
	var holder := Node3D.new()
	holder.position = Vector3(30, 0, 30)
	_world.add_child(holder)
	holder.add_child(sk)
	var sim := BalaRagdollBuilder.build(sk)
	check(sim != null and BalaRagdollBuilder.get_physical_bones(sim).size() == 5, "generic rig gets 5 bodies")
	await frames(2)
	sim.physical_bones_start_simulation()
	await frames(120)
	var low := INF
	for pb in BalaRagdollBuilder.get_physical_bones(sim):
		low = minf(low, pb.global_position.y)
	check(low > -0.05 and low < 0.5, "generic chain falls onto the floor (y=%.2f)" % low)


func test_saved_scene_build() -> void:
	# What the editor button does: build with an owner, save, load in a fresh instance.
	var ch: Node3D = load(CHARACTER).instantiate()
	var r := rag(ch)
	_world.add_child(ch)
	await frames(1)
	var scene_root := ch
	var sim := BalaRagdollBuilder.build(r.skeleton, r.build_settings(), scene_root)
	check(sim != null and sim.owner == scene_root, "editor-style build sets the owner")
	_world.remove_child(ch)
	var packed := PackedScene.new()
	check(packed.pack(ch) == OK, "scene packs")
	var path := "user://bala_saved_character_%d.tscn" % OS.get_process_id()
	check(ResourceSaver.save(packed, path) == OK, "scene saves")
	ch.free()
	var loaded: Node3D = (ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).instantiate()
	var r2 := rag(loaded)
	r2.build_at_runtime_if_missing = false
	loaded.position = Vector3(-30, 0, -30)
	_world.add_child(loaded)
	await frames(3)
	check(r2.get_physical_bones().size() == 11, "saved physical bones load back (%d)" % r2.get_physical_bones().size())
	var hinge_ok := false
	for pb in r2.get_physical_bones():
		if pb.joint_type == PhysicalBone3D.JOINT_TYPE_HINGE and pb.get("joint_constraints/angular_limit_enabled"):
			hinge_ok = true
	check(hinge_ok, "joint limits were saved")
	r2.ragdoll()
	await frames(90)
	check(r2.state == BalaRagdoll.State.RAGDOLL and r2.get_ragdoll_position().y < 0.5 and lowest_body_y(r2) > -0.05, "saved ragdoll works (state %d, hips y %.2f, lowest %.2f)" % [r2.state, r2.get_ragdoll_position().y, lowest_body_y(r2)])
	if OS.get_environment("BALA_KEEP") == "":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_reset_and_reuse() -> void:
	var ch := spawn(Vector3(20, 0, -20))
	await frames(5)
	var r := rag(ch)
	r.ragdoll()
	await frames(30)
	r.reset()
	await frames(3)
	check(r.state == BalaRagdoll.State.ANIMATED and BalaRagdoll.active_count() == 0, "reset() returns to ANIMATED")
	var any_sim := false
	for pb in r.get_physical_bones():
		any_sim = any_sim or pb.is_simulating_physics()
	check(not any_sim, "reset() stops every body")
	ch.queue_free()
	await frames(2)
	check(BalaRagdoll.active_count() == 0, "freeing a character leaves no active ragdoll behind")


func test_performance() -> void:
	# Informational numbers: physics frame time with 20 characters.
	var chars := []
	for i in 20:
		chars.append(spawn(Vector3((i % 5) * 3.0 - 6.0, 0, -80 - int(i / 5) * 3.0), {"max_active_ragdolls": 0}))
	await frames(10)
	var t_anim := await _measure(60)
	for ch in chars:
		rag(ch).ragdoll(Vector3(randf_range(-20, 20), 0, randf_range(-20, 20)))
	var t_active := await _measure(60)
	for ch in chars:
		rag(ch).settle()
	var t_settled := await _measure(60)
	print("   20 characters, ms per frame (this machine, headless): animated %.2f ms | all ragdolling %.2f ms | all settled %.2f ms" % [t_anim, t_active, t_settled])
	check(t_settled < t_active, "settled ragdolls are cheaper than active ones")


## Wall time per frame (ms). With --fixed-fps frames run back to back, so this
## is the whole frame cost: physics step, scripts and skeleton updates.
func _measure(n: int) -> float:
	await physics_frame
	var t0 := Time.get_ticks_usec()
	for i in n:
		await physics_frame
	return (Time.get_ticks_usec() - t0) / 1000.0 / n


func _max_gap(r: BalaRagdoll) -> float:
	var sk := r.skeleton
	var worst := 0.0
	for pb in r.get_physical_bones():
		var id := pb.get_bone_id()
		var pid := sk.get_bone_parent(id)
		while pid != -1 and not r._bone_body.has(pid):
			pid = sk.get_bone_parent(pid)
		if pid == -1:
			continue
		var parent_pb: PhysicalBone3D = r._bone_body[pid]
		var rest_rel := sk.get_bone_global_rest(pid).affine_inverse() * sk.get_bone_global_rest(id)
		var expected := r._bone_global(parent_pb) * rest_rel.origin
		worst = maxf(worst, expected.distance_to(r._bone_global(pb).origin))
	return worst



func test_demo_scene() -> void:
	# Drives the demo the way a player would: shoot, knock down, explode, get up.
	var demo: Node3D = load("res://examples/demo.tscn").instantiate()
	demo.position = Vector3(0, 0, 200)
	_world.add_child(demo)
	await frames(30)
	var chars: Array = demo._characters
	check(chars.size() == 6, "demo spawns 6 characters")
	var cam: Camera3D = demo._camera
	var target: CharacterBody3D = chars[2]
	var screen := cam.unproject_position(target.global_position + Vector3.UP * 1.3)
	var r: BalaRagdoll = target.get_node("BalaRagdoll")
	demo.shoot(screen)
	check(r.state == BalaRagdoll.State.HIT_REACTION, "a click on a standing character makes it flinch (state %d)" % r.state)
	await frames(60)
	demo.shoot(cam.unproject_position(target.global_position + Vector3.UP * 1.0), true)
	check(r.state == BalaRagdoll.State.RAGDOLL, "shift+click knocks it down")
	demo.knock_all_down()
	await frames(10)
	var down := 0
	for ch in chars:
		if ch.get_node("BalaRagdoll").is_ragdoll():
			down += 1
	check(down == 6, "K knocks everyone down (%d/6)" % down)
	demo.auto_get_up = false
	await frames(200)
	demo.everyone_up()
	await frames(80)
	var up := 0
	for ch in chars:
		if ch.get_node("BalaRagdoll").state == BalaRagdoll.State.ANIMATED:
			up += 1
	check(up == 6, "R gets everyone up (%d/6)" % up)
	demo.explode_at(chars[0].global_position + Vector3(0.5, 0.2, 0.5))
	await frames(5)
	check(chars[0].get_node("BalaRagdoll").is_ragdoll(), "explosion knocks nearby characters down")
	demo.auto_get_up = true
	await frames(420)
	check(chars[0].get_node("BalaRagdoll").state != BalaRagdoll.State.SETTLED, "auto get up after settling")
	demo.queue_free()
