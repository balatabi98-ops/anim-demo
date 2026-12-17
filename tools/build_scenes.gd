extends SceneTree
## scenes/player.tscn және scenes/lab.tscn сахналарын жасайды.
## Generates the player and lab scenes. Run after build_character.gd:
##   godot --headless --path . -s res://tools/build_scenes.gd



func _initialize() -> void:
	_build_player()
	_build_dummy()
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
	# 1 - әлем, 4 - нысана манекендер (олармен соқтығысады). World + target dummies.
	root.collision_mask = 1 | 4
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
	# Quaternius UAL 2 манекені (CC0). Quaternius UAL 2 mannequin (CC0).
	var character: Node3D = load("res://characters/ual/UAL2_Standard.glb").instantiate()
	character.name = "Character"
	visual.add_child(character)
	_own(character, root)

	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	_own(ap, root)
	ap.root_node = NodePath("../Visual/Character")
	ap.add_animation_library(&"", load("res://characters/ual/ual_anims.res"))

	var tree := AnimationTree.new()
	tree.name = "AnimationTree"
	root.add_child(tree)
	_own(tree, root)
	tree.root_node = NodePath("../Visual/Character")
	tree.anim_player = NodePath("../AnimationPlayer")
	tree.tree_root = _state_machine()
	# Анимацияның алға жылжуы (root сүйегі) капсулаға беріледі, дене капсуладан кетпейді.
	# The clip's travel (root bone) moves the capsule, so the mesh never leaves it.
	tree.root_motion_track = NodePath("Armature/Skeleton3D:root")
	tree.active = true

	var tv := Node.new()
	tv.name = "TraversalVault"
	tv.set_script(load("res://addons/traversal_vault/traversal_vault.gd"))
	root.add_child(tv)
	_own(tv, root)
	tv.set("debug_draw", true)
	# Жолды анимацияға сәйкестендіру (ninja tuck vault, ClimbUp_1m mantle).
	# Path timing matched to the vault / mantle clips (see tools/build_character.gd).
	tv.set("vault_duration", 0.9)
	tv.set("vault_apex_time", 0.33)
	tv.set("vault_land_time", 0.58)
	tv.set("vault_clearance", -0.5)
	tv.set("mantle_reach_time", 0.25)
	tv.set("mantle_over_time", 0.72)

	# Жиекке асылу (addons/ledge_hang). Қаңқаны player.gd береді.
	# Ledge hang addon; player.gd hands it the skeleton for hand IK.
	var lh := Node.new()
	lh.name = "LedgeHang"
	lh.set_script(load("res://addons/ledge_hang/ledge_hang.gd"))
	root.add_child(lh)
	_own(lh, root)

	# Баспалдаққа өрмелеу (addons/ladder_climb). Ladder climbing with hand and foot IK.
	var lc := Node.new()
	lc.name = "LadderClimb"
	lc.set_script(load("res://addons/ladder_climb/ladder_climb.gd"))
	root.add_child(lc)
	_own(lc, root)

	# Рэгдолл (addons/bala_ragdoll): физикалық сүйектер ойын басталғанда жасалады.
	# Ragdoll: physical bones are built when the game starts (build_at_runtime_if_missing).
	var rd := Node.new()
	rd.name = "BalaRagdoll"
	rd.set_script(load("res://addons/bala_ragdoll/bala_ragdoll.gd"))
	root.add_child(rd)
	_own(rd, root)
	rd.set("skeleton", NodePath("../Visual/Character/Armature/Skeleton3D"))
	rd.set("character_root", NodePath(".."))
	rd.set("character_body", NodePath(".."))
	rd.set("animation_player", NodePath("../AnimationPlayer"))
	rd.set("animation_tree", NodePath("../AnimationTree"))
	rd.set("recover_blend_time", 0.5)
	rd.set("max_ragdoll_time", 5.0)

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


# ------------------------------------------------------------------ dummy

