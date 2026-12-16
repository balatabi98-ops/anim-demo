extends Node
## Saves a PNG of every demo tab (needs a real renderer, not --headless):
##   godot --rendering-driver opengl3 res://tests/screenshots.tscn -- <output_dir>

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else OS.get_user_data_dir()
	var demo: Control = load("res://addons/kazakh_fonts/demo/demo.tscn").instantiate()
	add_child(demo)
	var tabs: TabContainer = demo.find_child("Tabs", true, false)
	for i in tabs.get_tab_count():
		tabs.current_tab = i
		for f in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var path := out_dir.path_join("demo_tab_%d.png" % i)
		img.save_png(path)
		print("saved ", path)
	get_tree().quit()
