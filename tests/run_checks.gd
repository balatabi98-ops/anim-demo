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


func _run() -> void:
	lab = load("res://scenes/lab.tscn").instantiate()
	root.add_child(lab)
	player = lab.get_node("Player")
	var tv: TraversalVault = player.get_node("TraversalVault")
	var tree: AnimationTree = player.get_node("AnimationTree")
	var playback: AnimationNodeStateMachinePlayback = tree.get("parameters/playback")
	await _frames(30)
	print("== Basics")
	_check(player.is_on_floor(), "player stands on the floor")
	_check(String(playback.get_current_node()) == "Move", "anim state is Move at start (%s)" % playback.get_current_node())

	print("== Run forward")
	Input.action_press("move_forward")
	await _frames(70)
	var sp: float = player.get_speed()
	_check(sp > 4.0, "reaches run speed (%.2f m/s)" % sp)
	_check(player.global_position.z < -2.0, "moved toward -Z (z=%.2f)" % player.global_position.z)
	var skel: Skeleton3D = player.get_node("Visual/Mannequin/Skeleton3D")
	var leg := skel.get_bone_pose_rotation(skel.find_bone("UpperLeg.L"))
	_check(leg.angle_to(Quaternion.IDENTITY) > 0.05, "skeleton is animated while running (leg angle %.2f rad)" % leg.angle_to(Quaternion.IDENTITY))
	Input.action_release("move_forward")
	await _frames(40)
	_check(player.get_speed() < 0.3, "stops when released (%.2f)" % player.get_speed())

	print("== Plain jump")
	await _place(Vector3(0, 0.05, 2))
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _frames(10)
	_check(player.global_position.y > 0.4, "jumps up (y=%.2f)" % player.global_position.y)
	_check(String(playback.get_current_node()) in ["Jump", "Fall"], "anim Jump/Fall in air (%s)" % playback.get_current_node())
	await _frames(60)
	_check(player.is_on_floor(), "lands again")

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

	print("== 2.6 m block: too high")
	await _place(Vector3(8, 0.05, -12.0))
	await _jump_forward(5)
	_check(player.global_position.y < 2.0, "did not climb 2.6 m (y=%.2f)" % player.global_position.y)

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
	await _frames(110)
	Input.action_release("move_forward")
	await _frames(30)
	_check(player.global_position.y > 1.5, "walked up the stairs (y=%.2f)" % player.global_position.y)

	await _ragdoll_checks()
	await _ragdoll_demo_checks()

	print("\nRESULT: %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)


# ------------------------------------------------------------------ ragdoll (stage 2)

var _hits: Array = []
var _ragdoll_reasons: Array = []
var _recovered := 0


func _wait_until(cond: Callable, max_frames: int) -> int:
	for i in max_frames:
		if cond.call():
			return i
		await physics_frame
	return -1


func _ragdoll_checks() -> void:
	var hr: HitRagdoll = player.get_node("HitRagdoll")
	var panel = lab.get_node("RagdollPanel")
	var tree: AnimationTree = player.get_node("AnimationTree")
	var playback: AnimationNodeStateMachinePlayback = tree.get("parameters/playback")
	hr.hit_received.connect(func(p, j, strong): _hits.append([p, j, strong]))
	hr.ragdoll_started.connect(func(r): _ragdoll_reasons.append(r))
	hr.recovered.connect(func(): _recovered += 1)

	print("== Ragdoll setup")
	_check(hr.simulator != null and hr.simulator.get_child_count() >= 10, "physical bones built (%d)" % (hr.simulator.get_child_count() if hr.simulator else 0))

	print("== Light ball: flinch, no fall")
	await _place(Vector3(0, 0.05, 2))
	panel.throw_ball(&"light")
	var f := await _wait_until(func(): return not _hits.is_empty(), 90)
	_check(f >= 0, "light ball hit the character (frame %d)" % f)
	if f >= 0:
		_check(not _hits[0][2], "light hit is not strong (impulse %.1f)" % (_hits[0][1] as Vector3).length())
	await _frames(3)
	_check(not hr.flinch.is_settled(), "upper body flinches")
	await _frames(60)
	_check(not hr.is_busy() and player.is_on_floor(), "still standing after light hit")
	_check(hr.flinch.is_settled(), "flinch settles back")

	print("== Heavy ball: ragdoll and get up")
	await _place(Vector3(0, 0.05, 2))
	var hips_before := hr.get_body_position()
	_hits.clear()
	panel.throw_ball(&"heavy")
	f = await _wait_until(func(): return hr.is_ragdoll(), 90)
	_check(f >= 0, "heavy ball starts ragdoll (frame %d)" % f)
	if f >= 0:
		_check(_hits.size() > 0 and _hits[0][2], "hit counted as strong (impulse %.1f)" % ((_hits[0][1] as Vector3).length() if _hits.size() > 0 else 0.0))
		await _frames(2)
		_check(hr.get_body_position().distance_to(hips_before) < 0.4, "ragdoll starts from the current pose (moved %.2f m)" % hr.get_body_position().distance_to(hips_before))
		await _frames(70)
		_check(hr.get_body_position().y < 0.45, "body fell down (hips y=%.2f)" % hr.get_body_position().y)
		_check(player.state == &"ragdoll", "HUD state ragdoll (%s)" % player.state)
		var lie_end := hr.get_body_position()
		f = await _wait_until(func(): return hr.is_getting_up(), 400)
		_check(f >= 0, "starts getting up (after %d more frames)" % f)
		if f >= 0:
			var gp := String(playback.get_current_node())
			_check(gp.begins_with("GetUp"), "anim state %s" % gp)
			_check(Vector2(player.global_position.x - lie_end.x, player.global_position.z - lie_end.z).length() < 0.9, "root moved to the body (%.2f m)" % Vector2(player.global_position.x - lie_end.x, player.global_position.z - lie_end.z).length())
			f = await _wait_until(func(): return not hr.is_busy(), 200)
			_check(f >= 0, "recovered (%d frames)" % f)
			await _frames(30)
			_check(player.is_on_floor() and absf(player.global_position.y) < 0.1, "back on the floor (y=%.2f)" % player.global_position.y)
			_check(String(playback.get_current_node()) == "Move", "anim back to Move (%s)" % playback.get_current_node())
			_check(hr.get_body_position().y > 0.8, "standing upright (hips y=%.2f)" % hr.get_body_position().y)
			Input.action_press("move_forward")
			await _frames(50)
			_check(player.get_speed() > 2.0, "can run again (%.2f m/s)" % player.get_speed())
			Input.action_release("move_forward")
			await _frames(30)

	print("== Walk off a 2 m block: no ragdoll")
	_ragdoll_reasons.clear()
	await _place(Vector3(4, 2.05, -14.0))
	player.teleport(Vector3(4, 2.05, -14.0), PI)
	Input.action_press("move_forward")
	await _frames(50)
	Input.action_release("move_forward")
	await _frames(40)
	_check(_ragdoll_reasons.is_empty() and player.is_on_floor() and player.global_position.y < 0.2, "landed on feet (y=%.2f, ragdolls=%d)" % [player.global_position.y, _ragdoll_reasons.size()])

	print("== Fall from the 4 m tower: ragdoll in the air, then get up")
	await _frames(10)
	panel.go_to_tower()
	await _frames(10)
	_check(player.is_on_floor() and player.global_position.y > 3.9, "standing on the tower (y=%.2f)" % player.global_position.y)
	_ragdoll_reasons.clear()
	var air_y := -1.0
	Input.action_press("move_forward")
	f = await _wait_until(func(): return hr.is_ragdoll(), 120)
	air_y = player.global_position.y
	Input.action_release("move_forward")
	_check(f >= 0 and _ragdoll_reasons.has(&"fall"), "fall starts ragdoll (reasons %s)" % [_ragdoll_reasons])
	_check(air_y > 0.5, "ragdoll began in the air (y=%.2f)" % air_y)
	var n := _recovered
	f = await _wait_until(func(): return _recovered > n, 600)
	_check(f >= 0, "got up after the fall")
	await _frames(20)
	_check(player.is_on_floor() and player.global_position.y < 0.2, "standing on the ground (y=%.2f)" % player.global_position.y)



func _ragdoll_demo_checks() -> void:
	print("== hit_ragdoll addon demo scene")
	lab.queue_free()
	await _frames(5)
	var demo: Node = load("res://addons/hit_ragdoll/demo/ragdoll_demo.tscn").instantiate()
	root.add_child(demo)
	await _frames(30)
	var hr: HitRagdoll = demo.get_node("Dummy/HitRagdoll")
	var dummy: CharacterBody3D = demo.get_node("Dummy")
	_check(dummy.is_on_floor() and not hr.is_busy(), "demo dummy stands")
	demo._hit_from_camera(15.0)
	await _frames(20)
	_check(not hr.is_busy(), "demo light hit: no fall")
	demo._hit_from_camera(90.0)
	await _frames(5)
	_check(hr.is_ragdoll(), "demo strong hit: ragdoll")
	var f := await _wait_until(func(): return not hr.is_busy(), 600)
	_check(f >= 0, "demo dummy got up")
	demo._drop()
	f = await _wait_until(func(): return hr.is_ragdoll(), 120)
	_check(f >= 0, "demo drop from 5 m: ragdoll")
	f = await _wait_until(func(): return not hr.is_busy(), 600)
	await _frames(20)
	_check(f >= 0 and dummy.is_on_floor(), "demo dummy up again after drop")
	demo._throw_ball()
	f = await _wait_until(func(): return hr.is_busy(), 90)
	_check(f >= 0, "demo ball knocks the dummy down")
	demo.queue_free()
