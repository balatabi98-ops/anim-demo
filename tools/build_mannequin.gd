extends SceneTree
## Манекен кейіпкерін және оның анимацияларын жасайтын құрал.
## Generates characters/mannequin/mannequin.tscn and mannequin_anims.tres.
## Іске қосу / Run:  godot --headless --path . -s res://tools/build_mannequin.gd
##
## Модель +Z бағытына қарайды (glTF / Quaternius сияқты). Model faces +Z.
## Бұрыштар градуспен: X = алға/артқа, Z = бүйірге.
##   UpperLeg/UpperArm X теріс = алға (forward), LowerLeg X оң = тізе бүгу,
##   LowerArm X теріс = шынтақ бүгу, Spine X оң = алға еңкею,
##   .L қолы Z оң = сыртқа (out), .R қолы Z теріс = сыртқа.

const OUT_DIRS := ["res://characters/mannequin/", "res://addons/hit_ragdoll/demo/mannequin/"]
var OUT_DIR := ""
const SKEL := "Skeleton3D:"

const BONES := [
	# name, parent, rest offset
	["Hips", "", Vector3(0, 0.95, 0)],
	["Spine", "Hips", Vector3(0, 0.12, 0)],
	["Chest", "Spine", Vector3(0, 0.2, 0)],
	["Neck", "Chest", Vector3(0, 0.22, 0)],
	["Head", "Neck", Vector3(0, 0.1, 0)],
	["UpperArm.L", "Chest", Vector3(0.21, 0.17, 0)],
	["LowerArm.L", "UpperArm.L", Vector3(0, -0.28, 0)],
	["Hand.L", "LowerArm.L", Vector3(0, -0.26, 0)],
	["UpperArm.R", "Chest", Vector3(-0.21, 0.17, 0)],
	["LowerArm.R", "UpperArm.R", Vector3(0, -0.28, 0)],
	["Hand.R", "LowerArm.R", Vector3(0, -0.26, 0)],
	["UpperLeg.L", "Hips", Vector3(0.1, -0.05, 0)],
	["LowerLeg.L", "UpperLeg.L", Vector3(0, -0.42, 0)],
	["Foot.L", "LowerLeg.L", Vector3(0, -0.42, 0)],
	["UpperLeg.R", "Hips", Vector3(-0.1, -0.05, 0)],
	["LowerLeg.R", "UpperLeg.R", Vector3(0, -0.42, 0)],
	["Foot.R", "LowerLeg.R", Vector3(0, -0.42, 0)],
]

const ROT_BONES := ["Hips", "Spine", "Chest", "Neck", "Head",
	"UpperArm.L", "LowerArm.L", "Hand.L", "UpperArm.R", "LowerArm.R", "Hand.R",
	"UpperLeg.L", "LowerLeg.L", "Foot.L", "UpperLeg.R", "LowerLeg.R", "Foot.R"]


func _initialize() -> void:
	# Addon демосы өз көшірмесін алады, сонда addon жеке жұмыс істейді.
	# The hit_ragdoll demo gets its own copy so the addon stays self-contained.
	for dir in OUT_DIRS:
		OUT_DIR = dir
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
		_build_scene()
		_build_library()
	print("mannequin built")
	quit()


# ---------------------------------------------------------------- scene

