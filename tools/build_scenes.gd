extends SceneTree
## scenes/player.tscn және scenes/lab.tscn сахналарын жасайды.
## Generates the player and lab scenes. Run after build_mannequin.gd:
##   godot --headless --path . -s res://tools/build_scenes.gd

const GRID_SHADER := preload("res://shaders/proto_grid.gdshader")


func _initialize() -> void:
	_build_player()
	_build_lab()
	print("scenes built")
	quit()


func _own(node: Node, owner_node: Node) -> void:
	node.owner = owner_node


# ------------------------------------------------------------------ player

func _build_player() -> void:
	var root := CharacterBody3D.new()
	root.name = "Player"
	root.set_script(load("res://scripts/player.gd"))
	root.collision_layer = 2
	root.collision_mask = 1
	root.floor_snap_length = 0.35
	root.floor_max_angle = deg_to_rad(46.0)

	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	root.add_child(col)
	_own(col, root)

	var visual := Node3D.new()
	visual.name = "Visual"
	root.add_child(visual)
	_own(visual, root)
	var mannequin: Node3D = load("res://characters/mannequin/mannequin.tscn").instantiate()
	mannequin.name = "Mannequin"
	visual.add_child(mannequin)
	_own(mannequin, root)

	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	_own(ap, root)
	ap.root_node = NodePath("../Visual/Mannequin")
	ap.add_animation_library(&"", load("res://characters/mannequin/mannequin_anims.tres"))

	var tree := AnimationTree.new()
	tree.name = "AnimationTree"
	root.add_child(tree)
	_own(tree, root)
	tree.root_node = NodePath("../Visual/Mannequin")
	tree.anim_player = NodePath("../AnimationPlayer")
	tree.tree_root = _state_machine()
	tree.active = true

	var tv := Node.new()
	tv.name = "TraversalVault"
	tv.set_script(load("res://addons/traversal_vault/traversal_vault.gd"))
	root.add_child(tv)
	_own(tv, root)
	tv.set("debug_draw", true)

	# Соққы мен ragdoll жүйесі. Hit reactions + ragdoll addon.
	var lib: AnimationLibrary = load("res://characters/mannequin/mannequin_anims.tres")
	var hr := Node.new()
	hr.name = "HitRagdoll"
	hr.set_script(load("res://addons/hit_ragdoll/hit_ragdoll.gd"))
	root.add_child(hr)
	_own(hr, root)
	hr.set("visual_root", visual)
	hr.set("get_up_back_animation", lib.get_animation(&"getup_back"))
	hr.set("get_up_front_animation", lib.get_animation(&"getup_front"))
	hr.set("bone_radius", {
		"Hips": 0.1, "Spine": 0.11, "Chest": 0.11, "Neck": 0.05, "Head": 0.12,
		"UpperLeg.L": 0.075, "UpperLeg.R": 0.075, "LowerLeg.L": 0.065, "LowerLeg.R": 0.065,
	})

	var pivot := Node3D.new()
	pivot.name = "CameraPivot"
	pivot.position.y = 1.45
	root.add_child(pivot)
	_own(pivot, root)
	var arm := SpringArm3D.new()
	arm.name = "SpringArm3D"
	arm.spring_length = 3.6
	arm.collision_mask = 1
	arm.margin = 0.15
	var sph := SphereShape3D.new()
	sph.radius = 0.2
	arm.shape = sph
	arm.position.x = 0.3
	pivot.add_child(arm)
	_own(arm, root)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.fov = 70.0
	cam.current = true
	arm.add_child(cam)
	_own(cam, root)

	_save(root, "res://scenes/player.tscn")


func _anim_node(anim: StringName) -> AnimationNodeAnimation:
	var n := AnimationNodeAnimation.new()
	n.animation = anim
	return n


func _timed(anim: StringName) -> AnimationNodeBlendTree:
	var bt := AnimationNodeBlendTree.new()
	bt.add_node(&"anim", _anim_node(anim), Vector2(0, 0))
	bt.add_node(&"speed", AnimationNodeTimeScale.new(), Vector2(200, 0))
	bt.connect_node(&"speed", 0, &"anim")
	bt.connect_node(&"output", 0, &"speed")
	return bt


