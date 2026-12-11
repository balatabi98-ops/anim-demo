extends SceneTree
## addons/hit_ragdoll/demo/ragdoll_demo.tscn сахнасын жасайды (зертханаға тәуелсіз).
## Builds the hit_ragdoll addon's self-contained demo scene.
##   godot --headless --path . -s res://tools/build_ragdoll_demo.gd

const DEMO := "res://addons/hit_ragdoll/demo/"

var _root: Node3D


func _initialize() -> void:
	_root = Node3D.new()
	_root.name = "RagdollDemo"
	_root.set_script(load(DEMO + "ragdoll_demo.gd"))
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
	_box("Step", Vector3(2.5, 0.25, -1.5), Vector3(1.5, 0.5, 1.5), Color(0.55, 0.66, 0.78))

	var lib: AnimationLibrary = load(DEMO + "mannequin/mannequin_anims.tres")
	var ch := CharacterBody3D.new()
	ch.name = "Dummy"
	ch.set_script(load(DEMO + "demo_dummy.gd"))
	ch.collision_layer = 2
	ch.collision_mask = 1
	_add(_root, ch)
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	_add(ch, col)
	var visual := Node3D.new()
	visual.name = "Visual"
	visual.rotation.y = PI * 0.15
	_add(ch, visual)
	var man: Node3D = load(DEMO + "mannequin/mannequin.tscn").instantiate()
	man.name = "Mannequin"
	_add(visual, man)
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	_add(ch, ap)
	ap.root_node = NodePath("../Visual/Mannequin")
	ap.add_animation_library(&"", lib)
	var hr := Node.new()
	hr.name = "HitRagdoll"
	hr.set_script(load("res://addons/hit_ragdoll/hit_ragdoll.gd"))
	_add(ch, hr)
	hr.set("visual_root", visual)
	hr.set("get_up_back_animation", lib.get_animation(&"getup_back"))
	hr.set("get_up_front_animation", lib.get_animation(&"getup_front"))
	hr.set("bone_radius", {
		"Hips": 0.1, "Spine": 0.11, "Chest": 0.11, "Neck": 0.05, "Head": 0.12,
		"UpperLeg.L": 0.075, "UpperLeg.R": 0.075, "LowerLeg.L": 0.065, "LowerLeg.R": 0.065,
	})

	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.position = Vector3(0, 2.2, 4.5)
	cam.current = true
	_add(_root, cam)

	var ui := CanvasLayer.new()
	ui.name = "UI"
	_add(_root, ui)
	var info := Label.new()
	info.name = "Info"
	info.position = Vector2(12, 10)
	info.add_theme_font_size_override("font_size", 20)
	_add(ui, info)
	var help := Label.new()
	help.name = "Help"
	help.text = "Денені басу: жеңіл соққы (Shift: күшті)\nClick the body: light hit (Shift: strong)"
	help.position = Vector2(12, 40)
	_add(ui, help)
	var box := VBoxContainer.new()
	box.name = "Buttons"
	box.anchor_left = 1.0
	box.anchor_right = 1.0
	box.offset_left = -276.0
	box.offset_right = -16.0
	box.offset_top = 16.0
	_add(ui, box)

	var packed := PackedScene.new()
	packed.pack(_root)
	var err := ResourceSaver.save(packed, DEMO + "ragdoll_demo.tscn")
	print("ragdoll demo saved: ", err)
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
