extends SceneTree
## Сынақ ойынының автоматты тексеруі: қару алу, жұдырық пен қылыш комбосы, манекенге
## тию, тапаншадан ату және оқтау, жәшік сыну, бөшке жарылысы, рэгдолл мен тұру,
## кітапханадағы 101 анимацияның бәрі кейіпкерде, браузердегі 196 анимация, мәзір.
## Headless checks for the test game. Run:
##   godot --headless --path . -s res://tests/game_checks.gd

var lab: Node
var player: LabPlayer
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, what: String) -> void:
	checks += 1
	if cond:
		print("  OK   ", what)
	else:
		failures += 1
		print("  FAIL ", what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _press(action: String, frames := 2) -> void:
	Input.action_press(action)
	await _frames(frames)
	Input.action_release(action)



## Қаруды қолға береміз, тасталған қаруларды алып тастаймыз. Arm the player; clear drops.
func _arm(w: StringName) -> void:
	player.give_weapon(w)
	_clear_drops()


func _clear_drops() -> void:
	for c in lab.get_children():
		if String(c.name).begins_with("Dropped_"):
			c.free()

## Кейіпкерді қойып, нысанға қаратамыз. Place the player and face a point.
func _stand(pos: Vector3, look_at_point: Vector3) -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "attack", "jump"]:
		Input.action_release(a)
	player.global_position = pos
	player.velocity = Vector3.ZERO
	var d := look_at_point - pos
	player._yaw = atan2(d.x, d.z)
	player._apply_visual_rotation()
	await _frames(12)


## Экран ортасы нысанға қарайтындай камераны бұрамыз. Aim the camera centre at a point.
func _aim_at(point: Vector3) -> void:
	var cam := root.get_viewport().get_camera_3d()
	for i in 6:
		var d := (point - cam.global_position).normalized()
		player._cam_yaw = rad_to_deg(atan2(-d.x, -d.z))
		player._cam_pitch = rad_to_deg(asin(clampf(d.y, -1.0, 1.0)))
		await _frames(4)


func _hip_world() -> Vector3:
	var sk := player.skeleton
	return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("pelvis"))).origin


func _hip_offset() -> float:
	var h := _hip_world()
	return Vector2(h.x - player.global_position.x, h.z - player.global_position.z).length()


func _dummy(n: String) -> LabDummy:
	return lab.get_node("Arena/" + n) as LabDummy


## Манекенді тоқтатып бір орынға қоямыз. Park a dummy at a spot (standing still).
func _park(d: LabDummy, pos: Vector3, face: Vector3) -> void:
	d.mode = &"idle"
	d.global_position = pos
	d._home = pos
	d.velocity = Vector3.ZERO
	d._face(face - pos)
	await _frames(4)


func _wait_until(cond: Callable, max_frames: int) -> int:
	for i in max_frames:
		if cond.call():
			return i
		await physics_frame
	return -1


