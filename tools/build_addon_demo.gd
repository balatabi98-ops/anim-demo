extends SceneTree
## addons/traversal_vault/demo/vault_demo.tscn сахнасын жасайды.
## Builds the addon's self-contained demo scene (no dependency on the lab).
##   godot --headless --path . -s res://tools/build_addon_demo.gd

var _root: Node3D


func _initialize() -> void:
	_root = Node3D.new()
	_root.name = "VaultDemo"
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
	_box("LowBox", Vector3(-3, 0.4, -4), Vector3(2, 0.8, 0.4), Color(0.86, 0.55, 0.24))
	_box("Fence", Vector3(0, 0.55, -4), Vector3(2, 1.1, 0.3), Color(0.86, 0.55, 0.24))
	_box("Block", Vector3(3, 0.75, -5), Vector3(2, 1.5, 2.5), Color(0.55, 0.66, 0.78))
	_box("HighBlock", Vector3(6.5, 1.0, -5), Vector3(2, 2.0, 2.5), Color(0.55, 0.66, 0.78))

	var ch := CharacterBody3D.new()
	ch.name = "DemoCharacter"
	ch.set_script(load("res://addons/traversal_vault/demo/demo_character.gd"))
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
	var body := Node3D.new()
	body.name = "Body"
	body.position.y = 0.0
	_add(ch, body)
	var mesh := MeshInstance3D.new()
	mesh.name = "Capsule"
	var cm := CapsuleMesh.new()
	cm.radius = 0.3
	cm.height = 1.8
	mesh.mesh = cm
	mesh.position.y = 0.9
	_add(body, mesh)
	var nose := MeshInstance3D.new()
	nose.name = "Nose"
	var nm := BoxMesh.new()
	nm.size = Vector3(0.2, 0.1, 0.3)
	nose.mesh = nm
	nose.position = Vector3(0, 1.5, -0.3)
	_add(body, nose)
	var tv := Node.new()
	tv.name = "TraversalVault"
	tv.set_script(load("res://addons/traversal_vault/traversal_vault.gd"))
	tv.set("debug_draw", true)
	_add(ch, tv)

	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.position = Vector3(0, 5, 8)
	cam.rotation_degrees = Vector3(-30, 0, 0)
	cam.current = true
	_add(_root, cam)

	var label := Label.new()
	label.name = "Help"
	label.text = "Arrows: move   Space/Enter: jump or vault/mantle\nКөрсеткілер: жүру   Space/Enter: секіру немесе кедергіден өту"
	label.position = Vector2(12, 10)
	var ui := CanvasLayer.new()
	ui.name = "UI"
	_add(_root, ui)
	_add(ui, label)

	var packed := PackedScene.new()
	packed.pack(_root)
	var err := ResourceSaver.save(packed, "res://addons/traversal_vault/demo/vault_demo.tscn")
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