func _build_scene() -> void:
	var root := Node3D.new()
	root.name = "Mannequin"
	var skel := Skeleton3D.new()
	skel.name = "Skeleton3D"
	root.add_child(skel)
	skel.owner = root
	for b in BONES:
		var idx := skel.add_bone(b[0])
		if b[1] != "":
			skel.set_bone_parent(idx, skel.find_bone(b[1]))
		skel.set_bone_rest(idx, Transform3D(Basis(), b[2]))
		skel.set_bone_pose_position(idx, b[2])

	var body := _mat(Color(0.93, 0.47, 0.16))
	var limb := _mat(Color(0.85, 0.85, 0.87))
	var dark := _mat(Color(0.12, 0.13, 0.15))
	_part(root, skel, "Hips", _box(Vector3(0.32, 0.18, 0.2)), Vector3(0, 0.0, 0), body)
	_part(root, skel, "Spine", _box(Vector3(0.3, 0.2, 0.18)), Vector3(0, 0.1, 0), body)
	_part(root, skel, "Chest", _box(Vector3(0.4, 0.26, 0.22)), Vector3(0, 0.12, 0), body)
	_part(root, skel, "Neck", _capsule(0.05, 0.14), Vector3(0, 0.05, 0), limb)
	_part(root, skel, "Head", _sphere(0.12), Vector3(0, 0.1, 0), limb)
	# Визор адамның қайда қарап тұрғанын көрсетеді. Visor shows facing.
	_part(root, skel, "Head", _box(Vector3(0.18, 0.06, 0.05)), Vector3(0, 0.12, 0.1), dark)
	for side in ["L", "R"]:
		_part(root, skel, "UpperArm." + side, _capsule(0.055, 0.3), Vector3(0, -0.14, 0), limb)
		_part(root, skel, "LowerArm." + side, _capsule(0.05, 0.28), Vector3(0, -0.13, 0), limb)
		_part(root, skel, "Hand." + side, _box(Vector3(0.06, 0.1, 0.09)), Vector3(0, -0.05, 0), dark)
		_part(root, skel, "UpperLeg." + side, _capsule(0.075, 0.44), Vector3(0, -0.21, 0), limb)
		_part(root, skel, "LowerLeg." + side, _capsule(0.065, 0.44), Vector3(0, -0.21, 0), limb)
		_part(root, skel, "Foot." + side, _box(Vector3(0.1, 0.07, 0.24)), Vector3(0, -0.02, 0.06), dark)

	var packed := PackedScene.new()
	var err := packed.pack(root)
	assert(err == OK)
	err = ResourceSaver.save(packed, OUT_DIR + "mannequin.tscn")
	assert(err == OK)
	root.free()


func _part(owner_node: Node, skel: Skeleton3D, bone: String, mesh: Mesh, offset: Vector3, mat: Material) -> void:
	var att_name := "Att_" + bone.replace(".", "_")
	var att := skel.get_node_or_null(att_name) as BoneAttachment3D
	if att == null:
		att = BoneAttachment3D.new()
		att.name = att_name
		att.bone_name = bone
		skel.add_child(att)
		att.owner = owner_node
	var mi := MeshInstance3D.new()
	mi.name = "Mesh%d" % att.get_child_count()
	mi.mesh = mesh
	mi.position = offset
	mi.material_override = mat
	att.add_child(mi)
	mi.owner = owner_node


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.6
	return m


