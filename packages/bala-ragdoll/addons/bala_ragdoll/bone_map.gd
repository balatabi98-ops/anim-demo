@tool
class_name BalaRagdollBoneMap
extends RefCounted
## Finds the humanoid bones of a [Skeleton3D] by name and hierarchy.
##
## Works with Godot's SkeletonProfileHumanoid names (Hips, LeftUpperArm ...),
## Mixamo (mixamorig_LeftForeArm ...), Unreal (upperarm_l, calf_r ...),
## Blender Rigify / Auto-Rig (upper_arm.L, shin.R ...), 3ds Max Biped
## (Bip01 L Thigh ...) and most hand-made rigs. Anything it cannot guess can
## be given explicitly with [code]overrides[/code] (role -> bone name).

## All roles a map can contain. "spine" holds an Array of bones from the hips
## up to the neck; every other role holds a single bone index (or -1).
const ROLES := [
	"hips", "spine", "neck", "head",
	"l_shoulder", "l_upper_arm", "l_lower_arm", "l_hand",
	"r_shoulder", "r_upper_arm", "r_lower_arm", "r_hand",
	"l_upper_leg", "l_lower_leg", "l_foot", "l_toes",
	"r_upper_leg", "r_lower_leg", "r_foot", "r_toes",
]

const _SKIP_WORDS := ["end", "nub", "twist", "roll", "finger", "thumb", "index", "middle",
		"ring", "pinky", "little", "eye", "jaw", "tongue", "ik", "pole", "target", "tip",
		"top", "helper", "ctrl", "control", "mch", "weapon", "prop", "breast", "hair", "ear",
		"cheek", "brow", "lip", "teeth", "tail", "wing", "cape", "skirt", "bag", "holster"]
const _PREFIXES := ["mixamorig", "def", "org", "bip001", "bip01", "bip", "armature",
		"cc base", "cc_base", "valvebiped", "bone", "b", "j", "jnt", "sk"]


## Returns a Dictionary role -> bone index (spine -> Array[int]). Missing roles are -1.
static func detect(skeleton: Skeleton3D, overrides: Dictionary = {}) -> Dictionary:
	var map := {}
	for role in ROLES:
		map[role] = [] if role == "spine" else -1
	var count := skeleton.get_bone_count()
	if count == 0:
		return map

	# 1. Name based guess. When several bones fit, keep the one closest to the root.
	var depth := PackedInt32Array()
	depth.resize(count)
	for i in count:
		var d := 0
		var p := skeleton.get_bone_parent(i)
		while p != -1:
			d += 1
			p = skeleton.get_bone_parent(p)
		depth[i] = d
	var spine_candidates: Array[int] = []
	for i in count:
		var info := _classify(skeleton.get_bone_name(i))
		var role: String = info.role
		if role == "":
			continue
		if role == "spine":
			spine_candidates.append(i)
			continue
		if info.side != "":
			role = info.side + "_" + role
		if not map.has(role):
			continue
		if map[role] == -1 or depth[i] < depth[map[role]]:
			map[role] = i

	# 2. Explicit overrides always win.
	for role in overrides:
		if not map.has(role):
			push_warning("BalaRagdollBoneMap: unknown role '%s' in overrides" % role)
			continue
		if role == "spine":
			var arr: Array[int] = []
			for n in overrides[role]:
				var idx := skeleton.find_bone(String(n))
				if idx != -1:
					arr.append(idx)
			map["spine"] = arr
			continue
		var idx := skeleton.find_bone(String(overrides[role]))
		if idx == -1:
			push_warning("BalaRagdollBoneMap: override bone '%s' for '%s' not found" % [overrides[role], role])
		else:
			map[role] = idx

	# 3. Hierarchy based fixes.
	if map["hips"] == -1:
		map["hips"] = _guess_hips(skeleton, map)
	# Upper leg guessed from the hips' children if the names did not tell us.
	for s in ["l", "r"]:
		for chain in [["upper_leg", "lower_leg", "foot", "toes"], ["upper_arm", "lower_arm", "hand"]]:
			# Fill a missing link from its neighbour (e.g. Mixamo "LeftLeg" is the lower leg).
			for k in range(1, chain.size()):
				var a: String = s + "_" + chain[k - 1]
				var b: String = s + "_" + chain[k]
				if map[a] != -1 and map[b] == -1:
					var kids := skeleton.get_bone_children(map[a])
					var best := -1
					for c in kids:
						if _classify(skeleton.get_bone_name(c)).role in ["", chain[k]] and not _is_skipped(skeleton.get_bone_name(c)):
							best = c
							break
					map[b] = best

	if (map["spine"] as Array).is_empty() and override_has_not(overrides, "spine"):
		map["spine"] = _spine_chain(skeleton, map)
	else:
		var arr: Array = map["spine"]
		arr.sort_custom(func(a, b): return depth[a] < depth[b])
		map["spine"] = _spine_chain(skeleton, map) if arr.is_empty() else _filter_spine(skeleton, map, arr)
	if map["head"] == -1 and map["neck"] != -1:
		var kids := skeleton.get_bone_children(map["neck"])
		if not kids.is_empty():
			map["head"] = kids[0]
	return map