## Нысана манекен: өз бетімен тұрады/жүреді, соққыдан шайқалады, оқтан құлайды.
## Target mannequin: idles or walks by itself, flinches, falls (ragdoll) and gets up.
func _build_dummy() -> void:
	var root := CharacterBody3D.new()
	root.name = "Dummy"
	root.set_script(load("res://scripts/dummy.gd"))
	root.collision_layer = 4
	root.collision_mask = 1 | 2 | 4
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
	var character: Node3D = load("res://characters/ual/UAL2_Standard.glb").instantiate()
	character.name = "Character"
	visual.add_child(character)
	_own(character, root)
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	_own(ap, root)
	ap.root_node = NodePath("../Visual/Character")
	ap.add_animation_library(&"", load("res://characters/ual/ual_anims.res"))
	ap.playback_default_blend_time = 0.25
	var rd := Node.new()
	rd.name = "BalaRagdoll"
	rd.set_script(load("res://addons/bala_ragdoll/bala_ragdoll.gd"))
	root.add_child(rd)
	_own(rd, root)
	rd.set("skeleton", NodePath("../Visual/Character/Armature/Skeleton3D"))
	rd.set("character_root", NodePath(".."))
	rd.set("character_body", NodePath(".."))
	rd.set("animation_player", NodePath("../AnimationPlayer"))
	rd.set("recover_blend_time", 0.5)
	rd.set("get_up_face_up_animation", &"get_up")
	rd.set("idle_animation", &"idle")
	rd.set("max_ragdoll_time", 5.0)
	var tag := Label3D.new()
	tag.name = "Tag"
	tag.position = Vector3(0, 2.15, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 36
	tag.pixel_size = 0.005
	tag.outline_size = 10
	tag.no_depth_test = false
	root.add_child(tag)
	_own(tag, root)
	_save(root, "res://scenes/dummy.tscn")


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


## Асылу позасы: тұру позасы аздап құлау позасымен араласқан (тізе сәл бүгілген).
## Қолдарды LedgeHang IK арқылы жиекке қояды. Тізе: parameters/Hang/legs/blend_amount.
## Hang pose: idle legs mixed with a little of the fall pose; LedgeHang IK puts the
## hands on the edge.
func _hang() -> AnimationNodeBlendTree:
	var bt := AnimationNodeBlendTree.new()
	bt.add_node(&"stand", _anim_node(&"idle"), Vector2(0, 0))
	bt.add_node(&"air", _anim_node(&"fall"), Vector2(0, 150))
	bt.add_node(&"legs", AnimationNodeBlend2.new(), Vector2(250, 50))
	bt.connect_node(&"legs", 0, &"stand")
	bt.connect_node(&"legs", 1, &"air")
	bt.connect_node(&"output", 0, &"legs")
	return bt


## Жүзу: орнында қалқу (swim_idle) мен алға жүзу (swim_fwd). Swim idle and stroke.
func _swim() -> AnimationNodeBlendTree:
	var bt := AnimationNodeBlendTree.new()
	bt.add_node(&"tread", _anim_node(&"swim_idle"), Vector2(0, 0))
	bt.add_node(&"stroke", _anim_node(&"swim_fwd"), Vector2(0, 150))
	bt.add_node(&"blend", AnimationNodeBlend2.new(), Vector2(250, 50))
	bt.connect_node(&"blend", 0, &"tread")
	bt.connect_node(&"blend", 1, &"stroke")
	bt.connect_node(&"output", 0, &"blend")
	return bt


## Жүгіріп секіру: адым-секіру (jump_run) мен тізені көтеру (jump) араласады.
## Үлесі: parameters/Jump/tuck/blend_amount (player.gd: running_jump_tuck).
## Running jump: the stride leap mixed with a little of the knee-tuck jump.
func _running_jump() -> AnimationNodeBlendTree:
	var bt := AnimationNodeBlendTree.new()
	bt.add_node(&"leap", _anim_node(&"jump_run"), Vector2(0, 0))
	bt.add_node(&"tuck_jump", _anim_node(&"jump"), Vector2(0, 150))
	bt.add_node(&"tuck", AnimationNodeBlend2.new(), Vector2(250, 50))
	bt.connect_node(&"tuck", 0, &"leap")
	bt.connect_node(&"tuck", 1, &"tuck_jump")
	bt.connect_node(&"output", 0, &"tuck")
	return bt


## Жеңіл қону: ninja_jump_land клипі жерге тиюден сәл бұрын басталады (аяқ төмен
## созылады), тұру позасымен араласады, сондықтан тізе аздап қана бүгіледі.
## Тереңдігі: parameters/LandSoft/dip/blend_amount (player.gd: soft_land_depth).
## Soft landing: ninja_jump_land starts just before contact (legs reach down) and is
## mixed with the idle pose, so the knees only dip a little.
func _soft_land() -> AnimationNodeBlendTree:
	var bt := AnimationNodeBlendTree.new()
	bt.add_node(&"stand", _anim_node(&"idle"), Vector2(0, 0))
	bt.add_node(&"land", _anim_node(&"ninja_jump_land"), Vector2(0, 150))
	bt.add_node(&"dip", AnimationNodeBlend2.new(), Vector2(250, 50))
	bt.connect_node(&"dip", 0, &"stand")
	bt.connect_node(&"dip", 1, &"land")
	bt.connect_node(&"output", 0, &"dip")
	return bt


## Араласу нүктелері ойыншының жылдамдықтарында тұрады (LabPlayer.LOCO_POINTS).
## Аяқ сырғымауы үшін ойнату қарқынын player.gd өзі түзейді.
## Blend points sit at the player's speeds; player.gd scales the playback so feet stay planted.
const WALK_POINT := 1.1
const RUN_POINT := 5.5
const SPRINT_POINT := 7.0
const CROUCH_POINT := 1.1


func _locomotion() -> AnimationNodeBlendTree:
	var space := AnimationNodeBlendSpace1D.new()
	space.min_space = 0.0
	space.max_space = 8.0
	space.add_blend_point(_anim_node(&"idle"), 0.0, -1, &"idle")
	space.add_blend_point(_anim_node(&"walk"), WALK_POINT, -1, &"walk")
	space.add_blend_point(_anim_node(&"run"), RUN_POINT, -1, &"run")
	space.add_blend_point(_anim_node(&"sprint"), SPRINT_POINT, -1, &"sprint")
	# Отырып жүру: crouch_idle -> crouch_walk. Crouch locomotion.
	var crouch := AnimationNodeBlendSpace1D.new()
	crouch.min_space = 0.0
	crouch.max_space = 2.0
	crouch.add_blend_point(_anim_node(&"crouch_idle"), 0.0, -1, &"crouch_idle")
	crouch.add_blend_point(_anim_node(&"crouch_walk"), CROUCH_POINT, -1, &"crouch_walk")
	var bt := AnimationNodeBlendTree.new()
	bt.add_node(&"locomotion", space, Vector2(0, 0))
	bt.add_node(&"crouch", crouch, Vector2(0, 150))
	# Тұру мен отыру арасы (0..1, player.gd тегіс өзгертеді). Stand <-> crouch mix.
	bt.add_node(&"stance", AnimationNodeBlend2.new(), Vector2(200, 50))
	bt.connect_node(&"stance", 0, &"locomotion")
	bt.connect_node(&"stance", 1, &"crouch")
	# Табиғи жылдамдықтан тез жүрсе, анимацияны да тездетеміз (аяқ сырғымасын).
	# Speeds the cycle up past its natural speed so feet do not slide.
	bt.add_node(&"pace", AnimationNodeTimeScale.new(), Vector2(400, 50))
	bt.connect_node(&"pace", 0, &"stance")
	# Тапанша: жоғарғы дене ғана (аяқ жүре береді). Ұстау, ату және оқтау.
	# Pistol layers on the upper body only, so the legs keep walking: hold, shot, reload.
	var hold := AnimationNodeBlend2.new()
	_upper_body_filter(hold)
	bt.add_node(&"gun_hold", hold, Vector2(600, 50))
	bt.add_node(&"gun_idle", _anim_node(&"pistol_idle"), Vector2(400, 200))
	bt.connect_node(&"gun_hold", 0, &"pace")
	bt.connect_node(&"gun_hold", 1, &"gun_idle")
	var shot := AnimationNodeOneShot.new()
	shot.fadein_time = 0.04
	shot.fadeout_time = 0.15
	_upper_body_filter(shot)
	bt.add_node(&"gun_shot", shot, Vector2(800, 50))
	bt.add_node(&"gun_shoot_anim", _anim_node(&"pistol_shoot"), Vector2(600, 200))
	bt.connect_node(&"gun_shot", 0, &"gun_hold")
	bt.connect_node(&"gun_shot", 1, &"gun_shoot_anim")
	var reload := AnimationNodeOneShot.new()
	reload.fadein_time = 0.15
	reload.fadeout_time = 0.2
	_upper_body_filter(reload)
	bt.add_node(&"gun_reload", reload, Vector2(1000, 50))
	bt.add_node(&"gun_reload_anim", _anim_node(&"pistol_reload"), Vector2(800, 200))
	bt.connect_node(&"gun_reload", 0, &"gun_shot")
	bt.connect_node(&"gun_reload", 1, &"gun_reload_anim")
	bt.connect_node(&"output", 0, &"gun_reload")
	return bt


## Белден жоғары сүйектер (spine_02-ден бастап қол мен бас). Upper body bones.
func _upper_body_filter(node: AnimationNode) -> void:
	node.filter_enabled = true
	var ch: Node3D = load("res://characters/ual/UAL2_Standard.glb").instantiate()
	var sk: Skeleton3D = ch.get_node("Armature/Skeleton3D")
	var upper := [&"spine_02", &"spine_03", &"neck_01", &"Head"]
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		var is_arm := n.ends_with("_l") or n.ends_with("_r")
		var is_leg := n.begins_with("thigh") or n.begins_with("calf") or n.begins_with("foot") or n.begins_with("ball")
		if n in upper or (is_arm and not is_leg):
			node.set_filter_path(NodePath("Armature/Skeleton3D:" + n), true)
	ch.free()


func _state_machine() -> AnimationNodeStateMachine:
	var sm := AnimationNodeStateMachine.new()
	sm.add_node(&"Move", _locomotion(), Vector2(300, 100))
	sm.add_node(&"Jump", _running_jump(), Vector2(550, 0))
	sm.add_node(&"JumpStand", _anim_node(&"jump_stand"), Vector2(750, 0))
	sm.add_node(&"Fall", _anim_node(&"fall"), Vector2(550, 120))
	sm.add_node(&"Land", _anim_node(&"land"), Vector2(550, 240))
	sm.add_node(&"LandSoft", _soft_land(), Vector2(750, 240))
	sm.add_node(&"Vault", _timed(&"vault"), Vector2(300, 300))
	sm.add_node(&"Mantle", _timed(&"mantle"), Vector2(100, 300))
	sm.add_node(&"Hang", _hang(), Vector2(100, 450))
	sm.add_node(&"LedgeClimb", _timed(&"ledge_climb"), Vector2(300, 450))
	# Қабырғаға жүгіріп шығу: алдыңғы аяқ көтерілген ұшу позасы, табанды LedgeHang IK қояды.
	# Wall run-up: the running leap pose; LedgeHang IK plants the foot on the wall.
	sm.add_node(&"WallRun", _timed(&"jump_run"), Vector2(100, 560))
	sm.add_node(&"Roll", _timed(&"roll_land"), Vector2(750, 360))
	# Жүзу: орнында қалқу мен алға жүзу араласады (parameters/Swim/blend/blend_amount).
	# Swimming: treading water mixed with the forward stroke by speed.
	sm.add_node(&"Swim", _swim(), Vector2(300, 600))
	# Баспалдақ: тұру позасы, қол-аяқты LadderClimb IK басқыштарға қояды.
	# Ladder: the idle pose; LadderClimb IK puts hands and feet on the rungs.
	sm.add_node(&"Ladder", _anim_node(&"idle"), Vector2(500, 600))
	sm.add_node(&"Slide", _anim_node(&"slide"), Vector2(550, 480))
	sm.add_node(&"SlideExit", _anim_node(&"slide_exit"), Vector2(750, 480))
	# Жұдырық комбосы. Punch combo (jab, cross, hook).
	sm.add_node(&"Attack1", _anim_node(&"punch_jab"), Vector2(950, 100))
	sm.add_node(&"Attack2", _anim_node(&"punch_cross"), Vector2(950, 220))
	sm.add_node(&"Attack3", _anim_node(&"hook_full"), Vector2(950, 340))
	# Рэгдоллдан кейін шалқасынан тұру. Get up from lying on the back after a ragdoll.
	sm.add_node(&"GetUp", _anim_node(&"get_up"), Vector2(950, 460))
	# Қылыш комбосы. Sword combo: two slashes and a heavy spinning cut.
	sm.add_node(&"Sword1", _anim_node(&"sword_1"), Vector2(1150, 100))
	sm.add_node(&"Sword2", _anim_node(&"sword_2"), Vector2(1150, 220))
	sm.add_node(&"Sword3", _anim_node(&"sword_c"), Vector2(1150, 340))
	# Кітапханадағы кез келген анимация (player.gd анимация атын ауыстырады).
	# Any clip from the animation library; player.gd swaps the clip name at runtime.
	sm.add_node(&"Emote", _anim_node(&"idle"), Vector2(1150, 460))

	var start := AnimationNodeStateMachineTransition.new()
	start.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition(&"Start", &"Move", start)

	var states := [&"Move", &"Jump", &"JumpStand", &"Fall", &"Land", &"LandSoft", &"Vault", &"Mantle", &"Hang", &"LedgeClimb", &"WallRun", &"Swim", &"Ladder", &"Roll", &"Slide", &"SlideExit", &"Attack1", &"Attack2", &"Attack3", &"GetUp", &"Sword1", &"Sword2", &"Sword3", &"Emote"]
	# Ауысу уақыттары (секунд). Cross-fade times into each state.
	# JumpStand 0.1 с: тұрған позадан шоқиюға дәл осы уақытта ауысады (= jump_windup).
	# JumpStand blends into the crouch over exactly the wind-up time.
	# Fall-ға ауысу қысқа: travel() жүріп жатқан ауысу біткенше күтеді, ал қону кешікпеуі керек.
	# Fades into Fall stay short: travel() waits for a running fade and landings must not lag.
	var xfade := {
		&"Jump": 0.1, &"JumpStand": 0.1, &"Fall": 0.2, &"Land": 0.06, &"LandSoft": 0.08,
		&"Move": 0.2, &"Vault": 0.15, &"Mantle": 0.15, &"Hang": 0.12, &"LedgeClimb": 0.15, &"WallRun": 0.1, &"Swim": 0.3, &"Ladder": 0.2, &"Roll": 0.12, &"Slide": 0.15, &"SlideExit": 0.1,
		&"Attack1": 0.1, &"Attack2": 0.08, &"Attack3": 0.08, &"GetUp": 0.1,
		&"Sword1": 0.1, &"Sword2": 0.08, &"Sword3": 0.1, &"Emote": 0.25,
	}
	for a in states:
		for b in states:
			if a == b:
				continue
			var tr := AnimationNodeStateMachineTransition.new()
			tr.xfade_time = xfade[b]
			# Жұмсақ ауысу қисығы. Smooth ease-in-out blend instead of linear.
			tr.xfade_curve = _ease_curve()
			if a == &"Land" and b == &"Move":
				tr.xfade_time = 0.3
			if a == &"LandSoft" and b == &"Move":
				tr.xfade_time = 0.25
			if a in [&"Jump", &"JumpStand", &"Fall"] and b == &"Move":
				# Жерге 0.1 с қалғанда аяқ жүгіру позасына түседі. Legs reach down before contact.
				tr.xfade_time = 0.1
			if a in [&"Vault", &"Mantle", &"LedgeClimb", &"Roll", &"Slide"] and b == &"Move":
				tr.xfade_time = 0.3
			if a == &"SlideExit" and b == &"Move":
				tr.xfade_time = 0.15
			if a in [&"Attack1", &"Attack2", &"Attack3", &"Sword1", &"Sword2", &"Sword3", &"Emote"] and b == &"Move":
				tr.xfade_time = 0.25
			if a == &"GetUp" and b == &"Move":
				tr.xfade_time = 0.3
			sm.add_transition(a, b, tr)
	return sm


var _curve: Curve


func _ease_curve() -> Curve:
	if _curve == null:
		_curve = Curve.new()
		_curve.add_point(Vector2(0, 0), 0.0, 0.0)
		_curve.add_point(Vector2(1, 1), 0.0, 0.0)
	return _curve


# ------------------------------------------------------------------ lab
# Шынайы көрінетін зертхана: Poly Haven (CC0) текстуралары мен модельдері.
# Кедергілердің орны мен өлшемі тесттер мен TraversalVault үшін бұрынғыдай.
# Realistic-looking lab built from Poly Haven CC0 textures/models. Obstacle
# footprints are unchanged so traversal and tests behave exactly as before.

const TEX := "res://assets/environment/textures/"
const MAT_DIR := "res://assets/environment/materials/"
const MODELS := "res://assets/environment/models/"

## Материал аты -> [текстура, текстураның нақты өлшемі (м), реңк]
## Material -> [Poly Haven texture, real-world tile size in metres, tint]
const SURFACES := {
	"floor": ["concrete_floor_02", 2.0, Color(0.68, 0.68, 0.68)],
	"concrete": ["concrete_wall_003", 3.0, Color(0.8, 0.8, 0.8)],
	"brick": ["red_brick_03", 1.0, Color(1, 1, 1)],
	"planks": ["weathered_brown_planks", 1.8, Color(1, 1, 1)],
	"corrugated": ["corrugated_iron_02", 2.7, Color(0.9, 0.9, 0.9)],
	"rusty_green": ["green_metal_rust", 1.0, Color(1, 1, 1)],
}

var _lab: Node3D
var _geo: Node3D
var _mats := {}


func _build_materials() -> void:
	DirAccess.make_dir_recursive_absolute(MAT_DIR)
	for mat_name: String in SURFACES:
		var tex: String = SURFACES[mat_name][0]
		var size: float = SURFACES[mat_name][1]
		var m := ORMMaterial3D.new()
		m.resource_name = mat_name
		var base := "%s%s/%s_" % [TEX, tex, tex]
		m.albedo_texture = load(base + "diff_1k.jpg")
		m.albedo_color = SURFACES[mat_name][2]
		m.normal_enabled = true
		m.normal_texture = load(base + "nor_gl_1k.jpg")
		m.orm_texture = load(base + "arm_1k.jpg")
		# Әлем координатасымен triplanar: кез келген өлшемдегі қорапта текстура
		# нақты көлемде қайталанады. World triplanar keeps real-world texel size.
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_triplanar_sharpness = 4.0
		m.uv1_scale = Vector3.ONE / size
		var path := MAT_DIR + mat_name + ".tres"
		ResourceSaver.save(m, path)
		_mats[mat_name] = load(path)
	var paint := StandardMaterial3D.new()
	paint.resource_name = "painted_steel"
	paint.albedo_color = Color(0.16, 0.3, 0.22)
	paint.metallic = 0.6
	paint.roughness = 0.45
	ResourceSaver.save(paint, MAT_DIR + "painted_steel.tres")
	_mats["steel"] = load(MAT_DIR + "painted_steel.tres")
	var stripe := StandardMaterial3D.new()
	stripe.resource_name = "safety_yellow"
	stripe.albedo_color = Color(0.85, 0.66, 0.1)
	stripe.roughness = 0.7
	ResourceSaver.save(stripe, MAT_DIR + "safety_yellow.tres")
	_mats["yellow"] = load(MAT_DIR + "safety_yellow.tres")


func _build_lab() -> void:
	_build_materials()
	_lab = Node3D.new()
	_lab.name = "Lab"

	var env_node := WorldEnvironment.new()
	env_node.name = "WorldEnvironment"
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.36, 0.52, 0.76)
	sky_mat.sky_horizon_color = Color(0.74, 0.78, 0.84)
	sky_mat.ground_horizon_color = Color(0.62, 0.62, 0.62)
	sky_mat.ground_bottom_color = Color(0.32, 0.31, 0.3)
	sky_mat.sun_angle_max = 20.0
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.74, 0.78, 0.84)
	env.fog_density = 0.0035
	env_node.environment = env
	_add(_lab, env_node)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.96, 0.9)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 45.0
	_add(_lab, sun)

	_geo = Node3D.new()
	_geo.name = "Geometry"
	_add(_lab, _geo)

	_solid("Floor", Vector3(0, -0.5, -10), Vector3(80, 1, 80), "floor", "")

	# 1-қатар: жұқа аласа кедергілер (vault). Row 1: thin low obstacles to vault.
	_crates("Vault_0", Vector3(-8, 0, -7))
	_model_obstacle("Vault_1", "concrete_road_barrier", Vector3(-4, 0, -7), Vector3(1.54, 0.82, 0.5), "0.8 м\nбетон тосқауыл")
	_capped_wall("Vault_2", Vector3(0, 0, -7), Vector3(2.2, 1.0, 0.4), "brick", "1.0 м\nкірпіш қабырға")
	_railing("Vault_3", Vector3(4, 0, -7), 2.2, 1.2, 0.4, "1.2 м\nметалл қоршау")
	_capped_wall("Vault_4", Vector3(8, 0, -7), Vector3(2.2, 1.5, 0.4), "concrete", "1.5 м (тым биік / too high)")

	# 2-қатар: үстіне шығатын блоктар (mantle). Row 2: deep blocks to climb onto.
	_platform("Mantle_0", Vector3(-8, 0, -14.5), Vector3(2.6, 0.8, 3.0), "0.8 м\nағаш платформа")
	_loading_dock("Mantle_1", Vector3(-4, 0, -14.5), Vector3(2.6, 1.2, 3.0), "1.2 м\nбетон платформа")
	_capped_wall("Mantle_2", Vector3(0, 0, -14.5), Vector3(2.6, 1.6, 3.0), "brick", "1.6 м")
	_container("Mantle_3", Vector3(4, 0, -14.5), Vector3(2.6, 2.0, 3.0), "corrugated", "2.0 м")
	_container("Mantle_4", Vector3(8, 0, -14.5), Vector3(2.6, 2.6, 3.0), "rusty_green", "2.6 м\nжиекке асылу")

	# Ұзын ағаш қоршау: жүгіріп келіп секіріп өту. Long wooden fence for running vaults.
	_wood_fence("Fence", Vector3(0, 0, -23), 18.0, 0.9, 0.25)
	# Секіріп қол жетпейтін қабырға: жүгіріп кеп, табанмен басып, жиекті ұстап шығу.
	# Too high to reach with a jump: run in, plant a foot on it and climb out.
	_capped_wall("WallRun", Vector3(0, 0, -33), Vector3(4.0, 3.5, 1.6), "brick", "3.5 м\nжүгіріп кеп, ▲: қабырғаны басып шық")
	# Бассейн: сырттан баспалдақпен шығып, ішкі сатымен суға түсесің. Тереңдігі 1.45 м.
	# Pool: walk up the outer steps, down the inner steps into 1.45 m deep water.
	_pool(Vector3(-15, 0, -26.0))
	# Баспалдақпен 3.6 м мұнараға. Ladder up a 3.6 m tower.
	_capped_wall("LadderTower", Vector3(-22, 0, -30.0), Vector3(2.4, 3.6, 2.4), "concrete", "3.6 м\nбаспалдақпен шық")
	var lad := Node3D.new()
	lad.name = "Ladder"
	lad.set_script(load("res://addons/ladder_climb/ladder.gd"))
	lad.position = Vector3(-22, 0, -28.8 + 0.04)
	_add(_geo, lad)
	lad.set("height", 3.6)
	# Биік кірпіш қабырға. Tall brick wall.
	_capped_wall("Wall", Vector3(13, 0, -12), Vector3(0.5, 4.0, 14), "brick", "Қабырға 4 м")
	_stairs(Vector3(-14, 0, -3), 8, 0.2, 0.35, 2.4)
	# Астынан өтетін тосқауылдар. Low barriers: crouch or slide under.
	_slide_bar("SlideBar_0", Vector3(4, 0, 0), 2.4, 0.95, 0.25, "0.95 м\nтек сырғып өтеді")
	_slide_bar("SlideBar_1", Vector3(8, 0, 0), 2.4, 1.3, 0.25, "1.3 м\nотырып немесе сырғып өт")
	_capped_wall("StairsTop", Vector3(-14, 0, -7.6), Vector3(2.4, 1.6, 3.0), "concrete", "")
	_capped_wall("LedgeTower", Vector3(-14, 0, -11.6), Vector3(2.4, 3.2, 2.0), "concrete", "3.2 м\nбаспалдақтан секіріп асыл")

	_props()
	_arena()

	var player: Node3D = load("res://scenes/player.tscn").instantiate()
	player.name = "Player"
	_add(_lab, player)

	var touch := CanvasLayer.new()
	touch.name = "TouchControls"
	touch.set_script(load("res://ui/touch_controls.gd"))
	_add(_lab, touch)

	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(load("res://ui/hud.gd"))
	_add(_lab, hud)
	hud.set("player_path", NodePath("../Player"))

	# Оқ ату және жарылыс батырмалары (рэгдолл сынағы). Shot / explosion buttons for the ragdoll.
	var hits := CanvasLayer.new()
	hits.name = "HitButtons"
	hits.set_script(load("res://ui/hit_buttons.gd"))
	_add(_lab, hits)
	hits.set("player_path", NodePath("../Player"))

	# Қару ауыстыру, оқтау, анимациялар тізімі. Weapon switch, reload, animation list.
	var game := CanvasLayer.new()
	game.name = "GameButtons"
	game.set_script(load("res://ui/game_buttons.gd"))
	_add(_lab, game)
	game.set("player_path", NodePath("../Player"))

	# Басты мәзірге қайту батырмасы. Back-to-menu button.
	var back := CanvasLayer.new()
	back.name = "MenuButton"
	back.set_script(load("res://ui/menu_button.gd"))
	_add(_lab, back)

	_save(_lab, "res://scenes/lab.tscn")


