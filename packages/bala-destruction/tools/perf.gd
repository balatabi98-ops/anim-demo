extends SceneTree
## Rough performance numbers for the example.
## Run: godot --headless --fixed-fps 60 --path . -s res://tools/perf.gd
func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	change_scene_to_file("res://example/main.tscn")
	for _i in 30:
		await physics_frame
	var main := current_scene
	var t := Time.get_ticks_usec()
	main.blast_index = 1
	main.explode_at(Vector3(-1.2, 1.0, -1.5))
	print("wall blast (baked, 40 pieces): %.1f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	t = Time.get_ticks_usec()
	main.get_node("Barrel1").apply_damage(100.0)
	print("barrel break (baked, 10 pieces, starts a chain): %.1f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	var times := []
	var last := Time.get_ticks_usec()
	for _i in 300:
		await physics_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		times.append(ms)
		if ms > 25.0:
			print("  slow frame %d: %.1f ms, debris %d" % [_i, ms, BalaDebris.get_active_count()])
	print("debris alive: %d" % BalaDebris.get_active_count())
	var flying: Array = times.slice(0, 90)
	var steady: Array = times.slice(150)
	flying.sort()
	steady.sort()
	print("whole frame while pieces fly: median %.2f ms, max %.2f ms" % [flying[flying.size() / 2], flying[-1]])
	print("whole frame after they settle: median %.2f ms, max %.2f ms" % [steady[steady.size() / 2], steady[-1]])
	quit()
