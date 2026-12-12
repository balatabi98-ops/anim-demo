extends SceneTree
## addons/ledge_hang/demo/ledge_demo.tscn сахнасын жасайды.
## Builds the ledge hang addon's self-contained demo scene (no dependency on the lab).
##   godot --headless --path . -s res://tools/build_ledge_demo.gd

var _root: Node3D


func _initialize() -> void:
	_root = Node3D.new()
	_root.name = "LedgeDemo"
	var env_node := WorldEnvironment.new()
	env_node.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.65, 0.75)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.62, 0.66)
	env_node.environment = env
	_add(_root, env_node)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	_add(_root, sun)

	_box("Floor", Vector3(0, -0.5, 0), Vector3(30, 1, 30), Color(0.45, 0.46, 0.48))
	# Ұзын қабырға: асылу және жиекпен жылжу. Long wall: hang and shimmy.
	_box("LongWall", Vector3(-1, 1.2, -5), Vector3(6, 2.4, 1.0), Color(0.55, 0.66, 0.78))
	# Мұнара: алдымен баспалдаққа шығып, сосын секіріп асылыңыз. Tower: step up first.
	_box("Step", Vector3(5, 0.5, -3.4), Vector3(2, 1.0, 1.2), Color(0.86, 0.55, 0.24))
	_box("Tower", Vector3(5, 1.6, -5), Vector3(2, 3.2, 2.0), Color(0.55, 0.66, 0.78))
	var ch := CharacterBody3D.new()
	ch.name = "DemoCharacter"
	ch.set_script(load("res://addons/ledge_hang/demo/demo_character.gd"))
	ch.position = Vector3(0, 0.05, 1)
	_add(_root, ch)
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	_add(ch, col)
	var mesh := MeshInstance3D.new()
	mesh.name = "Capsule"
	var cm := CapsuleMesh.new()
	cm.radius = 0.3
	cm.height = 1.8
	mesh.mesh = cm
	mesh.position.y = 0.9
	_add(ch, mesh)
	var nose := MeshInstance3D.new()
	nose.name = "Nose"
	var nm := BoxMesh.new()
	nm.size = Vector3(0.2, 0.1, 0.3)
	nose.mesh = nm
	nose.position = Vector3(0, 1.5, -0.3)
	_add(ch, nose)
	for hand_name in ["HandL", "HandR"]:
		var hand := MeshInstance3D.new()
		hand.name = hand_name
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		hand.mesh = sm
		_add(ch, hand)
	var lh := Node.new()
	lh.name = "LedgeHang"
	lh.set_script(load("res://addons/ledge_hang/ledge_hang.gd"))
	_add(ch, lh)

	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.position = Vector3(0, 5, 8)
	cam.rotation_degrees = Vector3(-30, 0, 0)
	cam.current = true
	_add(_root, cam)

	var label := Label.new()
	label.name = "Help"
	label.text = "Arrows: move / shimmy   Space/Enter: jump, climb up   Down: let go\nКөрсеткілер: жүру / жиекпен жылжу   Space/Enter: секіру, үстіне шығу   Төмен: жиекті жіберу"
	label.position = Vector2(12, 10)
	var ui := CanvasLayer.new()
	ui.name = "UI"
	_add(_root, ui)
	_add(ui, label)

	var packed := PackedScene.new()
	packed.pack(_root)
	var err := ResourceSaver.save(packed, "res://addons/ledge_hang/demo/ledge_demo.tscn")
	print("demo saved: ", err)
	_root.free()
	quit()


func _add(parent: Node, child: Node) -> void:
	parent.add_child(child)
	child.owner = _root


func _box(box_name: String, center: Vector3, size: Vector3, color: Color) -> void:
	var sb := StaticBody3D.new()
	sb.name = box_name
	sb.position = center
	_add(_root, sb)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mi.material_override = mat
	_add(sb, mi)
	var cs := CollisionShape3D.new()
	cs.name = "Collision"
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	_add(sb, cs)
