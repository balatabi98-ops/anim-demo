@tool
extends EditorPlugin
## Editor-side check, run by tests/run_editor_check.sh on a throw-away copy of the
## project: opens the example character, presses "Build ragdoll" through the
## inspector plugin, undoes, redoes, saves, and checks the saved file.

var _fails := 0


func _enter_tree() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS" if ok else "FAIL") + " [editor] " + what)
	if not ok:
		_fails += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	await _frames(10)
	EditorInterface.open_scene_from_path("res://examples/character.tscn")
	var root: Node
	for i in 300:
		await _frames(1)
		root = EditorInterface.get_edited_scene_root()
		if root and root.scene_file_path == "res://examples/character.tscn":
			break
	_check(root != null and root.scene_file_path == "res://examples/character.tscn", "example character opens in the editor")
	if not root or not root.has_node("BalaRagdoll"):
		print("EDITOR CHECK DONE, could not open the scene")
		get_tree().quit(1)
		return
	var node: BalaRagdoll = root.get_node("BalaRagdoll")
	var insp = load("res://addons/bala_ragdoll/editor/inspector_plugin.gd").new()
	insp.undo_redo = get_undo_redo()
	_check(insp._can_handle(node), "inspector plugin handles BalaRagdoll")
	_check(insp._describe(node).contains("humanoid") and insp._describe(node).contains("Physical bones: 0"), "inspector info: " + insp._describe(node).replace("\n", " | "))
	node.build_at_runtime_if_missing = false
	_check(node._get_configuration_warnings().size() > 0, "warns while no ragdoll is built (and runtime build is off)")
	node.build_at_runtime_if_missing = true
	insp._on_build(node)
	await _frames(2)
	var sk: Skeleton3D = node.skeleton
	var sim := BalaRagdoll.find_simulator(sk)
	_check(sim != null and BalaRagdollBuilder.get_physical_bones(sim).size() == 11, "Build ragdoll creates 11 physical bones")
	_check(sim != null and sim.owner == root, "built nodes belong to the edited scene")
	_check(root.is_editable_instance(sk.owner), "the model instance was made editable so the bones are saved")
	_check(node._get_configuration_warnings().is_empty(), "no warnings after building")
	var ur := get_undo_redo().get_history_undo_redo(get_undo_redo().get_object_history_id(node))
	ur.undo()
	await _frames(2)
	_check(BalaRagdoll.find_simulator(sk) == null, "undo removes the ragdoll")
	ur.redo()
	await _frames(2)
	_check(BalaRagdoll.find_simulator(sk) != null, "redo builds it again")
	insp._on_build(node)
	await _frames(2)
	_check(sk.get_children().filter(func(c): return c is PhysicalBoneSimulator3D).size() == 1, "building twice keeps a single simulator")
	var err := EditorInterface.save_scene()
	await _frames(5)
	_check(err == OK, "editor saves the scene (error %d)" % err)
	var text := FileAccess.get_file_as_string("res://examples/character.tscn")
	_check(text.contains("PhysicalBone3D") and text.contains("editable path="), "saved scene contains the physical bones")
	insp._on_remove(node)
	await _frames(2)
	_check(BalaRagdoll.find_simulator(sk) == null, "Remove ragdoll removes it")
	print("EDITOR CHECK DONE, %d failed" % _fails)
	get_tree().quit(1 if _fails > 0 else 0)