func _state_machine() -> AnimationNodeStateMachine:
	var sm := AnimationNodeStateMachine.new()
	var move := AnimationNodeBlendSpace1D.new()
	move.min_space = 0.0
	move.max_space = 6.0
	move.add_blend_point(_anim_node(&"idle"), 0.0, -1, &"idle")
	move.add_blend_point(_anim_node(&"walk"), 1.6, -1, &"walk")
	move.add_blend_point(_anim_node(&"run"), 4.5, -1, &"run")
	move.add_blend_point(_anim_node(&"run"), 6.0, -1, &"sprint")
	sm.add_node(&"Move", move, Vector2(300, 100))
	sm.add_node(&"Jump", _anim_node(&"jump"), Vector2(550, 0))
	sm.add_node(&"Fall", _anim_node(&"fall"), Vector2(550, 120))
	sm.add_node(&"Land", _anim_node(&"land"), Vector2(550, 240))
	sm.add_node(&"Vault", _timed(&"vault"), Vector2(300, 300))
	sm.add_node(&"Mantle", _timed(&"mantle"), Vector2(100, 300))
	sm.add_node(&"GetUpBack", _timed(&"getup_back"), Vector2(800, 0))
	sm.add_node(&"GetUpFront", _timed(&"getup_front"), Vector2(800, 120))

	var start := AnimationNodeStateMachineTransition.new()
	start.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition(&"Start", &"Move", start)

	var states := [&"Move", &"Jump", &"Fall", &"Land", &"Vault", &"Mantle", &"GetUpBack", &"GetUpFront"]
	var xfade := {
		&"Jump": 0.1, &"Fall": 0.25, &"Land": 0.08, &"Move": 0.2, &"Vault": 0.12, &"Mantle": 0.12,
		&"GetUpBack": 0.0, &"GetUpFront": 0.0,
	}
	for a in states:
		for b in states:
			if a == b:
				continue
			var tr := AnimationNodeStateMachineTransition.new()
			tr.xfade_time = xfade[b]
			if a == &"Land" and b == &"Move":
				tr.xfade_time = 0.3
			if (a == &"Vault" or a == &"Mantle") and b == &"Move":
				tr.xfade_time = 0.25
			if (a == &"GetUpBack" or a == &"GetUpFront") and b == &"Move":
				tr.xfade_time = 0.3
			sm.add_transition(a, b, tr)
	return sm


# ------------------------------------------------------------------ lab

var _lab: Node3D
var _geo: Node3D


func _build_lab() -> void:
	_lab = Node3D.new()
	_lab.name = "Lab"

	var env_node := WorldEnvironment.new()
	env_node.name = "WorldEnvironment"
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.38, 0.55, 0.78)
	sky_mat.sky_horizon_color = Color(0.72, 0.78, 0.85)
	sky_mat.ground_horizon_color = Color(0.6, 0.62, 0.65)
	sky_mat.ground_bottom_color = Color(0.3, 0.3, 0.32)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.78, 0.85)
	env.fog_density = 0.004
	env_node.environment = env
	_add(_lab, env_node)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 45.0
	_add(_lab, sun)

	_geo = Node3D.new()
	_geo.name = "Geometry"
	_add(_lab, _geo)

	var floor_col := Color(0.42, 0.43, 0.45)
	var vault_col := Color(0.86, 0.55, 0.24)
	var mantle_col := Color(0.55, 0.66, 0.78)
	var wall_col := Color(0.7, 0.7, 0.72)

	_block("Floor", Vector3(0, -0.5, -10), Vector3(80, 1, 80), floor_col, "", true)

	# 1-қатар: жұқа аласа кедергілер (vault). Row 1: thin low obstacles.
	var vault_heights := [0.5, 0.8, 1.0, 1.2, 1.5]
	for i in vault_heights.size():
		var h: float = vault_heights[i]
		var note := "%.1f м" % h
		if h > 1.35:
			note += "\n(тым биік / too high)"
		_block("Vault_%d" % i, Vector3(-8 + i * 4, h * 0.5, -7), Vector3(2.2, h, 0.4), vault_col, note)

	# 2-қатар: қалың блоктар (mantle). Row 2: deep blocks to climb onto.
	var mantle_heights := [0.8, 1.2, 1.6, 2.0, 2.6]
	for i in mantle_heights.size():
		var h: float = mantle_heights[i]
		var note := "%.1f м" % h
		if h > 2.25:
			note += "\n(келесі жүйе: жиекке асылу)"
		_block("Mantle_%d" % i, Vector3(-8 + i * 4, h * 0.5, -14.5), Vector3(2.6, h, 3.0), mantle_col, note)

	# Ұзын қоршау: жүгіріп келіп секіріп өту. Long fence for running vaults.
	_block("Fence", Vector3(0, 0.45, -23), Vector3(18, 0.9, 0.25), vault_col, "Қоршау 0.9 м")
	# Биік қабырға. Tall wall.
	_block("Wall", Vector3(13, 2.0, -12), Vector3(0.5, 4.0, 14), wall_col, "Қабырға 4 м")
	_stairs(Vector3(-14, 0, -3), 8, 0.2, 0.35, 2.4)
	_block("StairsTop", Vector3(-14, 0.8, -7.6), Vector3(2.4, 1.6, 3.0), mantle_col, "")
	_block("LedgeTower", Vector3(-14, 1.6, -11.6), Vector3(2.4, 3.2, 2.0), wall_col, "3.2 м")

	# Құлау мұнарасы (ragdoll үшін): 4 м алаң және оған көтерілетін еңіс.
	# Fall tower for the ragdoll demo: a 4 m platform with a ramp up to it.
	var tower_col := Color(0.78, 0.45, 0.45)
	_block("FallTower", Vector3(22, 2.0, -12), Vector3(3, 4, 3), tower_col, "Құлау мұнарасы 4 м\n(Fall tower)")
	_ramp("FallRamp", Vector3(22, 0, -2.5), 4.0, 8.0, 2.4, tower_col.lightened(0.2))

	var player: Node3D = load("res://scenes/player.tscn").instantiate()
	player.name = "Player"
	_add(_lab, player)

	var touch := CanvasLayer.new()
	touch.name = "TouchControls"
	touch.set_script(load("res://ui/touch_controls.gd"))
	_add(_lab, touch)

	var panel := CanvasLayer.new()
	panel.name = "RagdollPanel"
	panel.set_script(load("res://ui/ragdoll_panel.gd"))
	_add(_lab, panel)
	panel.set("player_path", NodePath("../Player"))

	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(load("res://ui/hud.gd"))
	_add(_lab, hud)
	hud.set("player_path", NodePath("../Player"))

	_save(_lab, "res://scenes/lab.tscn")


