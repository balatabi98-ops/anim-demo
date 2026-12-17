extends SceneTree
## Автоматты тексеру: зертхананы ашып, кейіпкерді жүргізіп, vault/mantle сынайды.
## Headless smoke test. Run:  godot --headless --path . -s res://tests/run_checks.gd

var lab: Node
var player: CharacterBody3D
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, what: String) -> void:
	if cond:
		print("  OK   ", what)
	else:
		failures += 1
		print("  FAIL ", what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _place(pos: Vector3) -> void:
	Input.action_release("move_forward")
	player.global_position = pos
	player.velocity = Vector3.ZERO
	await _frames(20)


func _jump_forward(hold_frames: int) -> void:
	Input.action_press("move_forward")
	await _frames(3)
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _frames(hold_frames)
	Input.action_release("move_forward")
	await _frames(30)


## 2.6 м контейнерге жүгіріп секіріп асылу. Jump at the 2.6 m container and grab it.
func _grab_container() -> void:
	await _place(Vector3(8, 0.05, -11.8))
	Input.action_press("move_forward")
	await _frames(10)
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _frames(14)
	Input.action_release("move_forward")
	# Жүгіріп келсе қабырғаны басып шығады, сосын асылып қалады. A running jump runs up
	# the wall first; with the stick released it ends hanging.
	var lh: LedgeHang = player.get_node("LedgeHang")
	for i in 60:
		if lh.get_phase() != LedgeHang.WALL:
			break
		await physics_frame


func _run() -> void:
	lab = load("res://scenes/lab.tscn").instantiate()
	root.add_child(lab)
	player = lab.get_node("Player")
	var tv: TraversalVault = player.get_node("TraversalVault")
	var tree: AnimationTree = player.get_node("AnimationTree")
	var playback: AnimationNodeStateMachinePlayback = tree.get("parameters/playback")
	await _frames(30)
	print("== Character and animations")
	var ap: AnimationPlayer = player.get_node("AnimationPlayer")
	for anim_name in ["idle", "walk", "run", "sprint", "jump", "fall", "land", "vault", "mantle", "get_up", "hit_knockback"]:
		_check(ap.has_animation(anim_name), "animation '%s' exists" % anim_name)
	var mesh: MeshInstance3D = player.get_node("Visual/Character/Armature/Skeleton3D/Mannequin")
	_check(mesh.mesh != null and mesh.mesh.get_surface_count() == 2, "UAL mannequin mesh loaded")
	print("== Basics")
	_check(player.is_on_floor(), "player stands on the floor")
	_check(String(playback.get_current_node()) == "Move", "anim state is Move at start (%s)" % playback.get_current_node())

	print("== Run forward")
	Input.action_press("move_forward")
	await _frames(70)
	var sp: float = player.get_speed()
	_check(sp > 4.0, "reaches run speed (%.2f m/s)" % sp)
	_check(player.global_position.z < -2.0, "moved toward -Z (z=%.2f)" % player.global_position.z)
	var blend: float = tree.get("parameters/Move/locomotion/blend_position")
	_check(blend > 4.0, "locomotion blend follows speed (%.2f)" % blend)
	var skel: Skeleton3D = player.get_node("Visual/Character/Armature/Skeleton3D")
	var thigh := skel.find_bone("thigh_l")
	var rest := skel.get_bone_rest(thigh).basis.get_rotation_quaternion()
	# Бір кадр циклдің кез келген нүктесіне түсуі мүмкін, сондықтан ең үлкен ауытқуды аламыз.
	# A single frame can land anywhere in the cycle, so take the largest swing.
	var swing := 0.0
	for i in 12:
		await physics_frame
		swing = maxf(swing, skel.get_bone_pose_rotation(thigh).angle_to(rest))
	_check(swing > 0.3, "skeleton is animated while running (thigh swings %.2f rad)" % swing)
	Input.action_release("move_forward")
	await _frames(12)
	_check(player.get_speed() < 0.3, "stops quickly, no long slide (%.2f m/s after 0.2 s)" % player.get_speed())
	await _frames(20)

	print("== Turning")
	await _place(Vector3(0, 0.05, 2))
	var yaw0: float = player._yaw
	Input.action_press("move_back")
	await _frames(12)
	Input.action_release("move_back")
	var turned := absf(wrapf(player._yaw - yaw0, -PI, PI))
	_check(turned > PI * 0.9, "turns around 180 deg within 0.2 s (%.0f deg)" % rad_to_deg(turned))
	await _frames(20)

	print("== Facing a wall")
	# Қабырғаға қиғаш итерілгенде де кейіпкер джойстик бағытына қарауы керек.
	# Pushing diagonally into the side wall: face the stick, not the slide direction.
	await _place(Vector3(12.0, 0.05, -12.0))
	Input.action_press("move_right")
	Input.action_press("move_forward")
	await _frames(40)
	var want := atan2(1.0, -1.0) # +X және -Z арасы (between +X and -Z)
	var face_err := absf(wrapf(player._yaw - want, -PI, PI))
	_check(face_err < 0.15, "faces the stick direction against a wall (error %.0f deg)" % rad_to_deg(face_err))
	Input.action_release("move_forward")
	await _frames(25)
	face_err = absf(wrapf(player._yaw - PI * 0.5, -PI, PI))
	_check(face_err < 0.15, "faces the wall straight on (error %.0f deg)" % rad_to_deg(face_err))
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _frames(16)
	_check(player.global_position.y > 0.35, "jumps while facing the wall (y=%.2f)" % player.global_position.y)
	Input.action_release("move_right")
	await _frames(40)

	print("== Standing jump")
	await _place(Vector3(0, 0.05, 2))
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	_check(player.is_on_floor() and String(playback.get_current_node()) == "JumpStand", "crouches before take-off (%s)" % playback.get_current_node())
	await _frames(14)
	_check(player.global_position.y > 0.35, "jumps up (y=%.2f)" % player.global_position.y)
	_check(String(playback.get_current_node()) in ["JumpStand", "Fall"], "anim JumpStand/Fall in air (%s)" % playback.get_current_node())
	var top := 0.0
	var soft := false
	for i in 60:
		await physics_frame
		top = maxf(top, player.global_position.y)
		soft = soft or String(playback.get_current_node()) == "LandSoft"
	_check(top > 0.45 and top < 0.75, "realistic jump height (%.2f m)" % top)
	_check(player.is_on_floor(), "lands again")
	_check(soft, "soft knee-dip landing after a small jump")

	print("== Running jump")
	await _place(Vector3(0, 0.05, 2))
	Input.action_press("move_forward")
	await _frames(40)
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	_check(not player.is_on_floor() and String(playback.get_current_node()) == "Jump", "running jump takes off at once (%s)" % playback.get_current_node())
	var hard := false
	for i in 50:
		await physics_frame
		hard = hard or String(playback.get_current_node()) == "Land"
	Input.action_release("move_forward")
	_check(not hard, "no heavy landing after a normal running jump")
	await _frames(30)

	var vault_cases := [[0, 0.5], [1, 0.8], [2, 1.0], [3, 1.2]]
	for c in vault_cases:
		var x: float = -8.0 + c[0] * 4.0
		print("== Vault %.1f m" % c[1])
		await _place(Vector3(x, 0.05, -5.6))
		Input.action_press("move_forward")
		await _frames(3)
		Input.action_press("jump")
		await _frames(2)
		Input.action_release("jump")
		var kind := tv.get_kind()
		_check(kind == TraversalVault.VAULT, "vault started (kind=%s)" % kind)
		await _frames(20)
		_check(String(playback.get_current_node()) == "Vault", "anim state Vault (%s)" % playback.get_current_node())
		await _frames(50)
		Input.action_release("move_forward")
		await _frames(30)
		_check(player.global_position.z < -7.4, "ended past the obstacle (z=%.2f)" % player.global_position.z)
		_check(absf(player.global_position.y) < 0.15 and player.is_on_floor(), "on the floor after vault (y=%.2f)" % player.global_position.y)

	print("== Thin 1.5 m wall: no traversal")
	await _place(Vector3(8, 0.05, -5.6))
	await _jump_forward(5)
	_check(tv.get_last_info().is_empty() or tv.get_last_info().get("kind", &"") == &"", "no vault/mantle on 1.5 m thin wall")

	var mantle_cases := [[0, 0.8], [1, 1.2], [2, 1.6], [3, 2.0]]
	for c in mantle_cases:
		var x: float = -8.0 + c[0] * 4.0
		print("== Mantle %.1f m" % c[1])
		await _place(Vector3(x, 0.05, -12.0))
		Input.action_press("move_forward")
		await _frames(3)
		Input.action_press("jump")
		await _frames(2)
		Input.action_release("jump")
		Input.action_release("move_forward")
		_check(tv.get_kind() == TraversalVault.MANTLE, "mantle started (kind=%s)" % tv.get_kind())
		await _frames(15)
		_check(String(playback.get_current_node()) == "Mantle", "anim state Mantle (%s)" % playback.get_current_node())
		await _frames(80)
		var y := player.global_position.y
		_check(absf(y - c[1]) < 0.15 and player.is_on_floor(), "standing on top (y=%.2f)" % y)

	print("== Ledge hang on the 2.6 m container")
	var lh: LedgeHang = player.get_node("LedgeHang")
	await _grab_container()
	_check(lh.is_active() and lh.get_phase() == LedgeHang.HANG, "grabs the 2.6 m ledge in the air (phase=%s)" % lh.get_phase())
	await _frames(15)
	_check(String(playback.get_current_node()) == "Hang", "anim state Hang (%s)" % playback.get_current_node())
	_check(absf(player.global_position.y - (2.6 - lh.hang_depth)) < 0.05, "hangs below the edge (y=%.2f)" % player.global_position.y)
	await skel.skeleton_updated
	var worst := 0.0
	for i in 2:
		var hand := skel.find_bone("hand_l" if i == 0 else "hand_r")
		var wrist := skel.global_transform * skel.get_bone_global_pose(hand).origin
		worst = maxf(worst, wrist.distance_to(lh.get_hand_target(i)))
	_check(worst < 0.06, "hand IK puts both hands on the edge (error %.3f m)" % worst)

	print("== Shimmy")
	var x0 := player.global_position.x
	Input.action_press("move_right")
	await _frames(30)
	_check(player.global_position.x > x0 + 0.3, "shimmies right along the ledge (dx=%.2f)" % (player.global_position.x - x0))
	# Контейнердің бұрышынан келесі бетке бұрылады, дене қабырғаға кірмейді.
	# Shimmies round the container's corner onto the next face without entering it.
	var c_turned := false
	var inside_worst := 0.0
	for i in 160:
		await physics_frame
		if lh._turn_t >= 0.0:
			c_turned = true
		var pp := player.global_position
		var dx := maxf(6.7 - pp.x, pp.x - 9.3)
		var dz := maxf(-16.0 - pp.z, pp.z + 13.0)
		var outside := maxf(dx, dz)
		inside_worst = maxf(inside_worst, 0.12 - outside)
	_check(c_turned, "turns at the corner instead of stopping")
	_check(lh.is_active() and lh.get_phase() == LedgeHang.HANG, "still hanging after the corner (phase=%s)" % lh.get_phase())
	_check(lh.get_wall_normal().x > 0.9, "hangs on the next face (normal %s)" % str(lh.get_wall_normal()))
	_check(player.global_position.z < -13.3, "kept shimmying along the next face (z=%.2f)" % player.global_position.z)
	_check(inside_worst <= 0.0, "body stays out of the wall while turning (%.3f m too close)" % inside_worst)
	await skel.skeleton_updated
	var cw := 0.0
	for i in 2:
		var hb := skel.find_bone("hand_l" if i == 0 else "hand_r")
		cw = maxf(cw, (skel.global_transform * skel.get_bone_global_pose(hb).origin).distance_to(lh.get_hand_target(i)))
	var ht := lh.get_hand_target(0)
	_check(cw < 0.08 and absf(ht.x - 9.3) < 0.15, "hands on the new edge after the corner (IK %.3f m, x=%.2f)" % [cw, ht.x])
	Input.action_release("move_right")
	await _frames(5)
	# Қарсы жаққа жылжып, бұрыштан кері бұрылады. Shimmy back round the same corner.
	Input.action_press("move_back")
	var back := false
	for i in 200:
		await physics_frame
		if lh.get_wall_normal().z > 0.9 and lh._turn_t < 0.0:
			back = true
			break
	Input.action_release("move_back")
	_check(back and lh.is_active(), "turns back round the corner the other way")
	await _frames(5)

	print("== Let go")
	Input.action_press("move_back")
	await _frames(3)
	Input.action_release("move_back")
	_check(not lh.is_active(), "lets go when the stick pulls away from the wall")
	await _frames(45)
	_check(player.is_on_floor() and player.global_position.y < 0.1, "lands on the ground after letting go (y=%.2f)" % player.global_position.y)

	print("== Climb up from the hang")
	await _grab_container()
	await _frames(15)
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _frames(20)
	_check(lh.get_phase() == LedgeHang.PULL or lh.get_phase() == LedgeHang.OVER, "pull-up started (phase=%s)" % lh.get_phase())
	await _frames(25)
	_check(String(playback.get_current_node()) == "LedgeClimb", "anim state LedgeClimb (%s)" % playback.get_current_node())
	await _frames(50)
	_check(absf(player.global_position.y - 2.6) < 0.1 and player.is_on_floor(), "standing on the 2.6 m container (y=%.2f)" % player.global_position.y)

	print("== Tower: jump from the stairs platform to the 3.2 m ledge")
	await _place(Vector3(-14, 1.7, -7.0))
	Input.action_press("move_forward")
	var grabbed := false
	var pressed := false
	for i in 140:
		await physics_frame
		if not pressed and player.global_position.z < -8.85:
			Input.action_press("jump")
			pressed = true
		elif pressed:
			Input.action_release("jump")
		if lh.is_active():
			grabbed = true
			break
	Input.action_release("move_forward")
	_check(grabbed, "grabs the tower ledge across the gap")
	await _frames(20)
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _frames(90)
	_check(absf(player.global_position.y - 3.2) < 0.1 and player.is_on_floor(), "climbed onto the 3.2 m tower (y=%.2f)" % player.global_position.y)

	print("== Roll after running off the 3.2 m tower")
	# Алдыңғы тесттен кейін кейіпкер мұнараның үстінде тұр. Still on the tower top.
	Input.action_press("move_forward")
	var rolled := false
	var heavy := false
	for i in 120:
		await physics_frame
		var st := String(playback.get_current_node())
		rolled = rolled or st == "Roll"
		heavy = heavy or st == "Land"
		if rolled and player.is_on_floor() and st == "Move":
			break
	Input.action_release("move_forward")
	_check(rolled and not heavy, "rolls instead of a heavy landing (rolled=%s heavy=%s)" % [rolled, heavy])
	await _frames(20)
	_check(player.is_on_floor() and player.global_position.y < 0.1, "back on the ground after the roll (y=%.2f)" % player.global_position.y)

	print("== Standing drop from 3.2 m: heavy landing")
	await _place(Vector3(0, 3.25, 4))
	heavy = false
	rolled = false
	for i in 50:
		await physics_frame
		heavy = heavy or String(playback.get_current_node()) == "Land"
		rolled = rolled or String(playback.get_current_node()) == "Roll"
	_check(heavy and not rolled, "heavy landing without forward speed")

	print("== Running vault over fence")
	await _place(Vector3(2, 0.05, -18.5))
	Input.action_press("move_forward")
	await _frames(55)
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _frames(60)
	Input.action_release("move_forward")
	await _frames(30)
	_check(player.global_position.z < -23.4, "cleared fence while running (z=%.2f)" % player.global_position.z)

	print("== Stairs")
	await _place(Vector3(-14, 0.05, -1.0))
	Input.action_press("move_forward")
	# Үстіңгі алаңға жеткенше жүреміз (жылдамдыққа тәуелсіз).
	# Walk until the landing is reached, independent of run speed.
	for i in 200:
		await physics_frame
		if player.global_position.z < -7.0:
			break
	Input.action_release("move_forward")
	await _frames(30)
	_check(player.global_position.y > 1.5, "walked up the stairs (y=%.2f)" % player.global_position.y)

	print("== Crouch under the 1.3 m barrier")
	var cap: CapsuleShape3D = (player.get_node("CollisionShape3D") as CollisionShape3D).shape
	await _place(Vector3(8, 0.05, 2.0))
	Input.action_press("move_forward")
	await _frames(60)
	_check(player.global_position.z > 0.2, "standing: blocked by the barrier (z=%.2f)" % player.global_position.z)
	Input.action_press("crouch")
	await _frames(2)
	Input.action_release("crouch")
	await _frames(10)
	_check(player.state == &"crouch" and absf(cap.height - 1.2) < 0.01, "crouched, low capsule (state=%s h=%.2f)" % [player.state, cap.height])
	for i in 150:
		await physics_frame
		if player.global_position.z < -0.8:
			break
	Input.action_release("move_forward")
	_check(player.global_position.z < -0.8, "crouch-walked under the barrier (z=%.2f)" % player.global_position.z)
	Input.action_press("crouch")
	await _frames(2)
	Input.action_release("crouch")
	await _frames(10)
	_check(player.state != &"crouch" and absf(cap.height - 1.8) < 0.01, "stands up again (h=%.2f)" % cap.height)

	print("== Slide under the 0.95 m barrier")
	await _place(Vector3(4, 0.05, 5.0))
	Input.action_press("move_forward")
	await _frames(40)
	Input.action_press("crouch")
	await _frames(2)
	Input.action_release("crouch")
	await _frames(6)
	_check(String(playback.get_current_node()) == "Slide" and cap.height < 0.85, "slides from a run (%s, h=%.2f)" % [playback.get_current_node(), cap.height])
	var passed := false
	for i in 150:
		await physics_frame
		if player.global_position.z < -0.6:
			passed = true
			break
	_check(passed, "slid under the 0.95 m barrier (z=%.2f)" % player.global_position.z)
	await _frames(60)
	Input.action_release("move_forward")
	await _frames(20)
	if player.state == &"crouch":
		Input.action_press("crouch")
		await _frames(2)
		Input.action_release("crouch")
		await _frames(10)
	_check(absf(cap.height - 1.8) < 0.01 and String(playback.get_current_node()) == "Move", "back on its feet after the slide (%s)" % playback.get_current_node())

	print("== Slide leans toward the turn")
	var slide_node := (player.anim_tree.tree_root as AnimationNodeStateMachine).get_node(&"Slide") as AnimationNodeAnimation
	_check(player.anim_player.has_animation(&"slide_left"), "mirrored left slide clip exists")
	_check(LabPlayer.slide_side_left(Vector3(0, 0, -5), Vector3(-0.7, 0, -0.7), false) and not LabPlayer.slide_side_left(Vector3(0, 0, -5), Vector3(0.7, 0, -0.7), true), "stick left of the run picks the left slide, right picks the right")
	# Айна дұрыс па: сол санның позасы оң санның айнадағы бейнесі. Mirror check on the thighs.
	var sk: Skeleton3D = player.skeleton
	var src: Animation = player.anim_player.get_animation(&"slide")
	var mir: Animation = player.anim_player.get_animation(&"slide_left")
	var worst_m := 0.0
	for tt in [0.3, 0.9, 1.5]:
		var a := _bone_global(sk, src, "thigh_r", tt)
		var b := _bone_global(sk, mir, "thigh_l", tt)
		var calf_a := _bone_global(sk, src, "foot_r", tt).origin
		var calf_b := _bone_global(sk, mir, "foot_l", tt).origin
		worst_m = maxf(worst_m, (Vector3(-calf_a.x, calf_a.y, calf_a.z) - calf_b).length())
		worst_m = maxf(worst_m, (Vector3(-a.origin.x, a.origin.y, a.origin.z) - b.origin).length())
	_check(worst_m < 0.02, "left slide is the right slide mirrored (feet within %.3f m)" % worst_m)
	await _place(Vector3(-4, 0.05, 6.0))
	player._cam_yaw = 0.0
	Input.action_press("move_forward")
	await _frames(40)
	Input.action_press("move_left")
	await _frames(3)
	Input.action_press("crouch")
	await _frames(2)
	Input.action_release("crouch")
	await _frames(6)
	_check(String(playback.get_current_node()) == "Slide" and slide_node.animation == &"slide_left", "turning left into a slide plays the left slide (%s)" % slide_node.animation)
	Input.action_release("move_left")
	Input.action_release("move_forward")
	await _frames(90)
	if player.state == &"crouch":
		Input.action_press("crouch")
		await _frames(2)
		Input.action_release("crouch")
		await _frames(10)

	print("== Fixed touch joystick")
	await _place(Vector3(0, 0.05, 2))
	var touch: CanvasLayer = lab.get_node("TouchControls")
	touch.visible = true
	var center: Vector2 = touch.call("_joy_center")
	var press := InputEventScreenTouch.new()
	press.index = 0
	press.pressed = true
	press.position = center + Vector2(20, -10)
	touch._input(press)
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = center + Vector2(0, -400)
	drag.relative = Vector2(0, -380)
	touch._input(drag)
	_check(touch.call("_joy_center") == center, "joystick base did not move with the finger")
	_check(Input.get_action_strength("move_forward") > 0.95, "full forward tilt (%.2f)" % Input.get_action_strength("move_forward"))
	_check(Input.is_action_pressed("sprint"), "pulling past the ring sprints")
	await _frames(60)
	_check(player.get_speed() > 6.5, "sprint speed reached (%.2f m/s)" % player.get_speed())
	var release := InputEventScreenTouch.new()
	release.index = 0
	release.pressed = false
	release.position = drag.position
	touch._input(release)
	_check(not Input.is_action_pressed("move_forward") and not Input.is_action_pressed("sprint"), "release clears movement")
	await _frames(40)
	var cpress := InputEventScreenTouch.new()
	cpress.index = 1
	cpress.pressed = true
	cpress.position = touch.call("_crouch_center")
	touch._input(cpress)
	_check(Input.is_action_pressed("crouch"), "touch crouch button presses crouch")
	cpress.pressed = false
	touch._input(cpress)
	await _frames(10)
	_check(not Input.is_action_pressed("crouch") and player.state == &"crouch", "crouch button toggles crouch (%s)" % player.state)

	print("== Round 4: hands stay on the ledge while shimmying")
	var lh4: LedgeHang = player.get_node("LedgeHang")
	await _grab_container()
	await _frames(20)
	Input.action_press("move_right")
	var hand_worst := 0.0
	var crossed := false
	for i in 70:
		await skel.skeleton_updated
		if lh4.get_phase() != LedgeHang.HANG or lh4.get_ik_weight() < 0.99:
			continue
		for h in 2:
			var wb := skel.find_bone("hand_l" if h == 0 else "hand_r")
			var wp := skel.global_transform * skel.get_bone_global_pose(wb).origin
			hand_worst = maxf(hand_worst, wp.distance_to(lh4.get_hand_target(h)))
		if (lh4.get_hand_target(1) - lh4.get_hand_target(0)).dot(lh4._right()) < 0.05:
			crossed = true
	Input.action_release("move_right")
	_check(hand_worst < 0.08, "both hands stay on the edge while shimmying (worst %.3f m)" % hand_worst)
	_check(not crossed, "hands never cross while shimmying")
	lh4.release()
	await _frames(45)

	print("== Wall run-up on the 3.5 m wall (jump close, far, and early)")
	for jz in [-30.4, -29.6, -28.9]:
		await _place(Vector3(0, 0.05, -24.0))
		Input.action_press("move_forward")
		var wall_seen := false
		var foot_w := 0.0
		var wpressed := false
		var climbed := false
		for i in 300:
			await physics_frame
			if not wpressed and player.global_position.z <= jz:
				wpressed = true
				Input.action_press("jump")
			elif wpressed:
				Input.action_release("jump")
			if lh4.get_phase() == LedgeHang.WALL:
				wall_seen = true
				foot_w = maxf(foot_w, lh4.get_wall_step_weight())
			if lh4.get_phase() == LedgeHang.OVER:
				climbed = true
			if climbed and not lh4.is_active():
				break
		Input.action_release("move_forward")
		await _frames(10)
		_check(wall_seen, "jump at z=%.1f toward the 3.5 m wall starts a wall run-up" % jz)
		_check(foot_w > 0.95, "a foot is planted on the wall (IK weight %.2f)" % foot_w)
		_check(absf(player.global_position.y - 3.5) < 0.1 and player.is_on_floor(), "climbs out on top of the 3.5 m wall (y=%.2f)" % player.global_position.y)

	print("== Round 4: fence vault without jumping and with an early jump")
	for early in [false, true]:
		await _place(Vector3(2, 0.05, -18.5))
		Input.action_press("move_forward")
		var jumped := false
		var vaulted := false
		var stuck_frames := 0
		for i in 150:
			await physics_frame
			if early and not jumped and player.global_position.z < -21.0:
				jumped = true
				Input.action_press("jump")
			elif jumped:
				Input.action_release("jump")
			if tv.is_active():
				vaulted = true
			if not tv.is_active() and player.get_speed() < 0.5 and player.global_position.z < -21.0 and player.global_position.z > -23.0:
				stuck_frames += 1
			if player.global_position.z < -24.5:
				break
		Input.action_release("move_forward")
		await _frames(20)
		var lbl := "early jump" if early else "no jump"
		_check(vaulted, "%s: vaults the fence by itself" % lbl)
		_check(player.global_position.z < -23.4 and stuck_frames < 10, "%s: cleared the fence, never stuck (z=%.2f, stuck %d)" % [lbl, player.global_position.z, stuck_frames])

	print("== Swim: up the pool steps, into the water, dive, walk out")
	player._cam_yaw = 0.0
	await _place(Vector3(-15, 0.05, -21.5))
	Input.action_press("move_forward")
	var swim_on := false
	for i in 300:
		await physics_frame
		if player.is_swimming():
			swim_on = true
			break
	_check(swim_on, "walks into the pool and starts swimming")
	await _frames(40)
	Input.action_release("move_forward")
	_check(String(playback.get_current_node()) == "Swim", "anim state Swim (%s)" % playback.get_current_node())
	var sy := player.global_position.y
	_check(sy > 0.15 and sy < 0.7 and player.global_position.z < -29.0, "floats at the surface and swims forward (y=%.2f z=%.2f)" % [sy, player.global_position.z])
	Input.action_press("crouch")
	await _frames(40)
	Input.action_release("crouch")
	var dy := player.global_position.y
	_check(dy < sy - 0.15, "dives while crouch is held (%.2f -> %.2f)" % [sy, dy])
	await _frames(90)
	_check(player.global_position.y > dy + 0.05 and player.is_swimming(), "floats back up (y=%.2f)" % player.global_position.y)
	Input.action_press("move_back")
	var walked_out := false
	for i in 600:
		await physics_frame
		if not player.is_swimming() and player.global_position.y > 0.8:
			walked_out = true
			break
	Input.action_release("move_back")
	_check(walked_out, "swims back and walks out up the pool steps (y=%.2f)" % player.global_position.y)

	print("== Swim: jump at the pool wall to get out")
	player._cam_yaw = 0.0
	await _place(Vector3(-15, 0.4, -33.2))
	await _frames(30)
	_check(player.is_swimming(), "swimming near the back wall")
	Input.action_press("move_forward")
	await _frames(3)
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	var climbed_out := false
	for i in 90:
		await physics_frame
		if tv.is_active():
			climbed_out = true
		elif climbed_out:
			break
	Input.action_release("move_forward")
	await _frames(40)
	_check(climbed_out and not player.is_swimming() and player.global_position.y > 1.5, "climbs out onto the pool deck (y=%.2f)" % player.global_position.y)

	print("== Ladder: up the 3.6 m tower")
	player._cam_yaw = 0.0
	var lc: LadderClimb = player.get_node("LadderClimb")
	await _place(Vector3(-22, 0.05, -26.5))
	Input.action_press("move_forward")
	var lad_on := false
	var lad_worst := 0.0
	var lad_state := ""
	for i in 420:
		await physics_frame
		if lc.is_active():
			lad_on = true
		if lc.get_phase() == LadderClimb.CLIMB and lc.get_ik_weight() > 0.99:
			lad_state = String(playback.get_current_node())
			await skel.skeleton_updated
			var limbs := ["hand_l", "hand_r", "foot_l", "foot_r"]
			for h in 4:
				var lp := skel.global_transform * skel.get_bone_global_pose(skel.find_bone(limbs[h])).origin
				lad_worst = maxf(lad_worst, lp.distance_to(lc.get_limb_target(h)))
		if lad_on and not lc.is_active():
			break
	Input.action_release("move_forward")
	await _frames(20)
	_check(lad_on, "walking into the ladder starts climbing")
	_check(lad_state == "Ladder", "anim state Ladder while climbing (%s)" % lad_state)
	_check(lad_worst < 0.08, "hands and feet stay on the rungs (worst %.3f m)" % lad_worst)
	_check(absf(player.global_position.y - 3.6) < 0.1 and player.is_on_floor(), "climbs off onto the 3.6 m tower (y=%.2f)" % player.global_position.y)

	print("== Ladder: climb a bit and come back down")
	await _place(Vector3(-22, 0.05, -26.5))
	Input.action_press("move_forward")
	await _frames(90)
	Input.action_release("move_forward")
	var mid := player.global_position.y
	_check(lc.is_active() and mid > 0.8, "on the ladder half way up (y=%.2f)" % mid)
	Input.action_press("move_back")
	for i in 240:
		await physics_frame
		if not lc.is_active():
			break
	Input.action_release("move_back")
	await _frames(20)
	_check(not lc.is_active() and player.is_on_floor() and player.global_position.y < 0.1, "climbs down and steps off at the bottom (y=%.2f)" % player.global_position.y)

	print("== Ladder: grab from the side, at an angle, and with jump")
	var side_cases := [[Vector3(-21.45, 0.05, -28.25), 35.0], [Vector3(-22.55, 0.05, -28.25), -35.0], [Vector3(-20.9, 0.05, -28.4), 62.0], [Vector3(-22.0, 0.05, -27.6), 0.0]]
	var side_fail := []
	for c in side_cases:
		lc.release()
		await _place(c[0])
		player._cam_yaw = c[1]
		await _frames(4)
		Input.action_press("move_forward")
		var got := false
		for i in 90:
			await physics_frame
			if lc.is_active():
				got = true
				break
		Input.action_release("move_forward")
		if not got:
			side_fail.append(c)
		lc.release()
		await _frames(30)
	_check(side_fail.is_empty(), "grabs the ladder when coming from the side or at an angle (missed: %s)" % str(side_fail))
	player._cam_yaw = 0.0
	await _place(Vector3(-21.5, 0.05, -28.3))
	player._yaw = PI
	player._apply_visual_rotation()
	await _frames(4)
	Input.action_press("jump")
	await _frames(3)
	Input.action_release("jump")
	await _frames(10)
	var jump_grab := lc.is_active()
	lc.release()
	await _frames(30)
	_check(jump_grab, "jump next to the ladder grabs it")

	print("\nRESULT: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)


## Сүйектің анимациядағы қаңқа-кеңістігі позасы. Bone pose in skeleton space at time t.
func _bone_global(sk: Skeleton3D, a: Animation, bone: String, t: float) -> Transform3D:
	var b := sk.find_bone(bone)
	var chain: Array[int] = []
	while b >= 0:
		chain.push_front(b)
		b = sk.get_bone_parent(b)
	var g := Transform3D()
	for i in chain:
		var rest := sk.get_bone_rest(i)
		var pos := rest.origin
		var rot := rest.basis.get_rotation_quaternion()
		var path := NodePath("Armature/Skeleton3D:" + sk.get_bone_name(i))
		var pt := a.find_track(path, Animation.TYPE_POSITION_3D)
		var rt := a.find_track(path, Animation.TYPE_ROTATION_3D)
		if pt >= 0:
			pos = a.position_track_interpolate(pt, t)
		if rt >= 0:
			rot = a.rotation_track_interpolate(rt, t)
		g = g * Transform3D(Basis(rot), pos)
	return g
