extends Node3D
## Bala Ragdoll demo.
##
## Mouse / touch : click or tap a character to shoot it (a flinch while it stands,
##                 a push once it is down). Hold Shift (or double tap) to knock it down.
## E             : explosion where the mouse points
## K             : knock every character down
## R             : everyone gets up
## A             : automatic get up on/off
## T             : slow motion on/off
## Arrow keys    : turn the camera
##
## Everything in this scene is built in code so the scene file stays tiny.
## Run with "-- --shots=<folder>" to play a scripted sequence and save screenshots.

const CHARACTER := preload("res://examples/character.tscn")
const SHOT_IMPULSE := 45.0
const KNOCK_IMPULSE := 120.0

var auto_get_up := true
var _characters: Array[CharacterBody3D] = []
var _camera: Camera3D
var _cam_yaw := 0.0
var _cam_pitch := -0.26
var _cam_dist := 6.2
var _cam_target := Vector3(0, 0.9, 0)
var _label: Label
var _status: Label
var _boxes: Array[RigidBody3D] = []
var _last_tap := 0


func _ready() -> void:
	_build_world()
	_spawn_characters()
	_build_ui()
	_update_camera()
	var shots := _arg("shots")
	if shots != "":
		_run_screenshot_sequence(shots)


# ------------------------------------------------------------------ world

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.36, 0.55, 0.82)
	sky_mat.sky_horizon_color = Color(0.72, 0.8, 0.9)
	sky_mat.ground_horizon_color = Color(0.6, 0.62, 0.6)
	sky_mat.ground_bottom_color = Color(0.3, 0.3, 0.28)
	sky.sky_material = sky_mat
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.35
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.ambient_light_sky_contribution = 0.6
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)

	var floor_body := StaticBody3D.new()
	floor_body.name = "Floor"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.34, 0.3)
	mat.roughness = 0.95
	mesh.material_override = mat
	floor_body.add_child(mesh)
	add_child(floor_body)

	# A few loose crates and a low wall to fall over.
	for i in 5:
		var crate := _make_box(Vector3(0.6, 0.6, 0.6), Color(0.62, 0.45, 0.25), 12.0)
		crate.position = Vector3(-4.6 + i * 0.05, 0.3 + i * 0.6, -1.5)
		crate.rotation.y = i * 0.3
		add_child(crate)
		_boxes.append(crate)
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(4, 0.7, 0.4)
	wall_shape.shape = wall_box
	wall.add_child(wall_shape)
	var wall_mesh := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = wall_box.size
	wall_mesh.mesh = wm
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.4, 0.4, 0.43)
	wall_mesh.material_override = wmat
	wall.add_child(wall_mesh)
	wall.position = Vector3(3.8, 0.35, -2.6)
	add_child(wall)

	_camera = Camera3D.new()
	_camera.fov = 55.0
	add_child(_camera)


func _make_box(size: Vector3, color: Color, mass: float) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.mass = mass
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	mi.material_override = m
	rb.add_child(mi)
	return rb


func _spawn_characters() -> void:
	var spots := [
		[Vector3(-3, 0, 0), false, 0.0], [Vector3(-1, 0, -1.2), false, 0.0], [Vector3(1, 0, 0.3), false, 0.0],
		[Vector3(3, 0, -0.8), false, 0.0], [Vector3(0, 0, -3.5), true, 0.6], [Vector3(-4, 0, -4), true, -0.5],
	]
	for s in spots:
		var ch: CharacterBody3D = CHARACTER.instantiate()
		ch.position = s[0]
		ch.rotation.y = randf_range(-0.4, 0.4)
		ch.walk = s[1]
		ch.turn_speed = s[2]
		add_child(ch)
		var r: BalaRagdoll = ch.get_node("BalaRagdoll")
		r.ragdoll_settled.connect(_on_settled.bind(r))
		_characters.append(ch)


func _on_settled(r: BalaRagdoll) -> void:
	r.set_meta("settled_for", 0.0)


# Characters that have lain still for a moment get up again (when auto get up is on).
func _physics_process(delta: float) -> void:
	for ch in _characters:
		var r: BalaRagdoll = ch.get_node("BalaRagdoll")
		if r.state != BalaRagdoll.State.SETTLED:
			continue
		var t: float = r.get_meta("settled_for", 0.0) + delta
		r.set_meta("settled_for", t)
		if auto_get_up and t >= 1.5:
			r.set_meta("settled_for", 0.0)
			r.recover()


# ------------------------------------------------------------------ UI

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(12, 8)
	_label.add_theme_color_override("font_color", Color.WHITE)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	_label.text = "Bala Ragdoll demo\nClick: shoot   Shift+click: knock down   E: explosion\nK: everyone down   R: everyone up   A: auto get up   T: slow motion   Arrows: camera"
	layer.add_child(_label)
	_status = Label.new()
	_status.position = Vector2(12, 84)
	_status.add_theme_color_override("font_color", Color(1, 0.95, 0.6))
	_status.add_theme_color_override("font_outline_color", Color.BLACK)
	_status.add_theme_constant_override("outline_size", 4)
	layer.add_child(_status)