func _add(parent: Node, child: Node) -> void:
	parent.add_child(child)
	child.owner = _lab


func _material(color: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GRID_SHADER
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("line_color", color.darkened(0.35))
	return m


func _block(block_name: String, center: Vector3, size: Vector3, color: Color, label: String, is_floor := false) -> void:
	var body := StaticBody3D.new()
	body.name = block_name
	body.position = center
	_add(_geo, body)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _material(color)
	_add(body, mi)
	var cs := CollisionShape3D.new()
	cs.name = "Collision"
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	_add(body, cs)
	if label != "" and not is_floor:
		_label(body, label, Vector3(0, size.y * 0.5 + 0.45, 0))


func _label(parent: Node3D, text: String, pos: Vector3) -> void:
	var l := Label3D.new()
	l.name = "Label"
	l.text = text
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 48
	l.pixel_size = 0.005
	l.outline_size = 10
	_add(parent, l)


## Еңіс: base – төменгі шеті, биіктігі h, ұзындығы len (-Z бағытына көтеріледі).
## Ramp rising toward -Z from [param base] to height [param h] over [param length].
func _ramp(ramp_name: String, base: Vector3, h: float, length: float, width: float, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = ramp_name
	_add(_geo, body)
	var slope := atan2(h, length)
	var real_len := sqrt(h * h + length * length)
	var thick := 0.3
	var normal := Vector3(0, length, h).normalized()
	var top_mid := base + Vector3(0, h * 0.5, -length * 0.5)
	body.position = top_mid - normal * thick * 0.5
	body.rotation.x = slope
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = Vector3(width, thick, real_len)
	mi.mesh = bm
	mi.material_override = _material(color)
	_add(body, mi)
	var cs := CollisionShape3D.new()
	cs.name = "Collision"
	var shape := BoxShape3D.new()
	shape.size = bm.size
	cs.shape = shape
	_add(body, cs)


## Көрінетін баспалдақтар + көрінбейтін еңіс (кейіпкер оңай көтеріледі).
## Visual steps + invisible ramp collision so the character walks up smoothly.
func _stairs(base: Vector3, count: int, rise: float, run: float, width: float) -> void:
	var body := StaticBody3D.new()
	body.name = "Stairs"
	body.position = base
	_add(_geo, body)
	var mat := _material(Color(0.78, 0.74, 0.62))
	for i in count:
		var step := MeshInstance3D.new()
		step.name = "Step%d" % i
		var bm := BoxMesh.new()
		var h := rise * (i + 1)
		bm.size = Vector3(width, h, run)
		step.mesh = bm
		step.material_override = mat
		step.position = Vector3(0, h * 0.5, -run * (i + 0.5))
		_add(body, step)
	var total_h := rise * count
	var total_len := run * count
	var cs := CollisionShape3D.new()
	cs.name = "Ramp"
	var hull := ConvexPolygonShape3D.new()
	var w := width * 0.5
	hull.points = PackedVector3Array([
		Vector3(-w, 0, 0), Vector3(w, 0, 0),
		Vector3(-w, 0, -total_len), Vector3(w, 0, -total_len),
		Vector3(-w, total_h, -total_len), Vector3(w, total_h, -total_len),
	])
	cs.shape = hull
	_add(body, cs)
	_label(body, "Баспалдақ", Vector3(0, total_h + 0.8, -total_len * 0.5))


func _save(root: Node, path: String) -> void:
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		push_error("pack failed %s: %d" % [path, err])
	err = ResourceSaver.save(packed, path)
	if err != OK:
		push_error("save failed %s: %d" % [path, err])
	root.free()
