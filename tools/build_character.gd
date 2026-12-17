extends SceneTree
## Quaternius UAL 1 + UAL 2 анимацияларын бір кітапханаға жинайды (characters/ual/ual_anims.res).
## Builds one AnimationLibrary for the UAL2 mannequin from both Quaternius libraries (CC0).
##   godot --headless --path . -s res://tools/build_character.gd
##
## UAL 1 (OpenGameArt нұсқасы) ескі "DEF-*" сүйек аттарын қолданады, UAL 2 жаңа аттарды.
## Екі қаңқаның rest позасы бірдей (тексерілген: айырма < 0.001), сондықтан
## retarget = тек сүйек атын ауыстыру, анимация сапасы өзгермейді.
## Both rigs share the exact same rest pose, so retargeting is a lossless bone rename.

const UAL1_PATH := "res://third_party/quaternius_ual1/AnimationLibrary_Godot_Standard.glb"
## Кейіпкер моделі де, UAL 2 анимациялары да осы файлда. Godot оны анимациясыз
## импорттайды (тек модель), ал анимацияларды бұл скрипт GLB-ден тікелей оқиды.
## The project imports this GLB without animations; this tool reads them straight from the file.
const UAL2_PATH := "res://characters/ual/UAL2_Standard.glb"
const OUT_PATH := "res://characters/ual/ual_anims.res"
const SKEL := "Armature/Skeleton3D"

## Біздің ат -> [кітапхана, бастапқы ат, loop, root motion алып тастау, (басы, соңы секундпен)]
## Our name -> [library, source name, loop, strip root motion, (optional trim start, end)]
const CLIPS := {
	# Негізгі күйлер (AnimationTree қолданады). Core states used by the AnimationTree.
	"idle": ["ual1", "Idle_Loop", true, false],
	"walk": ["ual1", "Walk_Loop", true, false],
	"run": ["ual1", "Jog_Fwd_Loop", true, false],
	"sprint": ["ual1", "Sprint_Loop", true, false],
	# Басындағы отыру кадрын қысқартамыз: физика секіруді бірден бастайды.
	# Trim the crouch: physics launches immediately on press.
	"jump": ["ual1", "Jump_Start", false, false, 0.07, 1.33],
	"fall": ["ual1", "Jump_Loop", true, false],
	# Қону бірден соққыдан басталсын. Start right at the impact.
	"land": ["ual1", "Jump_Land", false, false, 0.06, 1.27],
	# vault төменде құрастырылады (COMPOSITES). vault is assembled below.
	"mantle": ["ual2", "ClimbUp_1m_RM", false, true],
	# Келесі жүйелерге қор (ragdoll, соққы, сырғу т.б.). Extras for upcoming systems.
	"roll": ["ual1", "Roll", false, false],
	"crouch_idle": ["ual1", "Crouch_Idle_Loop", true, false],
	"crouch_walk": ["ual1", "Crouch_Fwd_Loop", true, false],
	"push": ["ual1", "Push_Loop", true, false],
	"hit_chest": ["ual1", "Hit_Chest", false, false],
	"hit_head": ["ual1", "Hit_Head", false, false],
	"death": ["ual1", "Death01", false, false],
	"interact": ["ual1", "Interact", false, false],
	"hit_knockback": ["ual2", "Hit_Knockback", false, false],
	"get_up": ["ual2", "LayToIdle", false, false],
	"slide_start": ["ual2", "Slide_Start", false, false],
	"slide_loop": ["ual2", "Slide_Loop", true, false],
	"slide_exit": ["ual2", "Slide_Exit", false, false],
	"ninja_jump_start": ["ual2", "NinjaJump_Start", false, false],
	"ninja_jump_loop": ["ual2", "NinjaJump_Idle_Loop", true, false],
	"ninja_jump_land": ["ual2", "NinjaJump_Land", false, false],
	"rail_idle": ["ual2", "Idle_Rail_Loop", true, false],
	# Жүзу. Swimming (treading water and the forward stroke).
	"swim_idle": ["ual1", "Swim_Idle_Loop", true, false],
	"swim_fwd": ["ual1", "Swim_Fwd_Loop", true, false],
	"tpose": ["ual2", "A_TPose", false, false],
	# Жұдырықпен соққы комбосы (зертханадағы F / ✊ батырма). Punch combo for the lab.
	"punch_jab": ["ual1", "Punch_Jab", false, false],
	"punch_cross": ["ual1", "Punch_Cross", false, false],
	"hook": ["ual2", "Melee_Hook", false, false],
	"hook_rec": ["ual2", "Melee_Hook_Rec", false, false],
	# Қылыш комбосы. Sword combo (two quick slashes and a heavy spin).
	"sword_a": ["ual2", "Sword_Regular_A", false, false],
	"sword_a_rec": ["ual2", "Sword_Regular_A_Rec", false, false],
	"sword_b": ["ual2", "Sword_Regular_B", false, false],
	"sword_b_rec": ["ual2", "Sword_Regular_B_Rec", false, false],
	"sword_c": ["ual2", "Sword_Regular_C", false, false],
	"sword_block": ["ual2", "Sword_Block", false, false],
	# Тапанша. Pistol hold, shot, reload.
	"pistol_idle": ["ual1", "Pistol_Idle_Loop", true, false],
	"pistol_aim": ["ual1", "Pistol_Aim_Neutral", true, false],
	"pistol_shoot": ["ual1", "Pistol_Shoot", false, false],
	"pistol_reload": ["ual1", "Pistol_Reload", false, false],
	# Манекен-нысаналардың мінез-құлқы. Behaviours for the target mannequins.
	"zombie_walk": ["ual2", "Zombie_Walk_Fwd_Loop", true, false],
	"zombie_idle": ["ual2", "Zombie_Idle_Loop", true, false],
	"dance": ["ual1", "Dance_Loop", true, false],
	"idle_talking": ["ual1", "Idle_Talking_Loop", true, false],
	"idle_fold_arms": ["ual2", "Idle_FoldArms_Loop", true, false],
	"walk_formal": ["ual1", "Walk_Formal_Loop", true, false],
}

