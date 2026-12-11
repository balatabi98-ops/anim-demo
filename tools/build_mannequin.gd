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

const OUT_DIR := "res://characters/mannequin/"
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
		a.position_track_insert_key(pt, k[0], Vector3(0, 0.95 + y, 0))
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
