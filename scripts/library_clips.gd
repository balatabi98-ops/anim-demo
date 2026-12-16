class_name LibraryClips
extends RefCounted
## Кітапханадағы адам манекенінің барлық анимациясын (101) ойын кезінде жүктейді.
## library/ папкасын Godot импорттамайды (.gdignore), сондықтан GLB-ді GLTFDocument оқиды.
## Loads every clip of the human mannequin library (101) at runtime. library/ is not
## imported by Godot (.gdignore), so the GLB is read with GLTFDocument.

const GLB := "res://library/humans/ual_mannequin/BalaKod_Human_UAL.glb"
const CLIPS := "res://library/humans/ual_mannequin/clips.json"

static var _library: AnimationLibrary
static var _infos: Array[Dictionary] = []


## Анимация кітапханасы (бір рет жүктеледі). The clip library, loaded once.
static func get_library() -> AnimationLibrary:
	if _library != null:
		return _library
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(GLB, state) != OK:
		push_error("cannot read " + GLB)
		return null
	var model := doc.generate_scene(state)
	var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null:
		var src := ap.get_animation_library(&"")
		_library = AnimationLibrary.new()
		for n in src.get_animation_list():
			_library.add_animation(n, src.get_animation(n))
	model.free()
	return _library


## clips.json ішіндегі әр анимацияның сипаттамасы. Per-clip info from clips.json.
static func get_infos() -> Array[Dictionary]:
	if not _infos.is_empty():
		return _infos
	var f := FileAccess.open(CLIPS, FileAccess.READ)
	if f == null:
		return _infos
	var data: Variant = JSON.parse_string(f.get_as_text())
	if data is Dictionary:
		for c: Dictionary in data.get("clips", []):
			_infos.append(c)
	return _infos