## Бірнеше кесіндіден жасалған анимациялар: [[біздің ат, басы, соңы], ...]
## Animations assembled from segments of clips above.
## vault: тізені көтеріп секіру (NinjaJump) + сол позадан қону. Екі кесіндінің
## шекарасындағы поза бірдей (тексерілген), сондықтан тігісі көрінбейді.
## vault = tuck jump take-off + landing; both share the same tuck pose at the seam.
## jump_stand: тұрып секіру. Алдымен 0.1 с шоқиған позада тұрады (AnimationTree
## тұрған позадан осы позаға жұмсақ ауысады), сосын итеріліп ұшады.
## Төртінші сан берілсе - кесіндінің нақты ұзақтығы (басы = соңы болса, поза ұсталады).
## jump_stand = standing jump: holds the crouch for 0.1 s (the tree blends into it
## from idle), then pushes off. An optional 4th value sets the segment duration
## (from == to holds that pose).
const COMPOSITES := {
	"vault": [["ninja_jump_start", 0.0, 0.42], ["ninja_jump_land", 0.0, 0.5]],
	"jump_stand": [["ninja_jump_start", 0.02, 0.02, 0.1], ["ninja_jump_start", 0.02, 0.6]],
	# jump_run: жүгіріп секіру - sprint циклінің ұшу сәті (артқы аяқ артта, алдыңғы алда)
	# баяулатылып созылады, соңында алдыңғы аяқ жерге қарай түседі.
	# jump_run = running leap: the sprint flight phase (rear leg back, lead leg forward)
	# slowed down, the lead leg slowly reaching down for the landing.
	"jump_run": [["sprint", 0.13, 0.23, 0.2], ["sprint", 0.23, 0.28, 0.6]],
	# ledge_climb: асылып тұрып тартылған соң жиектен асу (ClimbUp_1m-ның қол жиекте тұрған жерінен).
	# ledge_climb = moving over the edge after the pull-up (ClimbUp_1m from hands-on-ledge).
	"ledge_climb": [["mantle", 0.1, 0.667]],
	# roll_land: биіктен жүгіріп қонғанда домалау. Roll клипінің алғашқы сүңгу бөлігі
	# алынып тасталды: қол жерге тиген сәттен басталады.
	# roll_land = landing roll: the dive at the start of Roll is cut, it starts as the hands reach the ground.
	"roll_land": [["roll", 0.45, 1.47]],
	# slide: жүгіріп келіп жерге түсу (Slide_Start) + жерде сырғу (Slide_Loop бөлігі).
	# slide = drop into the slide from a run, then the lying slide pose.
	"slide": [["slide_start", 0.0, 0.83], ["slide_loop", 0.0, 1.2]],
	# hook_full: бүйірден соғу + қалпына келу (комбоның үшінші соққысы).
	# hook_full = hook punch followed by its recovery (third hit of the combo).
	"hook_full": [["hook", 0.0, 0.467], ["hook_rec", 0.0, 0.6]],
	"sword_1": [["sword_a", 0.0, 0.433], ["sword_a_rec", 0.0, 0.967]],
	"sword_2": [["sword_b", 0.0, 0.533], ["sword_b_rec", 0.0, 1.033]],
}
const BAKE_FPS := 30.0

