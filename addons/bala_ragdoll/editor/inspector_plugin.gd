@tool
extends EditorInspectorPlugin
## Adds "Build ragdoll" / "Remove ragdoll" buttons to the BalaRagdoll inspector.

var undo_redo: EditorUndoRedoManager


func _can_handle(object: Object) -> bool:
	return object is BalaRagdoll


func _parse_begin(object: Object) -> void:
	var node := object as BalaRagdoll
	var box := VBoxContainer.new()
	var build := Button.new()
	build.text = "Build ragdoll"
	build.tooltip_text = "Create (or re-create) the physical bones, shapes and joints from the settings below."
	build.pressed.connect(_on_build.bind(node))
	box.add_child(build)
	var remove := Button.new()
	remove.text = "Remove ragdoll"
	remove.pressed.connect(_on_remove.bind(node))
	box.add_child(remove)
	var info := Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.text = _describe(node)
	box.add_child(info)
	add_custom_control(box)


func _describe(node: BalaRagdoll) -> String:
	var sk := node.skeleton if node.skeleton else BalaRagdoll._find_skeleton(node.get_parent())
	if not sk:
		return "No Skeleton3D found yet."
	var sim := BalaRagdoll.find_simulator(sk)
	var n := BalaRagdollBuilder.get_physical_bones(sim).size() if sim else 0
	var map := BalaRagdollBoneMap.detect(sk, node.bone_overrides)
	var kind := "humanoid" if BalaRagdollBoneMap.is_humanoid(map) else "generic (not a humanoid)"
	return "Skeleton: %s (%d bones, %s)\nPhysical bones: %d" % [sk.name, sk.get_bone_count(), kind, n]


func _on_build(node: BalaRagdoll) -> void:
	var sk := node.skeleton if node.skeleton else BalaRagdoll._find_skeleton(node.get_parent())
	if not sk:
		push_error("BalaRagdoll: set 'skeleton' first")
		return
	var old := BalaRagdoll.find_simulator(sk)
	# The node as context puts the action in the scene's own undo history.
	undo_redo.create_action("Build ragdoll", UndoRedo.MERGE_DISABLE, node)
	undo_redo.add_do_method(self, "_do_build", node, old)
	undo_redo.add_undo_method(self, "_undo_build", node, old)
	if old:
		undo_redo.add_undo_reference(old)
	undo_redo.commit_action()


func _on_remove(node: BalaRagdoll) -> void:
	var sk := node.skeleton if node.skeleton else BalaRagdoll._find_skeleton(node.get_parent())
	if not sk:
		return
	var old := BalaRagdoll.find_simulator(sk)
	if not old:
		return
	undo_redo.create_action("Remove ragdoll", UndoRedo.MERGE_DISABLE, node)
	undo_redo.add_do_method(self, "_detach", sk, old)
	undo_redo.add_undo_method(self, "_attach", sk, old)
	undo_redo.add_undo_reference(old)
	undo_redo.commit_action()


func _do_build(node: BalaRagdoll, old: Node) -> void:
	var sk := node.skeleton if node.skeleton else BalaRagdoll._find_skeleton(node.get_parent())
	if old and old.get_parent():
		old.get_parent().remove_child(old)
	var cur := BalaRagdoll.find_simulator(sk)
	if cur:
		sk.remove_child(cur)
		cur.queue_free()
	node.skeleton = sk
	BalaRagdollBuilder.build(sk, node.build_settings(), EditorInterface.get_edited_scene_root())
	node.notify_property_list_changed()


func _undo_build(node: BalaRagdoll, old: Node) -> void:
	var sk := node.skeleton
	var cur := BalaRagdoll.find_simulator(sk)
	if cur:
		sk.remove_child(cur)
		cur.queue_free()
	if old:
		_attach(sk, old)


func _detach(sk: Node, sim: Node) -> void:
	if sim.get_parent():
		sim.get_parent().remove_child(sim)


func _attach(sk: Node, sim: Node) -> void:
	if not sim.get_parent():
		sk.add_child(sim)
		_set_owner_recursive(sim, EditorInterface.get_edited_scene_root())


func _set_owner_recursive(n: Node, o: Node) -> void:
	n.owner = o
	for c in n.get_children():
		_set_owner_recursive(c, o)
