@tool
extends EditorPlugin
## Adds "Project > Tools > Bala Destruction: Bake selected" (with undo).

const MENU_BAKE := "Bala Destruction: Bake selected"
const MENU_CLEAR := "Bala Destruction: Clear baked pieces of selected"


func _enter_tree() -> void:
	add_tool_menu_item(MENU_BAKE, _bake_selected)
	add_tool_menu_item(MENU_CLEAR, _clear_selected)


func _exit_tree() -> void:
	remove_tool_menu_item(MENU_BAKE)
	remove_tool_menu_item(MENU_CLEAR)


func _selected_destructibles() -> Array[BalaDestructible]:
	var out: Array[BalaDestructible] = []
	for node in EditorInterface.get_selection().get_selected_nodes():
		if node is BalaDestructible:
			out.append(node)
		for d in node.find_children("*", "BalaDestructible", true, false):
			if not out.has(d):
				out.append(d)
	return out


func _bake_selected() -> void:
	var list := _selected_destructibles()
	if list.is_empty():
		push_warning("Bala Destruction: select one or more BalaDestructible nodes first.")
		return
	var ur := get_undo_redo()
	ur.create_action("Bake fracture")
	for d in list:
		var mi := d.get_mesh_instance()
		if mi == null or mi.mesh == null:
			push_warning("Bala Destruction: '%s' has no mesh." % d.name)
			continue
		var data := BalaFracture.fracture(mi.mesh, d.piece_count, d.random_seed, {"interior_uv_scale": d.interior_uv_scale})
		if data == null:
			continue
		ur.add_do_property(d, "fracture_data", data)
		ur.add_undo_property(d, "fracture_data", d.fracture_data)
		print("Bala Destruction: '%s' -> %d pieces." % [d.name, data.get_piece_count()])
	ur.commit_action()


func _clear_selected() -> void:
	var list := _selected_destructibles()
	if list.is_empty():
		return
	var ur := get_undo_redo()
	ur.create_action("Clear fracture")
	for d in list:
		ur.add_do_property(d, "fracture_data", null)
		ur.add_undo_property(d, "fracture_data", d.fracture_data)
	ur.commit_action()