func _add(parent: Node, child: Node) -> void:
	parent.add_child(child)
	child.owner = _lab


## Көрінетін қорап (коллизиясыз). Visual-only box.
func _box_mesh(parent: Node3D, node_name: String, center: Vector3, size: Vector3, mat: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = center
	mi.material_override = _mats[mat]
	_add(parent, mi)
	return mi


## Коллизия денесі: аяқ табаны base (жердегі ортасы), өлшемі size.
## Static body whose box collider sits on the ground at base.
func _body(body_name: String, base: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.position = base
	_add(_geo, body)
	var cs := CollisionShape3D.new()
	cs.name = "Collision"
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = Vector3(0, size.y * 0.5, 0)
	_add(body, cs)
	return body


func _solid(body_name: String, center: Vector3, size: Vector3, mat: String, label: String) -> void:
	var body := _body(body_name, center - Vector3(0, size.y * 0.5, 0), size)
	_box_mesh(body, "Mesh", Vector3(0, size.y * 0.5, 0), size, mat)
	if label != "":
		_label(body, label, Vector3(0, size.y + 0.45, 0))


## Қабырға + үстінде сәл шығыңқы бетон тақта (жиегі шынайы көрінеді).
## Wall/block with a slightly overhanging concrete coping on top.
func _capped_wall(body_name: String, base: Vector3, size: Vector3, mat: String, label: String) -> void:
	var body := _body(body_name, base, size)
	var cap_h := 0.08
	_box_mesh(body, "Mesh", Vector3(0, (size.y - cap_h) * 0.5, 0), Vector3(size.x, size.y - cap_h, size.z), mat)
	_box_mesh(body, "Coping", Vector3(0, size.y - cap_h * 0.5, 0), Vector3(size.x + 0.06, cap_h, size.z + 0.06), "concrete")
	if label != "":
		_label(body, label, Vector3(0, size.y + 0.45, 0))


## Екі ағаш жәшік қатар (Poly Haven wooden_crate_02). Two crates side by side.
func _crates(body_name: String, base: Vector3) -> void:
	var size := Vector3(2.32, 0.45, 0.52)
	var body := _body(body_name, base, size)
	for i in 2:
		var crate := _instance(body, "wooden_crate_02", "Crate%d" % i)
		crate.position = Vector3(-0.58 + i * 1.16, 0, 0)
		crate.rotation_degrees.y = 90.0 + (4.0 if i == 1 else -3.0)
	_label(body, "0.45 м\nағаш жәшіктер", Vector3(0, size.y + 0.45, 0))


func _model_obstacle(body_name: String, model: String, base: Vector3, collider: Vector3, label: String) -> void:
	var body := _body(body_name, base, collider)
	_instance(body, model, "Model")
	_label(body, label, Vector3(0, collider.y + 0.45, 0))


func _instance(parent: Node3D, model: String, node_name: String) -> Node3D:
	var scene: PackedScene = load("%s%s/%s_1k.gltf" % [MODELS, model, model])
	var inst: Node3D = scene.instantiate()
	inst.name = node_name
	_add(parent, inst)
	return inst


## Металл қоршау: тіректер, үстіңгі және ортаңғы құбыр. Коллизиясы тұтас қорап.
## Steel railing: posts + top and middle rails; solid box collider.
func _railing(body_name: String, base: Vector3, length: float, height: float, depth: float, label: String) -> void:
	var body := _body(body_name, base, Vector3(length, height, depth))
	var posts := int(ceil(length / 1.0)) + 1
	for i in posts:
		var x := -length * 0.5 + length * i / float(posts - 1)
		_cylinder(body, "Post%d" % i, Vector3(x, height * 0.5, 0), 0.03, height, false)
	_cylinder(body, "TopRail", Vector3(0, height - 0.03, 0), 0.035, length + 0.04, true)
	_cylinder(body, "MidRail", Vector3(0, height * 0.5, 0), 0.025, length, true)
	_box_mesh(body, "Foot", Vector3(0, 0.05, 0), Vector3(length + 0.1, 0.1, depth), "concrete")
	_label(body, label, Vector3(0, height + 0.45, 0))


func _cylinder(parent: Node3D, node_name: String, pos: Vector3, radius: float, length: float, horizontal: bool) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = length
	cm.radial_segments = 12
	mi.mesh = cm
	mi.position = pos
	if horizontal:
		mi.rotation_degrees.z = 90.0
	mi.material_override = _mats["steel"]
	_add(parent, mi)


## Астынан өтетін аласа тосқауыл: тұрып өтпейді, отырып немесе сырғып өтеді.
## Low barrier: blocked standing, passable crouched or sliding.
func _slide_bar(body_name: String, base: Vector3, width: float, bottom: float, thick: float, label: String) -> void:
	var body := StaticBody3D.new()
	body.name = body_name
	body.position = base
	_add(_geo, body)
	var top := bottom + thick
	var parts := [
		["Bar", Vector3(0, bottom + thick * 0.5, 0), Vector3(width, thick, 0.2), "yellow"],
		["PostL", Vector3(-width * 0.5 - 0.06, top * 0.5, 0), Vector3(0.12, top, 0.12), "steel"],
		["PostR", Vector3(width * 0.5 + 0.06, top * 0.5, 0), Vector3(0.12, top, 0.12), "steel"],
	]
	for part: Array in parts:
		var cs := CollisionShape3D.new()
		cs.name = "Collision" + String(part[0])
		var shape := BoxShape3D.new()
		shape.size = part[2]
		cs.shape = shape
		cs.position = part[1]
		_add(body, cs)
		_box_mesh(body, part[0], part[1], part[2], part[3])
	_label(body, label, Vector3(0, top + 0.45, 0))


## Ағаш платформа: тақтай беті, бүйірінде тіректер. Wooden deck platform.
func _platform(body_name: String, base: Vector3, size: Vector3, label: String) -> void:
	var body := _body(body_name, base, size)
	_box_mesh(body, "Deck", Vector3(0, size.y - 0.06, 0), Vector3(size.x, 0.12, size.z), "planks")
	_box_mesh(body, "Skirt", Vector3(0, (size.y - 0.12) * 0.5, 0), Vector3(size.x - 0.1, size.y - 0.12, size.z - 0.1), "planks")
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box_mesh(body, "Leg_%d_%d" % [sx, sz], Vector3(sx * (size.x * 0.5 - 0.06), (size.y - 0.12) * 0.5, sz * (size.z * 0.5 - 0.06)), Vector3(0.14, size.y - 0.12, 0.14), "planks")
	_label(body, label, Vector3(0, size.y + 0.45, 0))


## Бетон тиеу алаңы: жиегінде сары қауіпсіздік жолағы. Concrete dock with a yellow edge.
func _loading_dock(body_name: String, base: Vector3, size: Vector3, label: String) -> void:
	var body := _body(body_name, base, size)
	_box_mesh(body, "Mesh", Vector3(0, size.y * 0.5, 0), size, "concrete")
	_box_mesh(body, "EdgeStripe", Vector3(0, size.y - 0.05, size.z * 0.5 + 0.005), Vector3(size.x, 0.1, 0.01), "yellow")
	_box_mesh(body, "Bumper", Vector3(0, size.y - 0.3, size.z * 0.5 + 0.05), Vector3(size.x * 0.7, 0.25, 0.1), "rusty_green")
	_label(body, label, Vector3(0, size.y + 0.45, 0))


## Контейнер/қойма: гофр темір қабырға, жақтауы болат. Container-like block.
func _container(body_name: String, base: Vector3, size: Vector3, mat: String, label: String) -> void:
	var body := _body(body_name, base, size)
	_box_mesh(body, "Shell", Vector3(0, size.y * 0.5, 0), size - Vector3(0.04, 0.0, 0.04), mat)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box_mesh(body, "Corner_%d_%d" % [sx, sz], Vector3(sx * (size.x * 0.5 - 0.06), size.y * 0.5, sz * (size.z * 0.5 - 0.06)), Vector3(0.14, size.y, 0.14), "rusty_green")
	_box_mesh(body, "TopRail", Vector3(0, size.y - 0.05, 0), Vector3(size.x, 0.1, size.z), "rusty_green")
	_label(body, label, Vector3(0, size.y + 0.45, 0))


## Ағаш қоршау: тақтайлар және 2 м сайын тірек. Wooden board fence with posts.
func _wood_fence(body_name: String, base: Vector3, length: float, height: float, depth: float) -> void:
	var body := _body(body_name, base, Vector3(length, height, depth))
	_box_mesh(body, "Boards", Vector3(0, height * 0.5, 0), Vector3(length, height - 0.04, 0.06), "planks")
	var posts := int(length / 2.0) + 1
	for i in posts:
		var x := -length * 0.5 + length * i / float(posts - 1)
		_box_mesh(body, "Post%d" % i, Vector3(x, height * 0.5 + 0.02, 0), Vector3(0.1, height + 0.04, depth), "planks")
	_box_mesh(body, "TopBoard", Vector3(0, height - 0.02, 0), Vector3(length, 0.04, depth), "planks")
	_label(body, "Ағаш қоршау 0.9 м", Vector3(0, height + 0.45, 0))


## Безендіру: бөшкелер мен жәшіктер (жолға кедергі жасамайды). Decorative props.
func _props() -> void:
	var spots := [
		["Barrel_01", Vector3(-11.2, 0, -6.4), 0.0], ["Barrel_01", Vector3(-10.6, 0, -6.9), 40.0],
		["Barrel_01", Vector3(10.8, 0, -18.2), 10.0], ["wooden_crate_02", Vector3(10.5, 0, -6.2), 25.0],
		["wooden_crate_02", Vector3(-10.8, 0, -17.8), 80.0], ["concrete_road_barrier", Vector3(5.5, 0, -26.0), 0.0],
		["concrete_road_barrier", Vector3(-5.5, 0, -26.0), 0.0], ["Barrel_01", Vector3(11.4, 0, 1.5), 0.0],
	]
	var sizes := {
		"Barrel_01": Vector3(0.56, 0.87, 0.56),
		"wooden_crate_02": Vector3(0.52, 0.45, 1.16),
		"concrete_road_barrier": Vector3(1.54, 0.82, 0.5),
	}
	for i in spots.size():
		var model: String = spots[i][0]
		var body := _body("Prop%d" % i, spots[i][1], sizes[model])
		body.rotation_degrees.y = spots[i][2]
		_instance(body, model, "Model")


## Сынақ алаңы (бастапқы нүктенің артында, +Z): қарулар, манекендер, сынатын жәшіктер.
## Test arena behind the start point (+Z): weapon pickups, dummies, breakable props.
func _arena() -> void:
	var arena := Node3D.new()
	arena.name = "Arena"
	_add(_lab, arena)
	_label(arena, "СЫНАҚ АЛАҢЫ\nқаруды ал, манекендерді соқ", Vector3(0, 3.2, 7.0))
	# Қару жатқан жерлер. Weapon pickups near the start.
	var picks := [["PickupSword", WeaponModels.SWORD, Vector3(-2.0, 0, 3.0)], ["PickupPistol", WeaponModels.PISTOL, Vector3(2.0, 0, 3.0)]]
	for p in picks:
		var pick := Area3D.new()
		pick.name = p[0]
		pick.set_script(load("res://scripts/weapon_pickup.gd"))
		pick.set("weapon", p[1])
		pick.position = p[2]
		_add(arena, pick)
	# Манекендер: [атауы, күйі, түсі, орны, патруль нүктесі]. Dummies: name, mode, tint, spot, patrol offset.
	var dummies := [
		["Dummy_Idle", &"idle", Color(0.95, 0.55, 0.3), Vector3(-4.0, 0, 9.0), Vector3.ZERO],
		["Dummy_Talk", &"talk", Color(0.4, 0.7, 0.95), Vector3(-1.5, 0, 11.0), Vector3.ZERO],
		["Dummy_Patrol", &"patrol", Color(0.55, 0.85, 0.45), Vector3(1.5, 0, 9.0), Vector3(5.0, 0, 0)],
		["Dummy_Zombie", &"zombie", Color(0.6, 0.75, 0.55), Vector3(5.0, 0, 14.0), Vector3.ZERO],
		["Dummy_Dance", &"dance", Color(0.9, 0.45, 0.75), Vector3(-6.5, 0, 13.0), Vector3.ZERO],
	]
	for d in dummies:
		var dummy: Node3D = load("res://scenes/dummy.tscn").instantiate()
		dummy.name = d[0]
		dummy.set("mode", d[1])
		dummy.set("tint", d[2])
		dummy.position = d[3]
		dummy.rotation_degrees.y = 180.0
		dummy.set("patrol_offset", d[4])
		_add(arena, dummy)
	# Сынатын жәшіктер мен жарылатын бөшкелер (addons/bala_destruction).
	# Breakable crates and explosive barrels from the destruction package.
	var crate_tex: Texture2D = load("res://props/crate.png")
	var crate_mat := StandardMaterial3D.new()
	crate_mat.albedo_texture = crate_tex
	crate_mat.roughness = 0.85
	var inside_mat := StandardMaterial3D.new()
	inside_mat.albedo_texture = load("res://props/inside.png")
	inside_mat.roughness = 0.9
	var crack: AudioStream = load("res://props/crack.wav")
	var crate_data: Resource = load("res://props/crate_fracture.tres")
	var crate_spots := [Vector3(7.5, 0.5, 8.5), Vector3(8.6, 0.5, 8.5), Vector3(8.05, 1.5, 8.5), Vector3(-8.0, 0.5, 8.0), Vector3(-8.0, 1.5, 8.0)]
	for k in crate_spots.size():
		var rb := RigidBody3D.new()
		rb.name = "Body"
		rb.mass = 15.0
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE
		mi.mesh = bm
		mi.material_override = crate_mat
		rb.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		var sh := BoxShape3D.new()
		sh.size = Vector3.ONE
		cs.shape = sh
		rb.add_child(cs)
		var crate := _destructible("Crate%d" % (k + 1), rb, crate_spots[k])
		crate.set("fracture_data", crate_data)
		crate.set("health", 30.0)
		crate.set("mass", 15.0)
		crate.set("impact_break_speed", 9.0)
		crate.set("interior_material", crate_mat)
		crate.set("break_sound", crack)
		_add(arena, crate)
		for c in [rb, mi, cs]:
			c.owner = _lab
	# Жарылыс сахнасы: бөшке сынғанда пайда болады. Explosion spawned when a barrel breaks.
	var blast := Node3D.new()
	blast.name = "BarrelExplosion"
	blast.set_script(load("res://addons/bala_destruction/explosion.gd"))
	blast.set("radius", 4.0)
	blast.set("force", 20.0)
	blast.set("damage", 70.0)
	blast.set("delay", 0.12)
	blast.set("sound", load("res://props/explosion.wav"))
	var blast_scene := PackedScene.new()
	blast_scene.pack(blast)
	ResourceSaver.save(blast_scene, "res://props/barrel_explosion.tscn")
	blast.free()
	var barrel_mat := StandardMaterial3D.new()
	barrel_mat.albedo_texture = load("res://props/barrel.png")
	barrel_mat.metallic = 0.4
	barrel_mat.roughness = 0.5
	var barrel_data: Resource = load("res://props/barrel_fracture.tres")
	var barrel_spots := [Vector3(6.5, 0.6, 12.0), Vector3(7.6, 0.6, 12.6), Vector3(-7.5, 0.6, 11.0)]
	for k in barrel_spots.size():
		var rb := RigidBody3D.new()
		rb.name = "Body"
		rb.mass = 30.0
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		var cm := CylinderMesh.new()
		cm.top_radius = 0.4
		cm.bottom_radius = 0.4
		cm.height = 1.2
		cm.radial_segments = 14
		cm.rings = 1
		mi.mesh = cm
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
		barrel.set("fracture_data", barrel_data)
		barrel.set("health", 25.0)
		barrel.set("mass", 30.0)
		barrel.set("interior_material", inside_mat)
		barrel.set("break_sound", crack)
		barrel.set("spawn_on_break", load("res://props/barrel_explosion.tscn"))
		_add(arena, barrel)
		for c in [rb, mi, cs]:
			c.owner = _lab


func _destructible(node_name: String, body: Node3D, pos: Vector3) -> Node3D:
	var d := Node3D.new()
	d.name = node_name
	d.set_script(load("res://addons/bala_destruction/destructible.gd"))
	d.position = pos
	d.add_child(body)
	d.set("piece_lifetime", 6.0)
	d.add_to_group("breakable", true)
	return d


func _label(parent: Node3D, text: String, pos: Vector3) -> void:
	var l := Label3D.new()
	l.name = "Label"
	l.text = text
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 40
	l.pixel_size = 0.005
	l.outline_size = 10
	l.modulate = Color(1, 1, 1, 0.85)
	_add(parent, l)


## Бетон баспалдақ + көрінбейтін еңіс (кейіпкер оңай көтеріледі) + металл тұтқа.
## Concrete steps, invisible ramp collision so walking up is smooth, steel handrail.
## Бассейн: төрт қабырға (1.6 м), сыртында баспалдақ, ішінде суға түсетін саты, су.
## origin - алдыңғы (+Z) қабырғаның сыртқы ортасы, бассейн -Z жаққа созылады.
## Pool: four 1.6 m walls, outer stairs, inner steps into the water. origin is the
## outer middle of the front (+Z) wall; the pool extends toward -Z.
func _pool(origin: Vector3) -> void:
	var inner := Vector2(6.0, 8.0)
	var wall_h := 1.6
	var t := 0.4
	var cz := origin.z - t - inner.y * 0.5
	_capped_wall("PoolWallFront", Vector3(origin.x, 0, origin.z - t * 0.5), Vector3(inner.x + 2 * t, wall_h, t), "concrete", "")
	# Арты кең: судан жиекке қарап секіріп шығуға болады. The back is a wide deck you
	# can climb onto from the water.
	var deck := 1.4
	_capped_wall("PoolWallBack", Vector3(origin.x, 0, cz - inner.y * 0.5 - deck * 0.5), Vector3(inner.x + 2 * t, wall_h, deck), "concrete", "")
	_capped_wall("PoolWallLeft", Vector3(origin.x - inner.x * 0.5 - t * 0.5, 0, cz), Vector3(t, wall_h, inner.y), "concrete", "")
	_capped_wall("PoolWallRight", Vector3(origin.x + inner.x * 0.5 + t * 0.5, 0, cz), Vector3(t, wall_h, inner.y), "concrete", "")
	# Сырттағы баспалдақ қабырғаға дейін. Outer stairs up to the front wall.
	_stairs(Vector3(origin.x, 0, origin.z + 8 * 0.35), 8, 0.2, 0.35, 2.0)
	# Ішкі саты: жоғарыдан суға қарай төмендейді. Inner steps going down into the water.
	var body := StaticBody3D.new()
	body.name = "PoolSteps"
	body.position = Vector3(origin.x, 0, origin.z - t)
	_add(_geo, body)
	var n := 7
	var run := 0.35
	for i in n:
		var h := wall_h - 0.2 * (i + 1)
		_box_mesh(body, "Step%d" % i, Vector3(0, h * 0.5, -run * (i + 0.5)), Vector3(2.0, h, run), "concrete")
	var cs := CollisionShape3D.new()
	cs.name = "Ramp"
	var hull := ConvexPolygonShape3D.new()
	hull.points = PackedVector3Array([
		Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(-1, wall_h - 0.2, 0), Vector3(1, wall_h - 0.2, 0),
		Vector3(-1, 0, -run * n), Vector3(1, 0, -run * n),
	])
	cs.shape = hull
	_add(body, cs)
	var water := Node3D.new()
	water.name = "Water"
	water.set_script(load("res://addons/water_swim/water_volume.gd"))
	water.position = Vector3(origin.x, 0, cz)
	_add(_geo, water)
	water.set("size", Vector3(inner.x, 1.45, inner.y))
	_label(body, "Бассейн 1.45 м\nсуға түс, жүз", Vector3(0, wall_h + 0.9, 0.4))


func _stairs(base: Vector3, count: int, rise: float, run: float, width: float) -> void:
	var body := StaticBody3D.new()
	body.name = "Stairs"
	body.position = base
	_add(_geo, body)
	for i in count:
		var h := rise * (i + 1)
		_box_mesh(body, "Step%d" % i, Vector3(0, h * 0.5, -run * (i + 0.5)), Vector3(width, h, run), "concrete")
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
	# Тұтқа (тек көрініс). Handrail, visual only.
	var rail_len := sqrt(total_len * total_len + total_h * total_h)
	var rail := MeshInstance3D.new()
	rail.name = "Handrail"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.025
	cm.bottom_radius = 0.025
	cm.height = rail_len
	rail.mesh = cm
	rail.material_override = _mats["steel"]
	rail.position = Vector3(w + 0.05, total_h * 0.5 + 0.9, -total_len * 0.5)
	rail.rotation.x = -(PI * 0.5 - atan2(total_h, total_len))
	_add(body, rail)
	for i in 3:
		var t := i / 2.0
		_cylinder(body, "RailPost%d" % i, Vector3(w + 0.05, total_h * t + 0.45, -total_len * t), 0.02, 0.9, false)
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