static func override_has_not(overrides: Dictionary, role: String) -> bool:
	return not overrides.has(role)


## True when the map has everything the builder needs for a humanoid ragdoll.
static func is_humanoid(map: Dictionary) -> bool:
	if map["hips"] == -1 or map["head"] == -1:
		return false
	for r in ["l_upper_leg", "l_lower_leg", "r_upper_leg", "r_lower_leg", "l_upper_arm", "r_upper_arm"]:
		if map[r] == -1:
			return false
	return true


## Human readable list of what was found, useful for debugging a rig.
static func describe(skeleton: Skeleton3D, map: Dictionary) -> String:
	var lines := PackedStringArray()
	for role in ROLES:
		var v = map.get(role, -1)
		if role == "spine":
			var names := PackedStringArray()
			for i in v:
				names.append(skeleton.get_bone_name(i))
			lines.append("%s: %s" % [role, ", ".join(names) if not names.is_empty() else "-"])
		else:
			lines.append("%s: %s" % [role, skeleton.get_bone_name(v) if v != -1 else "-"])
	return "\n".join(lines)


# ------------------------------------------------------------------ internals

static func _words(bone_name: String) -> PackedStringArray:
	var s := bone_name
	var colon := s.rfind(":")
	if colon != -1:
		s = s.substr(colon + 1)
	# Split camelCase ("LeftUpLeg" -> "Left Up Leg") and digits.
	var out := ""
	for i in s.length():
		var ch := s[i]
		if i > 0:
			var prev := s[i - 1]
			var is_upper := ch != ch.to_lower()
			var prev_lower := prev == prev.to_lower() and prev != prev.to_upper()
			if is_upper and prev_lower:
				out += " "
		out += ch
	out = out.to_lower()
	for sep in [".", "_", "-", "|", "/", "\t"]:
		out = out.replace(sep, " ")
	var words := PackedStringArray()
	for w in out.split(" ", false):
		words.append(w)
	# Drop well known prefixes at the front ("DEF-", "Bip01", "mixamorig" ...).
	while words.size() > 1 and words[0] in _PREFIXES:
		words.remove_at(0)
	return words


static func _is_skipped(bone_name: String) -> bool:
	for w in _words(bone_name):
		if w in _SKIP_WORDS:
			return true
		# Rigify tweak/end bones like "spine.004_end"
		if w.ends_with("end") and w.length() > 3 and w != "lend":
			return true
	return false