const BODY_MAP := {
	"root": "root", "DEF-hips": "pelvis", "DEF-spine.001": "spine_01", "DEF-spine.002": "spine_02",
	"DEF-spine.003": "spine_03", "DEF-neck": "neck_01", "DEF-head": "Head",
	"DEF-thigh.L": "thigh_l", "DEF-shin.L": "calf_l", "DEF-foot.L": "foot_l", "DEF-toe.L": "ball_l",
	"DEF-thigh.R": "thigh_r", "DEF-shin.R": "calf_r", "DEF-foot.R": "foot_r", "DEF-toe.R": "ball_r",
}
const PART_MAP := {
	"shoulder": "clavicle", "upper_arm": "upperarm", "forearm": "lowerarm", "hand": "hand",
	"f_index": "index", "f_middle": "middle", "f_pinky": "pinky", "f_ring": "ring", "thumb": "thumb",
}


func _initialize() -> void:
	var ual1 := _gltf_player(UAL1_PATH)
	var ual2 := _gltf_player(UAL2_PATH)
	var ual2_scene := ual2.get_parent()
	var skel: Skeleton3D = ual2_scene.get_node(SKEL)

	var lib := AnimationLibrary.new()
	for our_name: String in CLIPS:
		var spec: Array = CLIPS[our_name]
		var src: AnimationPlayer = ual1 if spec[0] == "ual1" else ual2
		var src_name: String = spec[1]
		if not src.has_animation(src_name):
			push_error("missing animation %s in %s" % [src_name, spec[0]])
			continue
		var anim: Animation = src.get_animation(src_name).duplicate(true)
		anim.resource_name = our_name
		if spec[0] == "ual1":
			_rename_tracks(anim, skel)
		anim.loop_mode = Animation.LOOP_LINEAR if spec[2] else Animation.LOOP_NONE
		if spec[3]:
			_strip_root_motion(anim, skel)
		if spec.size() >= 6:
			anim = _concat([[anim, spec[4], spec[5]]], skel)
			anim.resource_name = our_name
			anim.loop_mode = Animation.LOOP_LINEAR if spec[2] else Animation.LOOP_NONE
		lib.add_animation(StringName(our_name), anim)
		print("  %-16s <- %s/%s  %.2fs" % [our_name, spec[0], src_name, anim.length])

	for our_name: String in COMPOSITES:
		var parts: Array = []
		for seg: Array in COMPOSITES[our_name]:
			var part: Array = [lib.get_animation(StringName(seg[0])), seg[1], seg[2]]
			if seg.size() > 3:
				part.append(seg[3])
			parts.append(part)
		var anim := _concat(parts, skel)
		anim.resource_name = our_name
		anim.loop_mode = Animation.LOOP_NONE
		lib.add_animation(StringName(our_name), anim)
		print("  %-16s <- composite  %.2fs" % [our_name, anim.length])

	var err := ResourceSaver.save(lib, OUT_PATH)
	print("saved ", OUT_PATH, " err=", err, " (", lib.get_animation_list().size(), " animations)")
	ual2_scene.free()
	ual1.get_parent().free()
	quit(0 if err == OK else 1)


