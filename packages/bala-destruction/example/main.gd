extends Node3D
## Bala Destruction demo.
## Click / tap: explosion (or a gun shot in Gun mode). Drag with right mouse or one
## finger to turn the camera, wheel / pinch to zoom. R = reset, 1-3 = blast size, G = gun.

const BLAST_SIZES := [
	{"name": "Small", "radius": 2.5, "force": 10.0, "damage": 40.0},
	{"name": "Medium", "radius": 4.0, "force": 22.0, "damage": 90.0},
	{"name": "Big", "radius": 7.0, "force": 45.0, "damage": 200.0},
]

@export var explosion_sound: AudioStream

var blast_index := 1
var gun_mode := false

var _yaw := -0.45
var _pitch := -0.42
var _distance := 12.5
var _target := Vector3(0, 1.0, 1.0)
var _dragging := false
var _press_pos := Vector2.ZERO
var _moved := false
var _touches := {}
var _pinch_start := 0.0
var _pinch_dist := 0.0

@onready var camera: Camera3D = $Camera3D
var _label: Label
var _mode_button: Button
var _size_button: Button


func _ready() -> void:
	_update_camera()
	_build_hud()


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var box := VBoxContainer.new()
	box.position = Vector2(16, 16)
	layer.add_child(box)
	_label = Label.new()
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	box.add_child(_label)
	var row := HBoxContainer.new()
	box.add_child(row)
	_size_button = Button.new()
	_size_button.focus_mode = Control.FOCUS_NONE
	_size_button.pressed.connect(func(): _set_blast((blast_index + 1) % BLAST_SIZES.size()))
	row.add_child(_size_button)
	_mode_button = Button.new()
	_mode_button.focus_mode = Control.FOCUS_NONE
	_mode_button.pressed.connect(_toggle_gun)
	row.add_child(_mode_button)
	var reset := Button.new()
	reset.text = "Reset"
	reset.focus_mode = Control.FOCUS_NONE
	reset.pressed.connect(reset_scene)
	row.add_child(reset)
	_refresh_buttons()


func _set_blast(i: int) -> void:
	blast_index = i
	gun_mode = false
	_refresh_buttons()


func _toggle_gun() -> void:
	gun_mode = not gun_mode
	_refresh_buttons()


func _refresh_buttons() -> void:
	_size_button.text = "Blast: %s" % BLAST_SIZES[blast_index]["name"]
	_mode_button.text = "Mode: %s" % ("Gun" if gun_mode else "Explosion")


func _process(_delta: float) -> void:
	_label.text = "FPS %d   debris %d (pool %d)\nTap / click: %s   drag: turn   wheel: zoom   R: reset" % [
		Engine.get_frames_per_second(), BalaDebris.get_active_count(), BalaDebris.get_pooled_count(),
		"shoot" if gun_mode else "explode"]


func reset_scene() -> void:
	get_tree().reload_current_scene()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				reset_scene()
			KEY_1, KEY_2, KEY_3:
				_set_blast(event.keycode - KEY_1)
			KEY_G:
				_toggle_gun()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_zoom(0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_zoom(1.1)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			fire_at_screen(event.position)
	elif event is InputEventMouseMotion and _dragging:
		_orbit(event.relative)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
			if _touches.size() == 1:
				_press_pos = event.position
				_moved = false
			elif _touches.size() == 2:
				_pinch_start = _touch_distance()
				_pinch_dist = _distance
		else:
			if _touches.size() == 1 and not _moved:
				fire_at_screen(event.position)
			_touches.erase(event.index)
	elif event is InputEventScreenDrag:
		_touches[event.index] = event.position
		if _touches.size() == 1:
			if event.position.distance_to(_press_pos) > 12.0:
				_moved = true
			if _moved:
				_orbit(event.relative)
		elif _touches.size() == 2 and _pinch_start > 0.0:
			_moved = true
			_distance = clampf(_pinch_dist * _pinch_start / maxf(_touch_distance(), 1.0), 5.0, 40.0)
			_update_camera()


func _touch_distance() -> float:
	var pts := _touches.values()
	return (pts[0] as Vector2).distance_to(pts[1])


func _orbit(rel: Vector2) -> void:
	_yaw -= rel.x * 0.006
	_pitch = clampf(_pitch - rel.y * 0.006, -1.3, -0.05)
	_update_camera()


func _zoom(f: float) -> void:
	_distance = clampf(_distance * f, 5.0, 40.0)
	_update_camera()


func _update_camera() -> void:
	var dir := Vector3(sin(_yaw) * cos(_pitch), -sin(_pitch), cos(_yaw) * cos(_pitch))
	camera.global_position = _target + dir * _distance
	camera.look_at(_target)


## Explosion or gun shot at a screen position. Returns true if something was hit.
func fire_at_screen(screen_pos: Vector2) -> bool:
	var from := camera.project_ray_origin(screen_pos)
	var to := from + camera.project_ray_normal(screen_pos) * 200.0
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
	if hit.is_empty():
		return false
	if gun_mode:
		shoot(hit, (to - from).normalized())
	else:
		explode_at(hit.position + hit.normal * 0.3)
	return true


## Spawns an explosion with the current blast size.
func explode_at(pos: Vector3) -> BalaExplosion:
	var b: Dictionary = BLAST_SIZES[blast_index]
	var e := BalaExplosion.new()
	e.radius = b["radius"]
	e.force = b["force"]
	e.damage = b["damage"]
	e.sound = explosion_sound
	e.position = pos
	add_child(e)
	return e


## A bullet: damage to destructibles (or anything with apply_damage) and a push.
func shoot(hit: Dictionary, dir: Vector3) -> void:
	var col = hit.collider
	var n: Node = col
	for _i in 4:
		if n == null:
			break
		if n.has_method("apply_damage"):
			n.apply_damage(35.0, hit.position, dir * 6.0)
			break
		n = n.get_parent()
	if col is RigidBody3D and is_instance_valid(col):
		col.apply_impulse(dir * 4.0, hit.position - col.global_position)