func _box(s: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = s
	return m


func _capsule(r: float, h: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 12
	m.rings = 4
	return m


func _sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 16
	m.rings = 8
	return m


# ---------------------------------------------------------------- animations

func _build_library() -> void:
	var lib := AnimationLibrary.new()
	lib.add_animation(&"idle", _anim(_idle(), 2.4, true))
	lib.add_animation(&"walk", _anim(_walk(), 1.0, true))
	lib.add_animation(&"run", _anim(_run(), 0.72, true))
	lib.add_animation(&"jump", _anim(_jump(), 0.4, false))
	lib.add_animation(&"fall", _anim(_fall(), 0.8, true))
	lib.add_animation(&"land", _anim(_land(), 0.4, false))
	lib.add_animation(&"vault", _anim(_vault(), 0.9, false))
	lib.add_animation(&"mantle", _anim(_mantle(), 1.1, false))
	lib.add_animation(&"getup_back", _anim(_getup_back(), 1.65, false))
	lib.add_animation(&"getup_front", _anim(_getup_front(), 1.7, false))
	var err := ResourceSaver.save(lib, OUT_DIR + "mannequin_anims.tres")
	assert(err == OK)


## keys: Array of [time, pose Dictionary]. pose: bone -> Vector3(deg), "hips_y" -> float
func _anim(keys: Array, length: float, loop: bool) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for bone in ROT_BONES:
		var t := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(t, NodePath(SKEL + bone))
		a.track_set_interpolation_type(t, Animation.INTERPOLATION_CUBIC)
		for k in keys:
			var e: Vector3 = (k[1] as Dictionary).get(bone, Vector3.ZERO)
			var q := Quaternion.from_euler(Vector3(deg_to_rad(e.x), deg_to_rad(e.y), deg_to_rad(e.z)))
			a.rotation_track_insert_key(t, k[0], q)
	var pt := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(pt, NodePath(SKEL + "Hips"))
	a.track_set_interpolation_type(pt, Animation.INTERPOLATION_CUBIC)
	for k in keys:
		var y: float = (k[1] as Dictionary).get("hips_y", 0.0)
		var z: float = (k[1] as Dictionary).get("hips_z", 0.0)
		a.position_track_insert_key(pt, k[0], Vector3(0, 0.95 + y, z))
	return a


## Сол/оң жақты ауыстырады. Mirrors a pose left <-> right.
func _mirror(p: Dictionary) -> Dictionary:
	var m := {}
	for key in p:
		var v = p[key]
		var k2: String = key
		if k2.ends_with(".L"):
			k2 = k2.trim_suffix(".L") + ".R"
		elif k2.ends_with(".R"):
			k2 = k2.trim_suffix(".R") + ".L"
		if v is Vector3:
			v = Vector3(v.x, -v.y, -v.z)
		m[k2] = v
	return m


func _merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var r := a.duplicate()
	r.merge(b, true)
	return r


func _stand() -> Dictionary:
	return {
		"Spine": Vector3(2, 0, 0),
		"UpperArm.L": Vector3(0, 0, 7), "UpperArm.R": Vector3(0, 0, -7),
		"LowerArm.L": Vector3(-10, 0, 0), "LowerArm.R": Vector3(-10, 0, 0),
		"UpperLeg.L": Vector3(0, 0, 3), "UpperLeg.R": Vector3(0, 0, -3),
		"hips_y": -0.01,
	}


func _idle() -> Array:
	var a := _stand()
	var b := _merge(_stand(), {
		"Spine": Vector3(3, 0, 0), "Chest": Vector3(2, 0, 0), "Head": Vector3(-2, 4, 0),
		"UpperArm.L": Vector3(-2, 0, 9), "UpperArm.R": Vector3(-2, 0, -9),
		"hips_y": -0.018,
	})
	return [[0.0, a], [1.2, b], [2.4, a]]


func _walk() -> Array:
	var contact := {
		"Spine": Vector3(4, 0, 0), "Chest": Vector3(0, -4, 0), "Hips": Vector3(0, 5, 0),
		"UpperLeg.L": Vector3(-26, 0, 0), "LowerLeg.L": Vector3(5, 0, 0), "Foot.L": Vector3(-12, 0, 0),
		"UpperLeg.R": Vector3(20, 0, 0), "LowerLeg.R": Vector3(12, 0, 0), "Foot.R": Vector3(14, 0, 0),
		"UpperArm.L": Vector3(22, 0, 6), "LowerArm.L": Vector3(-12, 0, 0),
		"UpperArm.R": Vector3(-20, 0, -6), "LowerArm.R": Vector3(-22, 0, 0),
		"hips_y": -0.035,
	}
	var passing := {
		"Spine": Vector3(4, 0, 0),
		"UpperLeg.L": Vector3(2, 0, 0), "LowerLeg.L": Vector3(6, 0, 0), "Foot.L": Vector3(-6, 0, 0),
		"UpperLeg.R": Vector3(-8, 0, 0), "LowerLeg.R": Vector3(48, 0, 0), "Foot.R": Vector3(-8, 0, 0),
		"UpperArm.L": Vector3(2, 0, 6), "LowerArm.L": Vector3(-12, 0, 0),
		"UpperArm.R": Vector3(-2, 0, -6), "LowerArm.R": Vector3(-16, 0, 0),
		"hips_y": 0.01,
	}
	return [[0.0, contact], [0.25, passing], [0.5, _mirror(contact)], [0.75, _mirror(passing)], [1.0, contact]]


func _run() -> Array:
	var contact := {
		"Spine": Vector3(11, 0, 0), "Chest": Vector3(3, -8, 0), "Hips": Vector3(0, 8, 0), "Head": Vector3(-8, 0, 0),
		"UpperLeg.L": Vector3(-38, 0, 0), "LowerLeg.L": Vector3(18, 0, 0), "Foot.L": Vector3(-6, 0, 0),
		"UpperLeg.R": Vector3(30, 0, 0), "LowerLeg.R": Vector3(65, 0, 0), "Foot.R": Vector3(22, 0, 0),
		"UpperArm.L": Vector3(40, 0, 10), "LowerArm.L": Vector3(-65, 0, 0),
		"UpperArm.R": Vector3(-45, 0, -10), "LowerArm.R": Vector3(-85, 0, 0),
		"hips_y": -0.06,
	}
	var flight := {
		"Spine": Vector3(11, 0, 0), "Head": Vector3(-8, 0, 0),
		"UpperLeg.L": Vector3(12, 0, 0), "LowerLeg.L": Vector3(25, 0, 0), "Foot.L": Vector3(10, 0, 0),
		"UpperLeg.R": Vector3(-45, 0, 0), "LowerLeg.R": Vector3(105, 0, 0), "Foot.R": Vector3(5, 0, 0),
		"UpperArm.L": Vector3(-5, 0, 10), "LowerArm.L": Vector3(-80, 0, 0),
		"UpperArm.R": Vector3(5, 0, -10), "LowerArm.R": Vector3(-80, 0, 0),
		"hips_y": 0.04,
	}
	return [[0.0, contact], [0.18, flight], [0.36, _mirror(contact)], [0.54, _mirror(flight)], [0.72, contact]]


func _jump() -> Array:
	var push := {
		"Spine": Vector3(-4, 0, 0), "Head": Vector3(-6, 0, 0),
		"UpperLeg.L": Vector3(-12, 0, 2), "LowerLeg.L": Vector3(6, 0, 0), "Foot.L": Vector3(25, 0, 0),
		"UpperLeg.R": Vector3(8, 0, -2), "LowerLeg.R": Vector3(12, 0, 0), "Foot.R": Vector3(30, 0, 0),
		"UpperArm.L": Vector3(-85, 0, 12), "LowerArm.L": Vector3(-25, 0, 0),
		"UpperArm.R": Vector3(-85, 0, -12), "LowerArm.R": Vector3(-25, 0, 0),
	}
	var tuck := {
		"Spine": Vector3(8, 0, 0),
		"UpperLeg.L": Vector3(-55, 0, 4), "LowerLeg.L": Vector3(80, 0, 0), "Foot.L": Vector3(-10, 0, 0),
		"UpperLeg.R": Vector3(-22, 0, -4), "LowerLeg.R": Vector3(50, 0, 0), "Foot.R": Vector3(5, 0, 0),
		"UpperArm.L": Vector3(-55, 0, 25), "LowerArm.L": Vector3(-35, 0, 0),
		"UpperArm.R": Vector3(-45, 0, -25), "LowerArm.R": Vector3(-35, 0, 0),
	}
	return [[0.0, push], [0.4, tuck]]


func _fall() -> Array:
	var a := {
		"Spine": Vector3(-3, 0, 0), "Head": Vector3(6, 0, 0),
		"UpperLeg.L": Vector3(-30, 0, 4), "LowerLeg.L": Vector3(42, 0, 0), "Foot.L": Vector3(-6, 0, 0),
		"UpperLeg.R": Vector3(-8, 0, -4), "LowerLeg.R": Vector3(30, 0, 0), "Foot.R": Vector3(5, 0, 0),
		"UpperArm.L": Vector3(-25, 0, 65), "LowerArm.L": Vector3(-25, 0, 0),
		"UpperArm.R": Vector3(-20, 0, -70), "LowerArm.R": Vector3(-20, 0, 0),
	}
	var b := _merge(a, {
		"UpperLeg.L": Vector3(-20, 0, 4), "LowerLeg.L": Vector3(32, 0, 0),
		"UpperLeg.R": Vector3(-24, 0, -4), "LowerLeg.R": Vector3(45, 0, 0),
		"UpperArm.L": Vector3(-30, 0, 78), "UpperArm.R": Vector3(-25, 0, -74),
	})
	return [[0.0, a], [0.4, b], [0.8, a]]


func _crouch(depth: float) -> Dictionary:
	var thigh := -45.0 * depth
	var knee := 85.0 * depth
	return {
		"Spine": Vector3(22 * depth, 0, 0), "Head": Vector3(-12 * depth, 0, 0),
		"UpperLeg.L": Vector3(thigh, 0, 6), "LowerLeg.L": Vector3(knee, 0, 0), "Foot.L": Vector3(-(thigh + knee), 0, 0),
		"UpperLeg.R": Vector3(thigh, 0, -6), "LowerLeg.R": Vector3(knee, 0, 0), "Foot.R": Vector3(-(thigh + knee), 0, 0),
		"UpperArm.L": Vector3(-25 * depth, 0, 18), "LowerArm.L": Vector3(-30, 0, 0),
		"UpperArm.R": Vector3(-25 * depth, 0, -18), "LowerArm.R": Vector3(-30, 0, 0),
		"hips_y": -0.27 * depth,
	}


func _land() -> Array:
	return [[0.0, _crouch(0.85)], [0.12, _crouch(1.0)], [0.4, _stand()]]


func _vault() -> Array:
	var approach := _merge(_run()[0][1], {
		"Spine": Vector3(18, 0, 0),
		"UpperArm.R": Vector3(-65, 0, -8), "LowerArm.R": Vector3(-10, 0, 0),
	})
	# Оң қолды кедергіге тіреп, аяқтарды сол жаққа бүгеді.
	# Right hand plants on the obstacle, legs tuck and swing to the left.
	var plant := {
		"Spine": Vector3(32, 0, 0), "Chest": Vector3(5, 0, 8), "Head": Vector3(-20, 0, 0),
		"UpperArm.R": Vector3(-35, 0, -5), "LowerArm.R": Vector3(-5, 0, 0),
		"UpperArm.L": Vector3(-40, 0, 55), "LowerArm.L": Vector3(-30, 0, 0),
		"UpperLeg.L": Vector3(-72, 0, 22), "LowerLeg.L": Vector3(95, 0, 0), "Foot.L": Vector3(-15, 0, 0),
		"UpperLeg.R": Vector3(-60, 0, 28), "LowerLeg.R": Vector3(105, 0, 0), "Foot.R": Vector3(-15, 0, 0),
		"hips_y": 0.05,
	}
	var over := {
		"Spine": Vector3(22, 0, 0), "Chest": Vector3(0, 0, 10), "Hips": Vector3(0, -15, 12), "Head": Vector3(-14, 0, 0),
		"UpperArm.R": Vector3(10, 0, -18), "LowerArm.R": Vector3(-5, 0, 0),
		"UpperArm.L": Vector3(-50, 0, 60), "LowerArm.L": Vector3(-25, 0, 0),
		"UpperLeg.L": Vector3(-80, 0, 35), "LowerLeg.L": Vector3(65, 0, 0), "Foot.L": Vector3(-5, 0, 0),
		"UpperLeg.R": Vector3(-72, 0, 38), "LowerLeg.R": Vector3(75, 0, 0), "Foot.R": Vector3(-5, 0, 0),
		"hips_y": 0.08,
	}
	var reach := {
		"Spine": Vector3(8, 0, 0), "Head": Vector3(-4, 0, 0),
		"UpperArm.R": Vector3(-25, 0, -25), "LowerArm.R": Vector3(-30, 0, 0),
		"UpperArm.L": Vector3(-30, 0, 35), "LowerArm.L": Vector3(-30, 0, 0),
		"UpperLeg.L": Vector3(-30, 0, 6), "LowerLeg.L": Vector3(20, 0, 0), "Foot.L": Vector3(15, 0, 0),
		"UpperLeg.R": Vector3(-5, 0, -4), "LowerLeg.R": Vector3(40, 0, 0), "Foot.R": Vector3(10, 0, 0),
		"hips_y": 0.0,
	}
	return [[0.0, approach], [0.22, plant], [0.45, over], [0.7, reach], [0.9, _run()[0][1]]]


func _mantle() -> Array:
	var reach_up := {
		"Spine": Vector3(-6, 0, 0), "Head": Vector3(-15, 0, 0),
		"UpperArm.L": Vector3(-160, 0, 8), "LowerArm.L": Vector3(-10, 0, 0),
		"UpperArm.R": Vector3(-160, 0, -8), "LowerArm.R": Vector3(-10, 0, 0),
		"UpperLeg.L": Vector3(-10, 0, 3), "LowerLeg.L": Vector3(10, 0, 0), "Foot.L": Vector3(20, 0, 0),
		"UpperLeg.R": Vector3(5, 0, -3), "LowerLeg.R": Vector3(10, 0, 0), "Foot.R": Vector3(25, 0, 0),
	}
	var pull := {
		"Spine": Vector3(12, 0, 0), "Head": Vector3(-20, 0, 0),
		"UpperArm.L": Vector3(-150, 0, 15), "LowerArm.L": Vector3(-65, 0, 0),
		"UpperArm.R": Vector3(-150, 0, -15), "LowerArm.R": Vector3(-65, 0, 0),
		"UpperLeg.L": Vector3(-45, 0, 3), "LowerLeg.L": Vector3(75, 0, 0), "Foot.L": Vector3(-10, 0, 0),
		"UpperLeg.R": Vector3(8, 0, -3), "LowerLeg.R": Vector3(25, 0, 0), "Foot.R": Vector3(20, 0, 0),
	}
	var push := {
		"Spine": Vector3(42, 0, 0), "Chest": Vector3(10, 0, 0), "Head": Vector3(-30, 0, 0),
		"UpperArm.L": Vector3(-35, 0, 20), "LowerArm.L": Vector3(-95, 0, 0),
		"UpperArm.R": Vector3(-35, 0, -20), "LowerArm.R": Vector3(-95, 0, 0),
		"UpperLeg.L": Vector3(-95, 0, 5), "LowerLeg.L": Vector3(115, 0, 0), "Foot.L": Vector3(-10, 0, 0),
		"UpperLeg.R": Vector3(15, 0, -3), "LowerLeg.R": Vector3(45, 0, 0), "Foot.R": Vector3(10, 0, 0),
		"hips_y": -0.1,
	}
	var step_up := {
		"Spine": Vector3(25, 0, 0), "Head": Vector3(-15, 0, 0),
		"UpperArm.L": Vector3(-15, 0, 15), "LowerArm.L": Vector3(-40, 0, 0),
		"UpperArm.R": Vector3(-10, 0, -15), "LowerArm.R": Vector3(-40, 0, 0),
		"UpperLeg.L": Vector3(-55, 0, 4), "LowerLeg.L": Vector3(75, 0, 0), "Foot.L": Vector3(-20, 0, 0),
		"UpperLeg.R": Vector3(-25, 0, -4), "LowerLeg.R": Vector3(80, 0, 0), "Foot.R": Vector3(-10, 0, 0),
		"hips_y": -0.15,
	}
	return [[0.0, reach_up], [0.33, pull], [0.62, push], [0.85, step_up], [1.1, _stand()]]


# ---------------------------------------------------------------- get-up (ragdoll)
# Жатқан қалыптан тұру. Аяқтар екі буынды IK арқылы есептеледі, сонда табан еденде тұрады.
# Get-up clips. Legs are solved with a tiny 2-bone IK so the feet stay planted.
# Бұрыш: X оң = артқа (тізе бүгу), теріс = алға. Angle convention as above.

const THIGH := 0.42
const SHIN := 0.42


## hips: жамбас биіктігі мен Z орны (метр), pitch: жамбастың X бұрышы (градус),
## ankle_l / ankle_r: Vector2(y, z) тобық орны. Returns a pose Dictionary.
func _legs_pose(base: Dictionary, hips_y: float, hips_z: float, pitch: float, ankle_l: Vector2, ankle_r: Vector2) -> Dictionary:
	var p := base.duplicate()
	p["Hips"] = Vector3(pitch, 0, 0)
	p["hips_y"] = hips_y - 0.95
	p["hips_z"] = hips_z
	var pr := deg_to_rad(pitch)
	# Жамбас буыны жамбас сүйегінен 5 см төмен. Hip joint is 5 cm below the hips bone.
	var hip := Vector2(hips_y - 0.05 * cos(pr), hips_z - 0.05 * sin(pr))
	var side := {"L": ankle_l, "R": ankle_r}
	for s in side:
		var ang := _leg_ik(hip, side[s], pitch)
		var zs := 3.0 if s == "L" else -3.0
		p["UpperLeg." + s] = Vector3(ang.x, 0, zs)
		p["LowerLeg." + s] = Vector3(ang.y, 0, 0)
		p["Foot." + s] = Vector3(ang.z, 0, 0)
	return p


## Екі буынды IK (YZ жазықтығы). Returns Vector3(thigh local, knee, foot local) in degrees.
func _leg_ik(hip: Vector2, ankle: Vector2, pitch: float) -> Vector3:
	var d_vec := ankle - hip
	var d := clampf(d_vec.length(), 0.05, THIGH + SHIN - 0.001)
	# Бағыт бұрышы: (0, -cos, -sin) = бағыт. World angle of hip->ankle.
	# d_vec.x = y (биіктік), d_vec.y = z. Vector2 holds (y, z).
	var phi := atan2(-d_vec.y, -d_vec.x)
	var alpha := acos(clampf((THIGH * THIGH + d * d - SHIN * SHIN) / (2.0 * THIGH * d), -1.0, 1.0))
	var knee := PI - acos(clampf((THIGH * THIGH + SHIN * SHIN - d * d) / (2.0 * THIGH * SHIN), -1.0, 1.0))
	var thigh_world := phi - alpha
	var shin_world := thigh_world + knee
	return Vector3(rad_to_deg(thigh_world) - pitch, rad_to_deg(knee), -rad_to_deg(shin_world))


func _getup_back() -> Array:
	# Шалқасынан жатыр, бас артта (-Z), аяқ алда (+Z). Lying on the back, feet toward +Z.
	var z0 := -0.55
	var lying := {
		"Hips": Vector3(-90, 0, 0), "Head": Vector3(5, 0, 0),
		"UpperArm.L": Vector3(0, 0, 18), "UpperArm.R": Vector3(0, 0, -18),
		"LowerArm.L": Vector3(-8, 0, 0), "LowerArm.R": Vector3(-8, 0, 0),
		"UpperLeg.L": Vector3(0, 0, 4), "UpperLeg.R": Vector3(0, 0, -4),
		"hips_y": 0.12 - 0.95, "hips_z": z0,
	}
	# Отырады, қолдар артта тіреу. Sits up, hands behind for support.
	var sit := _legs_pose({
		"Spine": Vector3(18, 0, 0), "Chest": Vector3(10, 0, 0), "Head": Vector3(-8, 0, 0),
		"UpperArm.L": Vector3(40, 0, 20), "UpperArm.R": Vector3(40, 0, -20),
		"LowerArm.L": Vector3(-5, 0, 0), "LowerArm.R": Vector3(-5, 0, 0),
	}, 0.12, z0, -22, Vector2(0.06, z0 + 0.84), Vector2(0.06, z0 + 0.8))
	# Тізелерді бүгіп, аяқты жақындатады. Knees up, feet pulled in.
	var tuck := _legs_pose({
		"Spine": Vector3(25, 0, 0), "Chest": Vector3(12, 0, 0), "Head": Vector3(-15, 0, 0),
		"UpperArm.L": Vector3(-55, 0, 18), "UpperArm.R": Vector3(-55, 0, -18),
		"LowerArm.L": Vector3(-25, 0, 0), "LowerArm.R": Vector3(-25, 0, 0),
	}, 0.13, z0, 8, Vector2(0.06, z0 + 0.55), Vector2(0.06, z0 + 0.5))
	# Салмақ аяқ үстіне ауып, отырып-тұру. Weight over the feet, deep squat.
	var squat := _legs_pose({
		"Spine": Vector3(25, 0, 0), "Chest": Vector3(10, 0, 0), "Head": Vector3(-25, 0, 0),
		"UpperArm.L": Vector3(-50, 0, 15), "UpperArm.R": Vector3(-50, 0, -15),
		"LowerArm.L": Vector3(-30, 0, 0), "LowerArm.R": Vector3(-30, 0, 0),
	}, 0.47, z0 + 0.42, 32, Vector2(0.06, z0 + 0.55), Vector2(0.06, z0 + 0.52))
	var rise := _legs_pose({
		"Spine": Vector3(10, 0, 0), "Head": Vector3(-8, 0, 0),
		"UpperArm.L": Vector3(-15, 0, 10), "UpperArm.R": Vector3(-15, 0, -10),
		"LowerArm.L": Vector3(-20, 0, 0), "LowerArm.R": Vector3(-20, 0, 0),
	}, 0.78, -0.02, 10, Vector2(0.06, 0.0), Vector2(0.06, -0.03))
	var stand := _stand()
	stand["hips_z"] = 0.0
	return [[0.0, lying], [0.35, sit], [0.75, tuck], [1.15, squat], [1.4, rise], [1.65, stand]]


func _getup_front() -> Array:
	# Етпетінен жатыр, бас алда (+Z). Lying face down, head toward +Z.
	var z0 := 0.17
	var lying := {
		"Hips": Vector3(90, 0, 0), "Head": Vector3(-10, 25, 0),
		"UpperArm.L": Vector3(0, 0, 72), "UpperArm.R": Vector3(0, 0, -72),
		"LowerArm.L": Vector3(-5, 0, 0), "LowerArm.R": Vector3(-5, 0, 0),
		"UpperLeg.L": Vector3(0, 0, 4), "UpperLeg.R": Vector3(0, 0, -4),
		"hips_y": 0.12 - 0.95, "hips_z": z0,
	}
	# Қолмен итеріп, кеудесін көтереді. Push-up: chest rises on the hands.
	var push := _legs_pose({
		"Spine": Vector3(-18, 0, 0), "Chest": Vector3(-10, 0, 0), "Head": Vector3(-25, 0, 0),
		"UpperArm.L": Vector3(-55, 0, 22), "UpperArm.R": Vector3(-55, 0, -22),
		"LowerArm.L": Vector3(-55, 0, 0), "LowerArm.R": Vector3(-55, 0, 0),
	}, 0.2, 0.08, 84, Vector2(0.1, -0.74), Vector2(0.1, -0.74))
	# Қол мен тізеге тұрады. Pushes up onto hands and knees.
	var crawl := _legs_pose({
		"Spine": Vector3(-5, 0, 0), "Head": Vector3(-35, 0, 0),
		"UpperArm.L": Vector3(-88, 0, 8), "UpperArm.R": Vector3(-88, 0, -8),
		"LowerArm.L": Vector3(-5, 0, 0), "LowerArm.R": Vector3(-5, 0, 0),
	}, 0.5, -0.12, 88, Vector2(0.1, -0.62), Vector2(0.1, -0.6))
	# Тізерлеп отырады. Kneels upright.
	var kneel := _legs_pose({
		"Spine": Vector3(15, 0, 0), "Head": Vector3(-10, 0, 0),
		"UpperArm.L": Vector3(-25, 0, 12), "UpperArm.R": Vector3(-25, 0, -12),
		"LowerArm.L": Vector3(-30, 0, 0), "LowerArm.R": Vector3(-30, 0, 0),
	}, 0.55, -0.22, 15, Vector2(0.1, -0.66), Vector2(0.1, -0.64))
	# Оң аяқты көтеріп, алға әкеледі. Right foot swings forward.
	var step := _legs_pose({
		"Spine": Vector3(16, 0, 0), "Head": Vector3(-12, 0, 0),
		"UpperArm.L": Vector3(-28, 0, 12), "UpperArm.R": Vector3(-5, 0, -12),
		"LowerArm.L": Vector3(-32, 0, 0), "LowerArm.R": Vector3(-28, 0, 0),
	}, 0.57, -0.18, 18, Vector2(0.11, -0.64), Vector2(0.2, -0.28))
	# Оң аяқты алға қойып, көтеріледі. Right foot forward, lunge up.
	var lunge := _legs_pose({
		"Spine": Vector3(18, 0, 0), "Head": Vector3(-12, 0, 0),
		"UpperArm.L": Vector3(-30, 0, 12), "UpperArm.R": Vector3(10, 0, -12),
		"LowerArm.L": Vector3(-35, 0, 0), "LowerArm.R": Vector3(-25, 0, 0),
	}, 0.6, -0.12, 20, Vector2(0.12, -0.6), Vector2(0.06, 0.08))
	var rise := _legs_pose({
		"Spine": Vector3(8, 0, 0),
		"UpperArm.L": Vector3(-10, 0, 10), "UpperArm.R": Vector3(-5, 0, -10),
		"LowerArm.L": Vector3(-20, 0, 0), "LowerArm.R": Vector3(-20, 0, 0),
	}, 0.84, -0.03, 6, Vector2(0.06, -0.12), Vector2(0.06, 0.04))
	var stand := _stand()
	stand["hips_z"] = 0.0
	return [[0.0, lying], [0.2, push], [0.42, crawl], [0.8, kneel], [1.0, step], [1.2, lunge], [1.45, rise], [1.7, stand]]
