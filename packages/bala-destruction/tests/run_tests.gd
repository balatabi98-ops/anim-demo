extends SceneTree
## Automated tests for Bala Destruction.
## Run: godot --headless --path . -s res://tests/run_tests.gd
## Exit code 0 = all passed.

var passed := 0
var failed := 0
var _section := ""


func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("  FAIL [%s] %s" % [_section, msg])


func section(name: String) -> void:
	_section = name
	print("- ", name)


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func():
		printerr("TIMEOUT")
		quit(2))
	_run.call_deferred()


func _run() -> void:
	test_fracture_box()
	test_fracture_cylinder_sphere()
	test_fracture_indexed_and_concave()
	test_fracture_bad_input()
	test_impact_bias()
	test_save_load()
	await test_destructible_damage()
	await test_runtime_fracture_and_scale()
	await test_lifetime_pool_and_limit()
	await test_explosion()
	await test_explosion_body_receiver()
	await test_line_of_sight()
	await test_chain_reaction()
	await test_impact_break()
	await test_example_scene()
	print("")
	print("RESULT: %d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)


# --------------------------------------------------------------------------- helpers

func wait_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func new_world() -> Node3D:
	if current_scene != null:
		var old := current_scene
		current_scene = null
		old.queue_free()
		await process_frame
	var w := Node3D.new()
	w.name = "World"
	root.add_child(w)
	current_scene = w
	var floor := StaticBody3D.new()
	floor.name = "Floor"
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(100, 1, 100)
	cs.shape = sh
	floor.add_child(cs)
	floor.position = Vector3(0, -0.5, 0)
	w.add_child(floor)
	await process_frame
	return w


func make_box_destructible(size: Vector3, pos: Vector3, rigid := false, pieces := 12, bake := true) -> BalaDestructible:
	var d := BalaDestructible.new()
	d.position = pos
	var body: CollisionObject3D = RigidBody3D.new() if rigid else StaticBody3D.new()
	body.name = "Body"
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.RED
	mi.material_override = mat
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	d.add_child(body)
	d.piece_count = pieces
	if bake:
		d.bake()
	return d


func box_volume(s: Vector3) -> float:
	return s.x * s.y * s.z


# --------------------------------------------------------------------------- fracture

func test_fracture_box() -> void:
	section("fracture: box")
	var box := BoxMesh.new()
	box.size = Vector3(2, 1, 0.5)
	var t := Time.get_ticks_usec()
	var data := BalaFracture.fracture(box, 12, 1)
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	print("  12 pieces of a box in %.1f ms" % ms)
	check(data != null, "data made")
	check(data.get_piece_count() == 12, "12 pieces (got %d)" % data.get_piece_count())
	check(absf(data.total_volume - 1.0) < 0.005, "volume kept (got %f)" % data.total_volume)
	var grown := AABB(Vector3(-1, -0.5, -0.25), Vector3(2, 1, 0.5)).grow(0.001)
	var all_inside := true
	var uv_ok := true
	var winding_ok := true
	var outer_faces := 0
	var inner_faces := 0
	for i in data.get_piece_count():
		for p in data.shapes[i].points:
			if not grown.has_point(p + data.centers[i]):
				all_inside = false
		var kinds := data.get_surface_kinds(i)
		check(kinds.size() == data.meshes[i].get_surface_count(), "surface kinds match surfaces")
		for s in data.meshes[i].get_surface_count():
			var arr := data.meshes[i].surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			check(arr[Mesh.ARRAY_TANGENT] != null, "tangents made")
			for k in range(0, v.size(), 3):
				# Godot: clockwise front faces -> geometric normal opposite to the vertex normal.
				if (v[k + 1] - v[k]).cross(v[k + 2] - v[k]).normalized().dot(n[k]) > -0.99:
					winding_ok = false
			if kinds[s] == BalaFractureData.SURFACE_OUTER:
				outer_faces += 1
				for q in uv:
					if q.x < -0.001 or q.x > 1.001 or q.y < -0.001 or q.y > 1.001:
						uv_ok = false
			else:
				inner_faces += 1
	check(all_inside, "all piece points inside the box")
	check(uv_ok, "outer UVs stay in the BoxMesh 0..1 range")
	check(winding_ok, "triangles face outward (Godot winding)")
	check(outer_faces > 0 and inner_faces > 0, "has outer and inner surfaces")
	var again := BalaFracture.fracture(box, 12, 1)
	check(again.centers == data.centers, "same seed -> same pieces")
	var other := BalaFracture.fracture(box, 12, 2)
	check(other.centers != data.centers, "other seed -> other pieces")
	var one := BalaFracture.fracture(box, 1, 0)
	check(one.get_piece_count() == 1 and absf(one.total_volume - 1.0) < 0.001, "1 piece = whole box")
	var many := BalaFracture.fracture(box, 64, 3)
	check(many.get_piece_count() == 64 and absf(many.total_volume - 1.0) < 0.01, "64 pieces keep volume (%d, %f)" % [many.get_piece_count(), many.total_volume])


func test_fracture_cylinder_sphere() -> void:
	section("fracture: cylinder and sphere (convex hull)")
	var cyl := CylinderMesh.new()
	cyl.radial_segments = 16
	cyl.rings = 1
	var t := Time.get_ticks_usec()
	var data := BalaFracture.fracture(cyl, 12, 4)
	print("  12 pieces of a 16-sided cylinder in %.1f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	var expected := 0.5 * 16 * 0.25 * sin(TAU / 16) * 2.0
	check(data.get_piece_count() == 12, "cylinder: 12 pieces")
	check(absf(data.total_volume - expected) / expected < 0.01, "cylinder volume %f ~ %f" % [data.total_volume, expected])
	var sph := SphereMesh.new()
	t = Time.get_ticks_usec()
	var sd := BalaFracture.fracture(sph, 16, 5)
	print("  16 pieces of a default sphere in %.1f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	var sv := 4.0 / 3.0 * PI * 0.125
	check(sd.get_piece_count() == 16, "sphere: 16 pieces")
	check(sd.total_volume > sv * 0.88 and sd.total_volume < sv * 1.001, "sphere volume %f ~ %f" % [sd.total_volume, sv])


func test_fracture_indexed_and_concave() -> void:
	section("fracture: ArrayMesh with indices, concave mesh")
	# Wedge (triangular prism) with an index buffer and no UVs.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(0, 1, 1)]
	for p in pts:
		st.add_vertex(p)
	for idx in [0, 2, 1, 3, 4, 5, 0, 1, 4, 0, 4, 3, 0, 3, 5, 0, 5, 2, 1, 2, 5, 1, 5, 4]:
		st.add_index(idx)
	var mesh := st.commit()
	var data := BalaFracture.fracture(mesh, 6, 1)
	check(data != null and data.get_piece_count() == 6, "wedge: 6 pieces")
	check(data != null and absf(data.total_volume - 0.5) < 0.005, "wedge volume 0.5")
	# L shape made of two boxes: fractured as its convex hull (documented).
	var a := BoxMesh.new()
	a.size = Vector3(2, 1, 1)
	var b := BoxMesh.new()
	b.size = Vector3(1, 1, 1)
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	st2.append_from(a, 0, Transform3D(Basis(), Vector3(0, 0.5, 0)))
	st2.append_from(b, 0, Transform3D(Basis(), Vector3(-0.5, 1.5, 0)))
	var lmesh := st2.commit()
	var ld := BalaFracture.fracture(lmesh, 8, 1)
	check(ld != null and ld.get_piece_count() == 8, "L shape fractures")
	# Hull of the L = 2 + 1 + the 0.5 wedge that fills the inner corner.
	check(ld != null and absf(ld.total_volume - 3.5) < 0.02, "L shape uses convex hull volume (3.5, got %f)" % (ld.total_volume if ld else 0.0))


func test_fracture_bad_input() -> void:
	section("fracture: bad input")
	print("  (the 2 errors printed next are expected)")
	check(BalaFracture.fracture(null, 5) == null, "null mesh -> null")
	check(BalaFracture.fracture(PlaneMesh.new(), 5) == null, "flat mesh -> null")


func test_impact_bias() -> void:
	section("fracture: impact bias")
	var box := BoxMesh.new()
	box.size = Vector3(4, 2, 0.4)
	var impact := Vector3(-1.5, 0.5, 0)
	var data := BalaFracture.fracture(box, 24, 9, {"impact_point": impact, "impact_bias": 0.8})
	var plain := BalaFracture.fracture(box, 24, 9)
	var near_biased := 0
	var near_plain := 0
	var vol_biased := 0.0
	var vol_plain := 0.0
	for i in data.get_piece_count():
		if data.centers[i].distance_to(impact) < 1.0:
			near_biased += 1
			vol_biased += data.volumes[i]
	for i in plain.get_piece_count():
		if plain.centers[i].distance_to(impact) < 1.0:
			near_plain += 1
			vol_plain += plain.volumes[i]
	check(near_biased > near_plain, "more pieces near the hit with bias (%d vs %d)" % [near_biased, near_plain])
	check(near_biased > 0 and near_plain > 0 and vol_biased / near_biased < vol_plain / near_plain, "pieces near the hit are smaller with bias")
	check(absf(data.total_volume - 3.2) < 0.02, "volume kept with bias")


func test_save_load() -> void:
	section("fracture data: save and load")
	var box := BoxMesh.new()
	var data := BalaFracture.fracture(box, 10, 3)
	var path := "user://bala_test_fracture.tres"
	check(ResourceSaver.save(data, path) == OK, "saved")
	var loaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as BalaFractureData
	check(loaded != null, "loaded as BalaFractureData")
	if loaded != null:
		check(loaded.get_piece_count() == 10, "piece count kept")
		var same := loaded.volumes.size() == data.volumes.size()
		for i in mini(loaded.volumes.size(), data.volumes.size()):
			if not is_equal_approx(loaded.volumes[i], data.volumes[i]) or not loaded.centers[i].is_equal_approx(data.centers[i]):
				same = false
		check(same, "numbers kept")
		check(loaded.meshes[0].get_surface_count() == data.meshes[0].get_surface_count(), "meshes kept")
		check(loaded.shapes[0].points.size() == data.shapes[0].points.size(), "shapes kept")
		check(loaded.get_surface_kinds(0) == data.get_surface_kinds(0), "surface kinds kept")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


# --------------------------------------------------------------------------- destructible

func test_destructible_damage() -> void:
	section("destructible: damage, break, pieces")
	var w := await new_world()
	var d := make_box_destructible(Vector3(2, 2, 0.5), Vector3(0, 1, 0), false, 12)
	var inner := StandardMaterial3D.new()
	d.interior_material = inner
	d.health = 50.0
	d.damage_threshold = 5.0
	w.add_child(d)
	await process_frame
	check(d.is_in_group(BalaDestructible.GROUP), "joins the group")
	var dmg := [0]
	var brk := [0]
	d.damaged.connect(func(_a, _p): dmg[0] += 1)
	d.broken.connect(func(_p): brk[0] += 1)
	d.apply_damage(3.0)
	check(d.health == 50.0 and dmg[0] == 0, "below threshold ignored")
	d.apply_damage(20.0, Vector3(0, 1, 0.25))
	check(is_equal_approx(d.health, 30.0) and dmg[0] == 1 and not d.is_broken, "damaged, not broken")
	var before := BalaDebris.get_active_count()
	d.apply_damage(40.0, Vector3(0, 1, 0.25), Vector3(0, 0, -30))
	check(d.is_broken and brk[0] == 1, "broken signal")
	check(BalaDebris.get_active_count() - before == 12, "12 pieces spawned (got %d)" % (BalaDebris.get_active_count() - before))
	d.apply_damage(100.0)
	check(brk[0] == 1, "breaks only once")
	var mgr := BalaDebris.get_instance(w)
	var piece := mgr.get_child(mgr.get_child_count() - 1) as RigidBody3D
	var mi := piece.get_node("Mesh") as MeshInstance3D
	var kinds := d.fracture_data.get_surface_kinds(11)
	var mats_ok := true
	for s in kinds.size():
		var m := mi.get_surface_override_material(s)
		if kinds[s] == BalaFractureData.SURFACE_INNER and m != inner:
			mats_ok = false
		if kinds[s] == BalaFractureData.SURFACE_OUTER and (m == null or m == inner):
			mats_ok = false
	check(mats_ok, "outer and interior materials set")
	check(piece.collision_layer == 1 and piece.mass > 0.0, "piece body set up")
	var expected_pos := d.get_mesh_instance().global_transform * d.fracture_data.centers[11]
	check(piece.global_position.distance_to(expected_pos) < 0.001, "piece placed at its center")
	var pushed := 0
	for c in mgr.get_children():
		if (c as RigidBody3D).linear_velocity.z < -0.5:
			pushed += 1
	check(pushed >= 6, "hit impulse pushes pieces (%d)" % pushed)
	await process_frame
	check(not is_instance_valid(d), "intact object freed")
	await wait_physics(120)
	var resting := true
	for c in mgr.get_children():
		if (c as Node3D).global_position.y < -0.3:
			resting = false
	check(resting, "pieces rest on the floor (no falling through)")
	# Hide-instead-of-free mode.
	var d2 := make_box_destructible(Vector3(1, 1, 1), Vector3(5, 0.5, 0))
	d2.free_on_break = false
	w.add_child(d2)
	await process_frame
	d2.break_apart()
	check(is_instance_valid(d2) and not d2.visible and d2.process_mode == Node.PROCESS_MODE_DISABLED, "free_on_break off: hidden and disabled")
	# Inspector bake button.
	var d3 := make_box_destructible(Vector3(1, 1, 1), Vector3(-5, 0.5, 0), false, 7, false)
	check(d3.fracture_data == null, "not baked yet")
	d3.bake_fracture = true
	check(d3.fracture_data != null and d3.fracture_data.get_piece_count() == 7, "bake_fracture button bakes")
	d3.free()


func test_runtime_fracture_and_scale() -> void:
	section("destructible: runtime fracture, scale, small-piece skip")
	var w := await new_world()
	BalaDebris.clear_all()
	var d := make_box_destructible(Vector3(1, 1, 1), Vector3(0, 0.5, 0), false, 9, false)
	w.add_child(d)
	await process_frame
	var t := Time.get_ticks_usec()
	d.apply_damage(1000.0, Vector3(0.4, 0.9, 0.5))
	print("  runtime fracture + spawn of 9 pieces: %.1f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	check(BalaDebris.get_active_count() == 9, "runtime fracture spawned 9 pieces (%d)" % BalaDebris.get_active_count())
	BalaDebris.clear_all()
	var s := make_box_destructible(Vector3(1, 1, 1), Vector3(3, 1, 0), false, 6)
	s.scale = Vector3(2, 2, 2)
	w.add_child(s)
	await process_frame
	s.break_apart()
	var mgr := BalaDebris.get_instance(w)
	var total_vol := 0.0
	for c in mgr.get_children():
		var body := c as RigidBody3D
		var shape := (body.get_node("Shape") as CollisionShape3D).shape as ConvexPolygonShape3D
		var box := AABB(shape.points[0], Vector3.ZERO)
		for p in shape.points:
			box = box.expand(p)
		total_vol += box.get_volume()
		check((body.get_node("Mesh") as Node3D).scale.is_equal_approx(Vector3(2, 2, 2)), "visual scaled x2")
	check(total_vol > 8.0 * 0.9, "collision shapes scaled x2 (bbox volume %f >= ~8)" % total_vol)
	BalaDebris.clear_all()
	var tiny := make_box_destructible(Vector3(1, 1, 1), Vector3(-3, 0.5, 0), false, 30)
	tiny.skip_pieces_smaller_than = 0.3
	w.add_child(tiny)
	await process_frame
	tiny.break_apart()
	var n := BalaDebris.get_active_count()
	check(n > 0 and n < 30, "small pieces skipped (%d of 30 kept)" % n)
	BalaDebris.clear_all()


func test_lifetime_pool_and_limit() -> void:
	section("debris: lifetime, fade, pool, limit, scene change")
	var w := await new_world()
	BalaDebris.clear_all()
	var d := make_box_destructible(Vector3(1, 1, 1), Vector3(0, 0.5, 0), false, 8)
	d.piece_lifetime = 0.3
	d.piece_fade_time = 0.2
	w.add_child(d)
	await process_frame
	d.break_apart()
	check(BalaDebris.get_active_count() == 8, "8 alive")
	await wait_physics(20)  # ~0.33 s: fading
	var mgr := BalaDebris.get_instance(w)
	var shrinking := false
	for c in mgr.get_children():
		var sc := (c.get_node("Mesh") as Node3D).scale
		if sc.x < 0.99:
			shrinking = true
	check(shrinking, "pieces shrink while fading")
	await wait_physics(30)
	check(BalaDebris.get_active_count() == 0, "all removed after lifetime + fade")
	check(BalaDebris.get_pooled_count() == 8, "8 bodies kept in the pool (%d)" % BalaDebris.get_pooled_count())
	var d2 := make_box_destructible(Vector3(1, 1, 1), Vector3(0, 0.5, 0), false, 5)
	w.add_child(d2)
	await process_frame
	d2.break_apart()
	check(BalaDebris.get_pooled_count() == 3 and BalaDebris.get_active_count() == 5, "pool reused (pool %d)" % BalaDebris.get_pooled_count())
	BalaDebris.clear_all()
	var old_limit := BalaDebris.max_active_pieces
	BalaDebris.max_active_pieces = 10
	var big := make_box_destructible(Vector3(3, 3, 0.4), Vector3(0, 1.5, 0), false, 40)
	big.piece_lifetime = 0.0
	w.add_child(big)
	await process_frame
	big.break_apart()
	check(BalaDebris.get_active_count() == 10, "limit holds: 10 alive (%d)" % BalaDebris.get_active_count())
	BalaDebris.max_active_pieces = old_limit
	var kill := make_box_destructible(Vector3(1, 1, 1), Vector3(20, 0.5, 20), false, 4)
	w.add_child(kill)
	await process_frame
	BalaDebris.clear_all()
	var old_kill := BalaDebris.kill_height
	BalaDebris.kill_height = 0.4
	kill.break_apart()
	await wait_physics(30)
	check(BalaDebris.get_active_count() < 4, "pieces below kill height removed")
	BalaDebris.kill_height = old_kill
	# Changing scene frees the manager and its debris.
	await new_world()
	check(BalaDebris.get_active_count() == 0, "new scene starts with no debris")


func test_explosion() -> void:
	section("explosion: push, damage, falloff, destructibles")
	var w := await new_world()
	BalaDebris.clear_all()
	var near := RigidBody3D.new()
	var far := RigidBody3D.new()
	var frozen := RigidBody3D.new()
	for b in [near, far, frozen]:
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.3
		cs.shape = sh
		b.add_child(cs)
		b.gravity_scale = 0.0
		w.add_child(b)
	near.global_position = Vector3(2, 1, 0)
	far.global_position = Vector3(9, 1, 0)
	frozen.global_position = Vector3(-2, 1, 0)
	frozen.freeze = true
	var target := Node3D.new()
	target.set_script(load("res://tests/damage_target.gd"))
	var target_body := StaticBody3D.new()
	var tcs := CollisionShape3D.new()
	var tsh := BoxShape3D.new()
	tcs.shape = tsh
	target_body.add_child(tcs)
	target.add_child(target_body)
	target.position = Vector3(0, 1, 2.5)
	w.add_child(target)
	var d := make_box_destructible(Vector3(1, 1, 1), Vector3(0, 1, -2), false, 8)
	d.health = 30.0
	w.add_child(d)
	await wait_physics(2)

	var e := BalaExplosion.new()
	e.radius = 5.0
	e.force = 10.0
	e.damage = 100.0
	e.upward_bias = 0.0
	e.free_after = 0.3
	e.position = Vector3(0, 1, 0)
	var got := [false]
	e.exploded.connect(func(_p): got[0] = true)
	w.add_child(e)
	check(got[0] and e.has_exploded, "exploded on ready")
	await wait_physics(1)
	check(near.linear_velocity.x > 1.0, "near body pushed away (v=%s)" % near.linear_velocity)
	check(absf(near.linear_velocity.x - 10.0 * 0.6) < 0.5, "falloff: 60%% push at 2 m of 5 m (v=%f)" % near.linear_velocity.x)
	check(far.linear_velocity.length() < 0.001, "far body untouched")
	check(frozen.linear_velocity.length() < 0.001, "frozen body untouched")
	var hits: Array = target.hits
	check(hits.size() == 1, "damage receiver called once (%d)" % hits.size())
	if hits.size() == 1:
		check(absf(hits[0][0] - 50.0) < 1.0, "damage falls off: ~50 at 2.5 m (%f)" % hits[0][0])
		check((hits[0][2] as Vector3).z > 0.0, "impulse given to receiver points away")
	check(not is_instance_valid(d) or d.is_broken, "destructible in range broken")
	var mgr := BalaDebris.get_instance(w)
	var away := 0
	for c in mgr.get_children():
		if (c as RigidBody3D).linear_velocity.z < 0.0:
			away += 1
	check(away == mgr.get_child_count() and away > 0, "all pieces fly away from the blast (%d)" % away)
	e.explode()
	check(target.hits.size() == 1, "explode() twice does nothing")
	await wait_physics(30)
	check(not is_instance_valid(e), "explosion freed itself")
	var e2 := BalaExplosion.spawn(w, Vector3(9, 1, 0), 2.0, 5.0, 10.0)
	await wait_physics(1)
	check(e2.has_exploded and far.linear_velocity.length() > 0.1, "static spawn() helper works")


func test_explosion_body_receiver() -> void:
	section("explosion: body that is its own damage receiver")
	var w := await new_world()
	var body := CharacterBody3D.new()
	body.set_script(load("res://tests/damage_body.gd"))
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	cs.shape = sh
	body.add_child(cs)
	body.position = Vector3(2, 1, 0)
	w.add_child(body)
	await wait_physics(2)
	var e := BalaExplosion.new()
	e.radius = 5.0
	e.force = 10.0
	e.damage = 100.0
	e.position = Vector3(0, 1, 0)
	w.add_child(e)
	await wait_physics(1)
	check(body.hits.size() == 1, "character body gets explosion damage once (%d)" % body.hits.size())
	if body.hits.size() == 1:
		check((body.hits[0][2] as Vector3).x > 0.0, "impulse on body points away")


func test_line_of_sight() -> void:
	section("explosion: cover")
	var w := await new_world()
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.3, 3, 3)
	cs.shape = sh
	wall.add_child(cs)
	wall.position = Vector3(1.5, 1, 0)
	w.add_child(wall)
	var hidden := RigidBody3D.new()
	var hcs := CollisionShape3D.new()
	hcs.shape = SphereShape3D.new()
	hidden.add_child(hcs)
	hidden.gravity_scale = 0.0
	hidden.position = Vector3(3, 1, 0)
	w.add_child(hidden)
	var open := RigidBody3D.new()
	var ocs := CollisionShape3D.new()
	ocs.shape = SphereShape3D.new()
	open.add_child(ocs)
	open.gravity_scale = 0.0
	open.position = Vector3(-3, 1, 0)
	w.add_child(open)
	await wait_physics(2)
	var e := BalaExplosion.new()
	e.require_line_of_sight = true
	e.cover_mask = 1
	e.radius = 6.0
	e.position = Vector3(0, 1, 0)
	w.add_child(e)
	await wait_physics(1)
	check(hidden.linear_velocity.length() < 0.001, "body behind a wall is safe")
	check(open.linear_velocity.length() > 0.5, "body in the open is pushed")


func test_chain_reaction() -> void:
	section("chain reaction (barrels spawn explosions)")
	var w := await new_world()
	BalaDebris.clear_all()
	var blast := BalaExplosion.new()
	blast.radius = 3.0
	blast.damage = 80.0
	blast.delay = 0.05
	blast.builtin_flash = false
	var ps := PackedScene.new()
	ps.pack(blast)
	blast.free()
	var barrels: Array[BalaDestructible] = []
	for i in 3:
		var b := make_box_destructible(Vector3(0.8, 1.2, 0.8), Vector3(i * 2.0, 0.6, 0), true, 6, false)
		b.health = 20.0
		b.spawn_on_break = ps
		w.add_child(b)
		barrels.append(b)
	await wait_physics(2)
	barrels[0].apply_damage(50.0)
	check(barrels[0].is_broken and not barrels[1].is_broken, "first barrel broken, second waits for the delay")
	await wait_physics(30)
	check(not is_instance_valid(barrels[1]) or barrels[1].is_broken, "second barrel broken by the first blast")
	check(not is_instance_valid(barrels[2]) or barrels[2].is_broken, "third barrel broken by the second blast")


func test_impact_break() -> void:
	section("destructible: breaks on a hard landing")
	var w := await new_world()
	var crate := make_box_destructible(Vector3(1, 1, 1), Vector3(0, 12, 0), true, 6)
	crate.impact_break_speed = 8.0
	w.add_child(crate)
	var soft := make_box_destructible(Vector3(1, 1, 1), Vector3(3, 1.0, 0), true, 6)
	soft.impact_break_speed = 8.0
	w.add_child(soft)
	await wait_physics(150)
	check(not is_instance_valid(crate) or crate.is_broken, "crate dropped from 12 m breaks")
	check(is_instance_valid(soft) and not soft.is_broken, "crate dropped from 0.5 m survives")


func test_example_scene() -> void:
	section("example scene")
	if current_scene != null:
		var old := current_scene
		current_scene = null
		old.queue_free()
		await process_frame
	var err := change_scene_to_file("res://example/main.tscn")
	check(err == OK, "example scene loads")
	await process_frame
	await process_frame
	var main := current_scene
	check(main != null and main.name == "Main", "example is current scene")
	if main == null:
		return
	var destructibles := get_nodes_in_group(BalaDestructible.GROUP)
	check(destructibles.size() == 2 + 1 + 6 + 3, "12 destructibles in the example (%d)" % destructibles.size())
	var wall := main.get_node("BrickWall") as BalaDestructible
	check(wall.fracture_data != null and wall.fracture_data.get_piece_count() == 40, "wall is baked with 40 pieces")
	var c1 := main.get_node("Crate1") as BalaDestructible
	var c2 := main.get_node("Crate2") as BalaDestructible
	check(c1.fracture_data == c2.fracture_data and c1.fracture_data.resource_path.ends_with("crate_fracture.tres"), "crates share one saved fracture file")
	check((main.get_node("Crate4") as BalaDestructible).fracture_data == null, "left crates fracture at runtime")
	check((main.get_node("Barrel1") as BalaDestructible).fracture_data.resource_path.ends_with("barrel_fracture.tres"), "barrels share baked pieces")
	await wait_physics(30)
	check(not c1.is_broken, "stacked crates do not break by themselves")
	# Tap on the screen center = explosion where the ray hits.
	var vp_center := main.get_viewport().get_visible_rect().size * 0.5
	var hit_something: bool = main.fire_at_screen(vp_center)
	check(hit_something, "tap ray hits the scene")
	main.blast_index = 2
	main.explode_at(Vector3(0, 1.5, -1.2))
	check(wall.is_broken, "big blast breaks the wall")
	main.explode_at(Vector3(0, 0.8, 4.3))
	await wait_physics(60)
	var barrels_broken := 0
	for i in 3:
		var b = main.get_node_or_null("Barrel%d" % (i + 1))
		if b == null or b.is_broken:
			barrels_broken += 1
	check(barrels_broken == 3, "barrels blew up (%d of 3)" % barrels_broken)
	# Gun mode shot at a crate.
	main.gun_mode = true
	var crate := main.get_node_or_null("Crate4") as BalaDestructible
	if crate != null and not crate.is_broken:
		var hp := crate.health
		main.shoot({"collider": crate.get_node("Body"), "position": crate.global_position}, Vector3.FORWARD)
		check(crate.is_broken or crate.health < hp, "gun shot damages a crate")
	await wait_physics(240)
	check(BalaDebris.get_active_count() > 20, "debris alive in the example (%d)" % BalaDebris.get_active_count())
	main.reset_scene()
	await process_frame
	await process_frame
	var fresh := current_scene
	check(fresh != null and fresh != main, "reset reloads the scene")
	check(BalaDebris.get_active_count() == 0, "debris gone after reset")
	if fresh != null:
		check(not (fresh.get_node("BrickWall") as BalaDestructible).is_broken, "wall is back after reset")