## Кесінділерді бір анимацияға 30 FPS-пен қайта жазады (кесу және тігу).
## Resamples [anim, from, to, (duration)] segments back to back into one new animation.
func _concat(parts: Array, skel: Skeleton3D) -> Animation:
	var out := Animation.new()
	var keys := {} # "type|path" -> [type, path]
	for part: Array in parts:
		var a: Animation = part[0]
		for i in a.get_track_count():
			var ty := a.track_get_type(i)
			if ty in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
				keys["%d|%s" % [ty, a.track_get_path(i)]] = [ty, a.track_get_path(i)]
	var total := 0.0
	for part: Array in parts:
		total += _part_duration(part)
	out.length = total
	for k: String in keys:
		var ty: int = keys[k][0]
		var path: NodePath = keys[k][1]
		var bone := skel.find_bone(path.get_concatenated_subnames())
		var rest := skel.get_bone_rest(bone) if bone >= 0 else Transform3D()
		var ti := out.add_track(ty)
		out.track_set_path(ti, path)
		var offset := 0.0
		for pi in parts.size():
			var part: Array = parts[pi]
			var a: Animation = part[0]
			var from: float = part[1]
			var to: float = part[2]
			var src := a.find_track(path, ty)
			var dur := _part_duration(part)
			var n := maxi(1, ceili(dur * BAKE_FPS))
			var last := pi == parts.size() - 1
			for f in (n + 1 if last else n):
				var u := float(f) / n
				var st := lerpf(from, to, u)
				var t := offset + dur * u
				match ty:
					Animation.TYPE_POSITION_3D:
						out.position_track_insert_key(ti, t, a.position_track_interpolate(src, st) if src >= 0 else rest.origin)
					Animation.TYPE_ROTATION_3D:
						out.rotation_track_insert_key(ti, t, a.rotation_track_interpolate(src, st) if src >= 0 else rest.basis.get_rotation_quaternion())
					Animation.TYPE_SCALE_3D:
						out.scale_track_insert_key(ti, t, a.scale_track_interpolate(src, st) if src >= 0 else rest.basis.get_scale())
			offset += dur
	return out


## Кесінді ұзақтығы: берілсе - соны, әйтпесе бастапқы ұзындығы.
## Segment duration: explicit 4th value, else the source span.
func _part_duration(part: Array) -> float:
	if part.size() > 3:
		return float(part[3])
	return absf(float(part[2]) - float(part[1]))


func _gltf_player(path: String) -> AnimationPlayer:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(path, state)
	if err != OK:
		push_error("cannot read " + path)
		quit(1)
	var scene := doc.generate_scene(state)
	return scene.get_node("AnimationPlayer")


func _target_bone(src: String) -> String:
	if BODY_MAP.has(src):
		return BODY_MAP[src]
	var side := "l" if src.ends_with(".L") else "r"
	var parts := src.trim_prefix("DEF-").trim_suffix(".L").trim_suffix(".R").split(".")
	var base: String = PART_MAP.get(parts[0], "")
	if base == "":
		return ""
	if parts.size() > 1:
		return "%s_%s_%s" % [base, parts[1], side]
	return "%s_%s" % [base, side]


func _rename_tracks(anim: Animation, skel: Skeleton3D) -> void:
	for i in range(anim.get_track_count() - 1, -1, -1):
		var path := anim.track_get_path(i)
		var bone := path.get_concatenated_subnames()
		var target := _target_bone(bone)
		if target == "" or skel.find_bone(target) < 0:
			push_warning("drop track " + str(path))
			anim.remove_track(i)
			continue
		anim.track_set_path(i, NodePath("%s:%s" % [SKEL, target]))


## Root motion-ды алып тастау: root сүйегі орнында қалады, pelvis-тің көлденең
## жылжуы да жойылады (биіктік қалады). Денені TraversalVault өзі жылжытады.
## Keep the body in place: TraversalVault moves the capsule itself.
func _strip_root_motion(anim: Animation, skel: Skeleton3D) -> void:
	var root_rest := skel.get_bone_rest(skel.find_bone("root")).origin
	for i in anim.get_track_count():
		if anim.track_get_type(i) != Animation.TYPE_POSITION_3D:
			continue
		var bone := anim.track_get_path(i).get_concatenated_subnames()
		if bone == "root":
			for k in anim.track_get_key_count(i):
				anim.track_set_key_value(i, k, root_rest)