func _process(delta: float) -> void:
	if Input.is_key_pressed(KEY_LEFT):
		_cam_yaw -= delta * 1.5
	if Input.is_key_pressed(KEY_RIGHT):
		_cam_yaw += delta * 1.5
	if Input.is_key_pressed(KEY_UP):
		_cam_pitch = clampf(_cam_pitch - delta, -1.3, -0.05)
	if Input.is_key_pressed(KEY_DOWN):
		_cam_pitch = clampf(_cam_pitch + delta, -1.3, -0.05)
	_update_camera()
	var down := 0
	for ch in _characters:
		if ch.get_node("BalaRagdoll").is_ragdoll():
			down += 1
	_status.text = "Down: %d / %d   Active ragdolls: %d   Auto get up: %s   Slow motion: %s   FPS: %d" % [
		down, _characters.size(), BalaRagdoll.active_count(), "on" if auto_get_up else "off",
		"on" if Engine.time_scale < 1.0 else "off", Engine.get_frames_per_second()]


func _update_camera() -> void:
	var dir := Basis.from_euler(Vector3(_cam_pitch, _cam_yaw, 0)) * Vector3.BACK
	_camera.position = _cam_target + dir * _cam_dist
	_camera.look_at(_cam_target)


# ------------------------------------------------------------------ input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var now := Time.get_ticks_msec()
		var double_tap := now - _last_tap < 300
		_last_tap = now
		shoot(event.position, event.shift_pressed or double_tap)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_E:
				var hit := _ray(get_viewport().get_mouse_position())
				explode_at(hit.position if hit else Vector3.ZERO)
			KEY_K:
				knock_all_down()
			KEY_R:
				everyone_up()
			KEY_A:
				auto_get_up = not auto_get_up
			KEY_T:
				Engine.time_scale = 0.3 if Engine.time_scale >= 1.0 else 1.0


func _ray(screen_pos: Vector2) -> Dictionary:
	var from := _camera.project_ray_origin(screen_pos)
	var to := from + _camera.project_ray_normal(screen_pos) * 100.0
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 0xFFFFFFFF
	return get_world_3d().direct_space_state.intersect_ray(q)


## Shoots along the camera ray through [param screen_pos].
func shoot(screen_pos: Vector2, knock_down := false) -> void:
	var hit := _ray(screen_pos)
	if hit.is_empty():
		return
	var dir := _camera.project_ray_normal(screen_pos)
	var r := BalaRagdoll.from_collider(hit.collider)
	if r:
		if knock_down:
			r.ragdoll(dir * KNOCK_IMPULSE, hit.position)
		else:
			# A flinch while standing, a push once it is down.
			r.hit(dir * SHOT_IMPULSE, hit.position)
	elif hit.collider is RigidBody3D:
		(hit.collider as RigidBody3D).apply_impulse(dir * SHOT_IMPULSE * 0.5, hit.position - hit.collider.global_position)


func explode_at(origin: Vector3) -> void:
	for ch in _characters:
		ch.get_node("BalaRagdoll").explode(origin, 260.0, 5.0)
	for b in _boxes:
		var d := b.global_position - origin
		if d.length() < 5.0:
			b.apply_central_impulse((d.normalized() + Vector3.UP * 0.5) * 40.0 * (1.0 - d.length() / 5.0))
	_flash(origin)


func knock_all_down() -> void:
	for ch in _characters:
		var r: BalaRagdoll = ch.get_node("BalaRagdoll")
		var away := (ch.global_position - _camera.global_position)
		away.y = 0
		r.ragdoll(away.normalized() * KNOCK_IMPULSE * 0.6, ch.global_position + Vector3.UP * 1.3)


func everyone_up() -> void:
	for ch in _characters:
		var r: BalaRagdoll = ch.get_node("BalaRagdoll")
		if r.is_ragdoll():
			r.recover()


func _flash(origin: Vector3) -> void:
	var light := OmniLight3D.new()
	light.light_color = Color(1, 0.7, 0.3)
	light.light_energy = 8.0
	light.omni_range = 6.0
	light.position = origin + Vector3.UP * 0.5
	add_child(light)
	var tw := create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.4)
	tw.tween_callback(light.queue_free)


# ------------------------------------------------------------------ screenshots

func _arg(key: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.split("=", true, 1)[1]
	return ""


func _run_screenshot_sequence(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	auto_get_up = false
	await _wait(1.0)
	await _shot(folder, "01_standing")
	# Flinch: shoot the left arm of the first character.
	var r0: BalaRagdoll = _characters[2].get_node("BalaRagdoll")
	r0.hit((_characters[2].global_position - _camera.global_position).normalized() * 60.0, Vector3.INF, r0.get_bone_for_role("l_lower_arm"))
	await _wait(0.12)
	await _shot(folder, "02_flinch")
	knock_all_down()
	await _wait(0.45)
	await _shot(folder, "03_falling")
	await _wait(2.5)
	await _shot(folder, "04_on_the_floor")
	everyone_up()
	await _wait(0.3)
	await _shot(folder, "05_getting_up")
	await _wait(1.5)
	explode_at(Vector3(0, 0.2, -1))
	await _wait(0.35)
	await _shot(folder, "06_explosion")
	await _wait(3.0)
	await _shot(folder, "07_after_explosion")
	get_tree().quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout


func _shot(folder: String, shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(folder.path_join(shot_name + ".png"))
	print("saved ", shot_name)
