extends SceneTree
## Saves screenshots of the example (needs a real renderer, not --headless).
## Run: godot --path . --rendering-method gl_compatibility -s res://tools/screenshot.gd

func _initialize() -> void:
	_go.call_deferred()


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_jpg("res://screenshots/%s.jpg" % name, 0.85)
	print("saved ", name, " ", img.get_size())


func _go() -> void:
	root.size = Vector2i(1280, 720)
	change_scene_to_file("res://example/main.tscn")
	for _i in 40:
		await process_frame
	var main := current_scene
	await shot("1_before")
	main.blast_index = 1
	main.explode_at(Vector3(-1.2, 1.0, -1.5))
	for _i in 8:
		await physics_frame
	await shot("2_wall_blast")
	# One gun shot at a barrel starts a chain reaction.
	var barrel = main.get_node("Barrel1")
	main.shoot({"collider": barrel.get_node("Body"), "position": barrel.global_position + Vector3(0, 0.3, 0.4)}, Vector3.FORWARD)
	for _i in 20:
		await physics_frame
	await shot("3_chain_reaction")
	for _i in 120:
		await physics_frame
	await shot("4_after")
	quit()