func _run() -> void:
	lab = load("res://scenes/lab.tscn").instantiate()
	root.add_child(lab)
	player = lab.get_node("Player")
	await _frames(30)

	print("== арена (arena)")
	var dummies := lab.get_tree().get_nodes_in_group("hittable")
	_check(dummies.size() == 5, "5 манекен бар (%d)" % dummies.size())
	var breakables := lab.get_tree().get_nodes_in_group("breakable")
	_check(breakables.size() == 8, "5 жәшік + 3 бөшке бар (%d)" % breakables.size())
	_check(player.weapon == &"fists" and not player.has_weapon(&"sword"), "басында жұдырық қана")
	var anims_ok := true
	for a in [&"sword_1", &"sword_2", &"sword_c", &"pistol_idle", &"pistol_shoot", &"pistol_reload", &"zombie_walk", &"dance", &"idle_talking", &"walk_formal", &"get_up", &"hit_chest", &"hit_head"]:
		if not player.anim_player.has_animation(a):
			anims_ok = false
			print("    missing ", a)
	_check(anims_ok, "қару мен манекен анимациялары кітапханада бар")

	print("== манекендер өз бетімен (dummies by themselves)")
	var patrol := _dummy("Dummy_Patrol")
	var start := patrol.global_position
	await _frames(180)
	_check(patrol.global_position.distance_to(start) > 0.8, "патруль манекені жүріп жүр (%.2f м)" % patrol.global_position.distance_to(start))
	_check(_dummy("Dummy_Dance").anim.current_animation == &"dance", "биші билеп тұр")
	_check(_dummy("Dummy_Talk").anim.current_animation == &"idle_talking", "сөйлесіп тұрған манекен")
	var zombie := _dummy("Dummy_Zombie")
	await _stand(zombie.global_position + Vector3(0, 0, -6.0), zombie.global_position)
	var zd0 := zombie.global_position.distance_to(player.global_position)
	await _frames(120)
	var zd1 := zombie.global_position.distance_to(player.global_position)
	_check(zd1 < zd0 - 0.4 and zombie.anim.current_animation == &"zombie_walk", "зомби кейіпкерге жақындайды (%.1f -> %.1f м)" % [zd0, zd1])

	print("== зомби құлағанда мойны созылмайды (zombie neck stays in place when it falls)")
	await _park(zombie, zombie.global_position, zombie.global_position + Vector3(0, 0, -1))
	var zsk := zombie.find_child("Skeleton3D", true, false) as Skeleton3D
	var sp2 := zsk.find_bone("spine_02")
	var nk := zsk.find_bone("neck_01")
	var hd := zsk.find_bone("Head")
	var rest_hn := zsk.get_bone_global_rest(nk).origin.distance_to(zsk.get_bone_global_rest(hd).origin)
	zombie.ragdoll.ragdoll(Vector3(0, 0, 60), zombie.global_position + Vector3.UP * 1.4)
	var spine_dev := 0.0
	var neck_ratio := 0.0
	for f in 90:
		await physics_frame
		if f < 5:
			continue
		var q := zsk.get_bone_pose_rotation(sp2)
		var qr := zsk.get_bone_rest(sp2).basis.get_rotation_quaternion()
		spine_dev = maxf(spine_dev, rad_to_deg(q.angle_to(qr)))
		var hn := zsk.get_bone_global_pose(nk).origin.distance_to(zsk.get_bone_global_pose(hd).origin)
		neck_ratio = maxf(neck_ratio, hn / rest_hn)
	_check(spine_dev < 15.0, "құлағанда зомбидің бүкірі жазылады, арқа сүйектері сыбысқа қарсы тартпайды (%.1f°)" % spine_dev)
	_check(neck_ratio < 1.25, "зомбидің мойны созылмайды (%.2f есе)" % neck_ratio)
	await _wait_until(func() -> bool: return not zombie.ragdoll.is_ragdoll(), 900)
	await _frames(120)

	print("== қару алу (pickups)")
	var sword_pick := lab.get_node("Arena/PickupSword") as Area3D
	await _stand(sword_pick.global_position + Vector3(0, 0, -2.5), sword_pick.global_position)
	Input.action_press("move_back") # камера -Z-ке қарайды, артқа = +Z (camera looks -Z)
	player._cam_yaw = 0.0
	var got := await _wait_until(func() -> bool: return player.has_weapon(&"sword"), 150)
	Input.action_release("move_back")
	_check(got >= 0, "қылыштың үстінен жүріп өткенде алды")
	_check(player.weapon == &"sword" and not sword_pick.visible, "қылыш қолда, жердегісі жоғалды")
	_check(player._sword_model.is_visible_in_tree() and not player._pistol_model.is_visible_in_tree(), "қолда қылыш үлгісі көрінеді")
	var pistol_pick := lab.get_node("Arena/PickupPistol") as WeaponPickup
	pistol_pick._on_body_entered(player)
	_check(player.weapon == &"pistol" and player.ammo == player.magazine_size and not pistol_pick.visible, "тапанша алынды, 8 оқ")
	await _frames(2)
	var dropped_sword := lab.get_node_or_null("Dropped_sword") as WeaponPickup
	_check(not player.has_weapon(&"sword") and dropped_sword != null and dropped_sword.visible \
			and dropped_sword.global_position.distance_to(player.global_position) < 2.0,
			"тапаншаны алғанда қылыш жерге түсті (жоғалмады)")
	_check(player._pistol_model.is_visible_in_tree() and not player._sword_model.is_visible_in_tree(), "қолда тек тапанша")
	await _frames(20)
	_check(not player.has_weapon(&"sword"), "тасталған қылыш бірден қайта алынбайды")
	dropped_sword._on_body_entered(player)
	await _frames(2)
	var dropped_pistol := lab.get_node_or_null("Dropped_pistol") as WeaponPickup
	_check(player.weapon == &"sword" and dropped_pistol != null, "жердегі қылышты қайта алса, тапанша түседі")

	print("== қару ауыстыру және тастау (switching, dropping)")
	var order := []
	for i in 2:
		await _press("weapon_next")
		await _frames(2)
		order.append(player.weapon)
	_check(order == [&"fists", &"sword"], "Q: жұдырық <-> қолдағы қару (%s)" % str(order))
	await _press("drop_weapon")
	await _frames(3)
	_check(player.weapon == &"fists" and not player.has_weapon(&"sword") and lab.get_node_or_null("Dropped_sword") != null, "X / «Тастау»: қылыш жерге түсті, енді жұдырық")
	_clear_drops()

	print("== жұдырық комбосы манекенге (fists on a dummy)")
	player.equip(&"fists")
	var target := _dummy("Dummy_Idle")
	var spot := Vector3(-14.0, 0.0, 20.0)
	await _park(target, spot, spot + Vector3(0, 0, -1))
	await _stand(spot + Vector3(0, 0, -1.0), spot)
	var seen := {}
	var hits0 := target.hits_taken
	for k in 3:
		Input.action_press("attack")
		await _frames(2)
		Input.action_release("attack")
		for f in 30:
			seen[player._playback.get_current_node()] = true
			await physics_frame
	for f in 40:
		seen[player._playback.get_current_node()] = true
		await physics_frame
	_check(seen.has(&"Attack1") and seen.has(&"Attack2") and seen.has(&"Attack3"), "jab -> cross -> hook ойналды")
	_check(target.hits_taken - hits0 == 3, "үш соққы да тиді (%d)" % (target.hits_taken - hits0))
	_check(target.ragdoll.is_ragdoll(), "hook манекенді құлатты (рэгдолл)")
	var up := await _wait_until(func() -> bool: return not target.is_down() and target.ragdoll.state == BalaRagdoll.State.ANIMATED, 900)
	_check(up >= 0, "манекен өзі тұрды (%.1f с)" % (up / 60.0))
	_check(target.health == target.max_health, "тұрғанда денсаулығы толды")

	print("== қылыш комбосы (sword combo)")
	await _park(target, spot, spot + Vector3(0, 0, -1))
	_arm(&"sword")
	await _stand(spot + Vector3(0, 0, -1.6), spot)
	seen.clear()
	hits0 = target.hits_taken
	var flinched := false
	for k in 2:
		Input.action_press("attack")
		await _frames(2)
		Input.action_release("attack")
		for f in 30:
			seen[player._playback.get_current_node()] = true
			if target.ragdoll.state == BalaRagdoll.State.HIT_REACTION:
				flinched = true
			await physics_frame
	_check(seen.has(&"Sword1") and seen.has(&"Sword2"), "қылыш: екі шабу ойналды (%s)" % str(seen.keys()))
	_check(target.hits_taken - hits0 == 2 and flinched and not target.ragdoll.is_ragdoll(), "екі шабу тиді, манекен шайқалды бірақ құламады")
	Input.action_press("attack")
	await _frames(2)
	Input.action_release("attack")
	var spun := await _wait_until(func() -> bool: return player._playback.get_current_node() == &"Sword3", 60)
	await _frames(70)
	_check(spun >= 0, "үшінші басу: айналып шабу (Sword3)")
	_check(target.ragdoll.is_ragdoll() or target.is_down(), "айналып шабу манекенді құлатты")
	await _wait_until(func() -> bool: return player._attack_step == 0, 200)
	await _wait_until(func() -> bool: return not target.is_down(), 900)

	print("== тапанша (pistol)")
	_arm(&"pistol")
	await _park(target, spot, spot + Vector3(0, 0, -1))
	await _stand(spot + Vector3(0, 0, -5.0), spot)
	await _frames(30)
	_check(is_equal_approx(player.anim_tree.get("parameters/Move/gun_hold/blend_amount"), 1.0), "жоғарғы дене тапанша ұстап тұр")
	await _aim_at(target.global_position + Vector3.UP * 1.2)
	var ammo0 := player.ammo
	var hit_target: Array = [null]
	var on_shot := func(t: Node) -> void: hit_target[0] = t
	player.shot_fired.connect(on_shot)
	await _press("attack")
	await _frames(3)
	_check(player.ammo == ammo0 - 1 and player.shots_fired >= 1, "бір оқ атылды (%d/%d)" % [player.ammo, player.magazine_size])
	_check(hit_target[0] == target, "оқ манекенге тиді")
	_check(target.ragdoll.is_ragdoll(), "оқ тиген манекен құлады")
	var shot_fx := lab.find_children("*", "GunFx", true, false)
	_check(shot_fx.size() >= 1, "ату әсері (жарқыл, із) пайда болды")
	await _wait_until(func() -> bool: return not target.is_down(), 900)
	# Оқты таусып, өзі оқтайды. Empty the magazine; the next press reloads.
	while player.ammo > 0:
		player._fire_cd = 0.0
		player.fire()
		await _frames(2)
	await _frames(20)
	await _press("attack")
	await _frames(2)
	_check(player.is_reloading(), "оқ біткенде басса, оқтай бастады")
	var reloaded := await _wait_until(func() -> bool: return player.ammo == player.magazine_size, 200)
	_check(reloaded >= 0 and not player.is_reloading(), "оқталды: %d/%d (%.1f с)" % [player.ammo, player.magazine_size, reloaded / 60.0])
	player.fire()
	await _frames(2)
	await _press("reload")
	await _frames(4)
	_check(player.is_reloading(), "R пернесі тапаншаны оқтайды")
	await _wait_until(func() -> bool: return not player.is_reloading(), 200)
	player.shot_fired.disconnect(on_shot)

	print("== жәшік пен бөшке (crates and barrels)")
	var crate := lab.get_node("Arena/Crate4") as BalaDestructible
	_arm(&"sword")
	var cpos := crate.get_node("Body").global_position as Vector3
	await _stand(Vector3(cpos.x, 0.0, cpos.z) + Vector3(1.4, 0, 0), Vector3(cpos.x, 0.0, cpos.z))
	for k in 2:
		Input.action_press("attack")
		await _frames(2)
		Input.action_release("attack")
		await _frames(30)
	await _frames(60)
	_check(not is_instance_valid(crate) or crate.is_broken, "қылышпен екі шапқанда жәшік сынды")
	var barrel := lab.get_node("Arena/Barrel1") as BalaDestructible
	var bpos := barrel.get_node("Body").global_position as Vector3
	var near := _dummy("Dummy_Talk")
	await _park(near, Vector3(bpos.x + 1.8, 0.0, bpos.z + 0.5), Vector3(bpos.x, 0.0, bpos.z))
	await _stand(Vector3(bpos.x - 10.0, 0.0, bpos.z), Vector3(bpos.x, 0.0, bpos.z))
	_arm(&"pistol")
	await _frames(10)
	await _aim_at(bpos)
	player._fire_cd = 0.0
	if player.ammo == 0:
		player.ammo = player.magazine_size
	player.fire()
	player._fire_cd = 0.0
	await _frames(20)
	player.fire()
	var boom := await _wait_until(func() -> bool: return near.ragdoll.is_ragdoll(), 90)
	_check(not is_instance_valid(barrel) or barrel.is_broken, "оқ тиген бөшке жарылды")
	_check(boom >= 0, "бөшке жарылысы жанындағы манекенді ұшырды")
	await _wait_until(func() -> bool: return not near.is_down(), 900)

	print("== жарылыс кейіпкерді құлатады (blast on the player)")
	var b2 := lab.get_node("Arena/Barrel3") as BalaDestructible
	var b2pos := b2.get_node("Body").global_position as Vector3
	await _stand(Vector3(b2pos.x + 1.6, 0.0, b2pos.z), Vector3(b2pos.x, 0.0, b2pos.z))
	b2.apply_damage(100.0, b2pos)
	print("    barrel3 broken=", b2.is_broken, " player->barrel ", player.global_position.distance_to(b2pos))
	var fell := await _wait_until(func() -> bool: return player.ragdoll.is_ragdoll(), 60)
	_check(fell >= 0, "жанындағы бөшке жарылғанда кейіпкер құлады")
	var back := await _wait_until(func() -> bool: return not player.is_down(), 900)
	_check(back >= 0 and player.state == &"move", "кейіпкер қайта тұрды")

	print("== «Маған жарылыс» қайта-қайта басылса да кейіпкер тұрады (repeated blasts)")
	var hb := lab.get_node("HitButtons")
	await _stand(Vector3(-20, 0, 22), Vector3(-20, 0, 26))
	for gap in [6, 10, 20, 35, 50, 8, 70, 15]:
		hb.blast_near_player()
		await _frames(gap)
	var bup := await _wait_until(func() -> bool: return not player.is_down() and player.state == &"move", 900)
	_check(bup >= 0, "8 жарылыстан кейін кейіпкер қайта тұрды (%d кадр)" % bup)
	await _stand(Vector3(-20, 0, 22), Vector3(-20, 0, 26))
	var bp0 := player.global_position
	Input.action_press("move_forward")
	await _frames(30)
	Input.action_release("move_forward")
	_check(player.global_position.distance_to(bp0) > 1.0, "жарылыстардан кейін кейіпкер жүреді (%.2f м)" % player.global_position.distance_to(bp0))

	print("== кітапханадағы 101 анимация кейіпкерде (all library clips on the player)")
	player.equip(&"fists")
	await _stand(Vector3(0, 0, 2), Vector3(0, 0, 0))
	var infos := LibraryClips.get_infos()
	_check(infos.size() == 101, "clips.json: 101 анимация (%d)" % infos.size())
	var bad: Array[String] = []
	for info in infos:
		var n := StringName(info["name"])
		if not player.play_emote(n):
			bad.append(String(n))
			continue
		await _frames(3)
		var cur := player._playback.get_current_node()
		var node := (player.anim_tree.tree_root as AnimationNodeStateMachine).get_node(&"Emote") as AnimationNodeAnimation
		if cur != &"Emote" or node.animation != StringName("lib/" + n) or player.state != &"emote":
			bad.append(String(n))
	_check(bad.is_empty(), "101 анимацияның бәрі кейіпкерде ойнады (қате: %s)" % str(bad))

	print("== әр анимацияда дене капсуладан шықпайды (mesh stays on the capsule)")
	# Әр анимацияны басынан аяғына дейін (ең көбі 3 с) ойнатып, жамбас пен капсуланың
	# көлденең арақашықтығын өлшейміз. Play each clip through (max 3 s) and measure
	# how far the hips get from the capsule.
	var worst := 0.0
	var worst_clip := ""
	var far: Array[String] = []
	var travelled := {}
	Engine.time_scale = 3.0
	for info in infos:
		var n := StringName(info["name"])
		await _stand(Vector3(-20, 0, 26), Vector3(-20, 0, 30))
		var clip_start := player.global_position
		player.play_emote(n)
		var clip_worst := 0.0
		var frames := int(minf(float(info.get("length", 2.0)), 3.0) * 60.0 / 3.0) + 4
		for f in frames:
			await physics_frame
			clip_worst = maxf(clip_worst, _hip_offset())
		player.stop_emote()
		travelled[String(n)] = Vector2(clip_start.x, clip_start.z).distance_to(Vector2(player.global_position.x, player.global_position.z))
		if clip_worst > worst:
			worst = clip_worst
			worst_clip = String(n)
		if clip_worst > 0.6:
			far.append("%s %.2f" % [n, clip_worst])
	Engine.time_scale = 1.0
	_check(far.is_empty(), "101 анимацияда жамбас капсуладан 0.6 м-ден алыс кетпеді (ең көбі %.2f м, %s; алыс: %s)" % [worst, worst_clip, str(far)])
	_check(travelled.get("Roll_RM", 0.0) > 3.0 and travelled.get("Sword_Dash_RM", 0.0) > 2.5, "алға жылжитын анимацияда капсула да жылжиды (Roll_RM %.1f м, Sword_Dash_RM %.1f м)" % [travelled.get("Roll_RM", 0.0), travelled.get("Sword_Dash_RM", 0.0)])
	_check(travelled.get("Idle_Loop", 9.0) < 0.05 and travelled.get("Dance_Loop", 9.0) < 0.05, "орнында ойнайтын анимацияда капсула орнында тұрады")

	print("== тізімнен кез келген анимация басылса, кейін кейіпкер жүреді (moves after every clip)")
	var ui0 := lab.get_node("GameButtons")
	var stuck: Array[String] = []
	for info in infos:
		var n := StringName(info["name"])
		await _stand(Vector3(-20, 0, 24), Vector3(-20, 0, 28))
		if not ui0.play_clip(n):
			stuck.append("%s (ойнамады)" % n)
			continue
		await _frames(20)
		var p0 := player.global_position
		Input.action_press("move_forward")
		await _frames(25)
		Input.action_release("move_forward")
		var moved := Vector2(p0.x, p0.z).distance_to(Vector2(player.global_position.x, player.global_position.z))
		if moved < 0.4 or player.get_emote() != &"" or player.state == &"emote" or player.is_down():
			stuck.append("%s %.2f м" % [n, moved])
	_check(stuck.is_empty(), "101 анимацияның әрқайсысынан кейін кейіпкер жүреді, қатып қалмайды (қатқаны: %s)" % str(stuck))

	print("== қабырғадан өтпейді (walls stop the body)")
	var wall := StaticBody3D.new()
	var wcs := CollisionShape3D.new()
	var wbox := BoxShape3D.new()
	wbox.size = Vector3(8, 3, 0.4)
	wcs.shape = wbox
	wall.add_child(wcs)
	lab.add_child(wall)
	wall.global_position = Vector3(-20, 1.5, 28.2) # беті z = 28.0 (wall face at z = 28)
	await _frames(2)
	var through: Array[String] = []
	for clip in [&"Roll_RM", &"Sword_Dash_RM", &"Hit_Knockback_RM", &"Sword_Regular_Combo", &"Shield_Dash_RM"]:
		await _stand(Vector3(-20, 0, 26.6), Vector3(-20, 0, 30))
		if clip == &"Hit_Knockback_RM":
			player._yaw = PI # артқа ұшады, сондықтан арқасы қабырғаға (it flies backwards)
			player._apply_visual_rotation()
		player.play_emote(clip)
		var deepest := -9.0
		for f in 150:
			await physics_frame
			deepest = maxf(deepest, player.global_position.z + 0.3 - 28.0)
			deepest = maxf(deepest, _hip_world().z - 28.0)
		player.stop_emote()
		if deepest > 0.05:
			through.append("%s %.2f" % [clip, deepest])
	_arm(&"sword")
	await _stand(Vector3(-20, 0, 26.8), Vector3(-20, 0, 30))
	var deepest_sword := -9.0
	for k in 3:
		Input.action_press("attack")
		await _frames(2)
		Input.action_release("attack")
		for f in 30:
			await physics_frame
			deepest_sword = maxf(deepest_sword, maxf(player.global_position.z + 0.3, _hip_world().z) - 28.0)
	await _wait_until(func() -> bool: return player._attack_step == 0, 200)
	if deepest_sword > 0.05:
		through.append("қылыш комбосы %.2f" % deepest_sword)
	_check(through.is_empty(), "домалау, шабу, ұшу кезінде дене де, капсула да қабырғадан өтпеді (%s)" % str(through))
	# Қабырғаға жүгіріп барғанда аяқ ұшы, қол, бас қабырғаға кірмейді.
	# Running into the wall: toes, hands and head stay out of it.
	var poke: Array[String] = []
	var poke_worst := 0.0
	for w in [&"fists", &"sword", &"pistol"]:
		_arm(w)
		player.equip(w)
		for mode in ["walk", "run", "sprint"]:
			await _stand(Vector3(-20, 0, 25.5), Vector3(-20, 0, 30))
			player._cam_yaw = 180.0
			await _frames(3)
			if mode != "run":
				Input.action_press(mode)
			Input.action_press("move_forward")
			var deep := -9.0
			for f in 110:
				await physics_frame
				for b in player.skeleton.get_bone_count():
					var bn := player.skeleton.get_bone_name(b)
					if bn == "root" or bn.begins_with("ik_"):
						continue
					var bp := player.skeleton.global_transform * player.skeleton.get_bone_global_pose(b).origin
					deep = maxf(deep, bp.z - 28.0)
			Input.action_release("move_forward")
			Input.action_release("walk")
			Input.action_release("sprint")
			poke_worst = maxf(poke_worst, deep)
			if deep > 0.12:
				poke.append("%s %s %.2f" % [w, mode, deep])
	player._cam_yaw = 0.0
	_check(poke.is_empty(), "қабырғаға жүгіріп барғанда аяқ-қол қабырғаға кірмейді (ең терең %.2f м; %s)" % [poke_worst, str(poke)])
	var cam := player.get_node("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	var hip_on_screen := cam.is_position_in_frustum(_hip_world()) and not cam.is_position_behind(_hip_world())
	_check(hip_on_screen, "камера кейіпкерге қарап тұр (кейіпкер экранда)")
	wall.queue_free()
	player.equip(&"fists")
	player.play_emote(&"Dance_Loop")
	await _frames(20)
	Input.action_press("move_forward")
	await _frames(6)
	Input.action_release("move_forward")
	await _frames(10)
	_check(player.get_emote() == &"" and player.state != &"emote", "жүре бастағанда анимация тоқтады")
	var ui := lab.get_node("GameButtons")
	ui.toggle_panel()
	await _frames(2)
	_check((ui.get("_list") as VBoxContainer).get_child_count() == 101, "анимациялар тізімінде 101 батырма")
	_check(ui.play_clip(&"Sword_Regular_A"), "тізімнен басу кейіпкерде ойнатады")
	await _frames(80)

	lab.queue_free()
	await _frames(5)

	print("== мәзір мен браузер (menu and browser)")
	var menu: Node = load("res://scenes/menu.tscn").instantiate()
	root.add_child(menu)
	await _frames(5)
	_check(menu.find_child("Play", true, false) != null and menu.find_child("Browse", true, false) != null, "мәзірде екі батырма")
	menu.queue_free()
	await _frames(3)
	var browser: Node = load("res://scenes/anim_browser.tscn").instantiate()
	root.add_child(browser)
	await _frames(5)
	var counts := []
	var failed: Array[String] = []
	var out_of_view: Array[String] = []
	for i in 2:
		browser.select_set(i)
		await _frames(3)
		var names: Array = browser.get_clip_names()
		counts.append(names.size())
		Engine.time_scale = 4.0
		for n in names:
			if not browser.play_clip(n):
				failed.append(str(n))
			var bap := browser.get("anim_player") as AnimationPlayer
			var blen: float = minf(bap.get_animation(n).length, 3.0) if bap != null and bap.has_animation(n) else 1.0
			# Камера ілесуге уақыт алады: 0.4 с кейін және анимация бойы тексереміз.
			# Give the camera 0.4 s to follow, then sample through the clip.
			var seen_out := false
			var t := 0.0
			for step in [0.4, 0.3, 0.3, 0.3, 0.3, 0.3, 0.3, 0.3, 0.3, 0.3]:
				if t > maxf(blen, 0.4):
					break
				await create_timer(step).timeout
				t += step
				var bc := browser.get("_cam") as Camera3D
				var bsk := browser.get("skeleton") as Skeleton3D
				var hid: int = browser.get("_hip")
				if bc != null and bsk != null and hid >= 0:
					var hp := bsk.global_transform * bsk.get_bone_global_pose(hid).origin
					if not bc.is_position_in_frustum(hp):
						seen_out = true
			if seen_out:
				out_of_view.append(str(n))
		Engine.time_scale = 1.0
	_check(counts == [101, 95], "браузерде 101 + 95 анимация (%s)" % str(counts))
	_check(failed.is_empty(), "196 анимацияның бәрі браузерде ойнады (қате: %s)" % str(failed))
	_check(out_of_view.is_empty(), "браузерде 196 анимацияның әрқайсысында кейіпкер экранда (шыққаны: %s)" % str(out_of_view))
	browser.queue_free()
	await _frames(3)

	print("")
	print("RESULT: %s (%d checks, %d failures)" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(1 if failures > 0 else 0)