## Returns {role, side} for a bone name. role is "" when nothing matched.
static func _classify(bone_name: String) -> Dictionary:
	var res := {"role": "", "side": ""}
	if _is_skipped(bone_name):
		return res
	var words := _words(bone_name)
	var side := ""
	var rest := PackedStringArray()
	for w in words:
		if w in ["l", "left", "lft", "lt"]:
			side = "l"
		elif w in ["r", "right", "rgt", "rt"]:
			side = "r"
		elif w in ["c", "center", "centre", "mid"]:
			pass  # VRM style "J_Bip_C_Hips"
		elif w.begins_with("left") and w.length() > 4:
			side = "l"
			rest.append(w.substr(4))
		elif w.begins_with("right") and w.length() > 5:
			side = "r"
			rest.append(w.substr(5))
		else:
			rest.append(w)
	# Trailing digits like "spine1", "spine 01" are fine; strip them for matching.
	var joined := ""
	for w in rest:
		joined += w
	var core := joined
	while core.length() > 0 and core[core.length() - 1] in "0123456789":
		core = core.substr(0, core.length() - 1)
	res.side = side

	if side != "":
		if core in ["upleg", "upperleg", "thigh", "hip", "femur", "leg upper", "legupper", "uleg"]:
			res.role = "upper_leg"
		elif core in ["leg", "lowerleg", "calf", "shin", "knee", "loleg", "lowleg", "tibia", "leglower", "lleg", "crus"]:
			res.role = "lower_leg"
		elif core in ["foot", "ankle"]:
			res.role = "foot"
		elif core in ["toe", "toes", "toebase", "ball", "football", "toes base"]:
			res.role = "toes"
		elif core in ["shoulder", "clavicle", "collar", "collarbone", "clav"]:
			res.role = "shoulder"
		elif core in ["arm", "upperarm", "uparm", "humerus", "armupper", "uarm"]:
			res.role = "upper_arm"
		elif core in ["forearm", "lowerarm", "elbow", "loarm", "lowarm", "armlower", "larm", "radius", "ulna"]:
			res.role = "lower_arm"
		elif core in ["hand", "wrist", "palm"]:
			res.role = "hand"
		return res

	if core in ["hips", "hip", "pelvis"]:
		res.role = "hips"
	elif core in ["neck"]:
		res.role = "neck"
	elif core in ["head"]:
		res.role = "head"
	elif core in ["spine", "chest", "upperchest", "torso", "abdomen", "belly", "waist", "thorax", "spinelower", "spineupper", "lowerspine", "upperspine", "midspine"]:
		res.role = "spine"
	return res


static func _guess_hips(skeleton: Skeleton3D, map: Dictionary) -> int:
	# Common ancestor of both upper legs.
	var l: int = map["l_upper_leg"]
	var r: int = map["r_upper_leg"]
	if l != -1 and r != -1:
		var anc := {}
		var p := skeleton.get_bone_parent(l)
		while p != -1:
			anc[p] = true
			p = skeleton.get_bone_parent(p)
		p = skeleton.get_bone_parent(r)
		while p != -1:
			if anc.has(p):
				return p
			p = skeleton.get_bone_parent(p)
	# Otherwise the first root bone that has children.
	for b in skeleton.get_parentless_bones():
		if not skeleton.get_bone_children(b).is_empty():
			return b
	return -1


## Bones on the path hips -> neck (or head / upper arms' common parent), excluding both ends.
static func _spine_chain(skeleton: Skeleton3D, map: Dictionary) -> Array[int]:
	var hips: int = map["hips"]
	var top: int = map["neck"]
	if top == -1:
		top = map["head"]
	if top == -1 and map["l_shoulder"] != -1:
		top = map["l_shoulder"]
	if top == -1 and map["l_upper_arm"] != -1:
		top = map["l_upper_arm"]
	var chain: Array[int] = []
	if hips == -1 or top == -1:
		return chain
	var p := skeleton.get_bone_parent(top)
	while p != -1 and p != hips:
		chain.push_front(p)
		p = skeleton.get_bone_parent(p)
	if p != hips:
		return [] as Array[int]
	return chain


static func _filter_spine(skeleton: Skeleton3D, map: Dictionary, named: Array) -> Array[int]:
	# Keep named spine bones that really are between hips and neck; fall back to the path.
	var path := _spine_chain(skeleton, map)
	if path.is_empty():
		var out: Array[int] = []
		for i in named:
			out.append(i)
		return out
	return path
