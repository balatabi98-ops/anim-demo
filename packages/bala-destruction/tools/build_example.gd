extends SceneTree
## Builds example/main.tscn (and bakes its fracture data).
## Run: godot --headless --path . -s res://tools/build_example.gd

var scene_root: Node3D


func _own(node: Node) -> void:
	node.owner = scene_root
	for c in node.get_children():
		_own(c)


func _mat(tex_path: String, uv_scale := Vector3.ONE, color := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if tex_path != "":
		m.albedo_texture = load(tex_path)
	m.albedo_color = color
	m.uv1_scale = uv_scale
	m.roughness = 0.9
	return m


func _static_box(name_: String, size: Vector3, pos: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = name_
	body.position = pos
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	return body


func _destructible(name_: String, body: CollisionObject3D, pos: Vector3) -> BalaDestructible:
	var d := BalaDestructible.new()
	d.name = name_
	d.position = pos
	d.add_child(body)
	return d


func _initialize() -> void:
	var inside := _mat("res://example/textures/inside.png", Vector3(1, 1, 1))
	var bricks := _mat("res://example/textures/bricks.png", Vector3(9, 4, 1))
	var crate_mat := _mat("res://example/textures/crate.png", Vector3(3, 2, 1))
	var barrel_mat := _mat("res://example/textures/barrel.png")
	var stone := _mat("res://example/textures/inside.png", Vector3(2, 2, 1), Color(0.85, 0.82, 0.78))
	var crack: AudioStream = load("res://example/sounds/crack.wav")
	var boom: AudioStream = load("res://example/sounds/explosion.wav")

	scene_root = Node3D.new()
	scene_root.name = "Main"
	scene_root.set_script(load("res://example/main.gd"))
	scene_root.set("explosion_sound", boom)

	# Environment and light.
	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky.sky_material = sky_mat
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	scene_root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.shadow_enabled = true
	scene_root.add_child(sun)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.position = Vector3(-6, 7, 15)
	scene_root.add_child(cam)

	# Floor.
	var floor_mat := _mat("", Vector3.ONE, Color(0.22, 0.3, 0.2))
	scene_root.add_child(_static_box("Floor", Vector3(60, 1, 60), Vector3(0, -0.5, 0), floor_mat))

	# Brick wall: baked, 40 pieces.
	var wall := _destructible("BrickWall", _static_box("Body", Vector3(6, 3, 0.4), Vector3(0, 1.5, 0), bricks), Vector3(0, 0, -2))
	wall.piece_count = 40
	wall.random_seed = 11
	wall.health = 60.0
	wall.mass = 400.0
	wall.interior_material = inside
	wall.break_sound = crack
	wall.piece_lifetime = 8.0
	scene_root.add_child(wall)
	wall.bake()

	# Two stone pillars (cylinders, convex hull path), baked.
	for k in 2:
		var body := StaticBody3D.new()
		body.name = "Body"
		body.position = Vector3(0, 1.75, 0)
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		var cm := CylinderMesh.new()
		cm.top_radius = 0.4
		cm.bottom_radius = 0.45
		cm.height = 3.5
		cm.radial_segments = 16
		cm.rings = 1
		mi.mesh = cm
		mi.material_override = stone
		body.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		cs.shape = cm.create_convex_shape()
		body.add_child(cs)
		var pillar := _destructible("Pillar%d" % (k + 1), body, Vector3(-4.5 + k * 9.0, 0, -2))
		pillar.piece_count = 10
		pillar.random_seed = 20 + k
		pillar.health = 80.0
		pillar.mass = 300.0
		pillar.interior_material = inside
		pillar.break_sound = crack
		scene_root.add_child(pillar)
		pillar.bake()

	# Crates: one baked FractureData shared by all of them (saved as its own file).
	var crate_mesh := BoxMesh.new()
	crate_mesh.size = Vector3.ONE
	var crate_data := BalaFracture.fracture(crate_mesh, 8, 5)
	ResourceSaver.save(crate_data, "res://example/crate_fracture.tres", ResourceSaver.FLAG_CHANGE_PATH)
	crate_data = load("res://example/crate_fracture.tres")
	var crate_spots := [Vector3(3, 0.5, 2), Vector3(4.1, 0.5, 2), Vector3(3.55, 1.5, 2), Vector3(-3.5, 0.5, 2.5), Vector3(-3.5, 1.5, 2.5), Vector3(-3.5, 2.5, 2.5)]
	for k in crate_spots.size():
		var rb := RigidBody3D.new()
		rb.name = "Body"
		rb.mass = 15.0
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = crate_mesh
		mi.material_override = crate_mat
		rb.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		var sh := BoxShape3D.new()
		sh.size = Vector3.ONE
		cs.shape = sh
		rb.add_child(cs)
		var crate := _destructible("Crate%d" % (k + 1), rb, crate_spots[k])
		# Right stack: shared baked pieces. Left stack: fractured at runtime around the hit.
		if k < 3:
			crate.fracture_data = crate_data
		else:
			crate.piece_count = 8
			crate.random_seed = 40 + k
			crate.impact_bias = 0.5
		crate.health = 30.0
		crate.mass = 15.0
		crate.impact_break_speed = 9.0
		crate.interior_material = crate_mat
		crate.break_sound = crack
		scene_root.add_child(crate)

	# Explosive barrels: share one baked fracture file, and each one spawns an
	# explosion when it breaks -> chain reactions.
	var barrel_blast := BalaExplosion.new()
	barrel_blast.name = "BarrelExplosion"
	barrel_blast.radius = 4.0
	barrel_blast.force = 20.0
	barrel_blast.damage = 70.0
	barrel_blast.delay = 0.12
	barrel_blast.sound = boom
	var blast_scene := PackedScene.new()
	blast_scene.pack(barrel_blast)
	ResourceSaver.save(blast_scene, "res://example/barrel_explosion.tscn", ResourceSaver.FLAG_CHANGE_PATH)
	barrel_blast.free()
	blast_scene = load("res://example/barrel_explosion.tscn")
	var barrel_spots := [Vector3(1.0, 0.6, 3.5), Vector3(-1.2, 0.6, 4.0), Vector3(0.0, 0.6, 5.5)]
	var barrel_mesh := CylinderMesh.new()
	barrel_mesh.top_radius = 0.4
	barrel_mesh.bottom_radius = 0.4
	barrel_mesh.height = 1.2
	barrel_mesh.radial_segments = 14
	barrel_mesh.rings = 1
	var barrel_data := BalaFracture.fracture(barrel_mesh, 10, 30)
	ResourceSaver.save(barrel_data, "res://example/barrel_fracture.tres", ResourceSaver.FLAG_CHANGE_PATH)
	barrel_data = load("res://example/barrel_fracture.tres")
	for k in barrel_spots.size():
		var rb := RigidBody3D.new()
		rb.name = "Body"
		rb.mass = 30.0
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = barrel_mesh
		mi.material_override = barrel_mat
		rb.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		var sh := CylinderShape3D.new()
		sh.radius = 0.4
		sh.height = 1.2
		cs.shape = sh
		rb.add_child(cs)
		var barrel := _destructible("Barrel%d" % (k + 1), rb, barrel_spots[k])
		barrel.fracture_data = barrel_data
		barrel.health = 20.0
		barrel.mass = 30.0
		barrel.spawn_on_break = blast_scene
		scene_root.add_child(barrel)

	# A few plain balls that only get pushed.
	var ball_mat := _mat("", Vector3.ONE, Color(0.25, 0.45, 0.85))
	for k in 4:
		var rb := RigidBody3D.new()
		rb.name = "Ball%d" % (k + 1)
		rb.position = Vector3(-2.0 + k * 1.3, 0.35, 1.0)
		rb.mass = 3.0
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		var sm := SphereMesh.new()
		sm.radius = 0.35
		sm.height = 0.7
		mi.mesh = sm
		mi.material_override = ball_mat
		rb.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		var sh := SphereShape3D.new()
		sh.radius = 0.35
		cs.shape = sh
		rb.add_child(cs)
		scene_root.add_child(rb)

	for c in scene_root.get_children():
		_own(c)
	var scene := PackedScene.new()
	var err := scene.pack(scene_root)
	if err != OK:
		printerr("pack failed: ", err)
		quit(1)
		return
	err = ResourceSaver.save(scene, "res://example/main.tscn")
	print("saved example/main.tscn: ", err, "  wall pieces ", wall.fracture_data.get_piece_count())
	scene_root.free()
	quit(0 if err == OK else 1)
