extends CanvasLayer
## Телефонға арналған басқару: сол жақта жүзгін джойстик, оң жақта камераны
## саусақпен бұру, оң төменгі бұрышта секіру батырмасы.
## Touch controls: floating joystick (left half), camera drag (right half), jump button.

@export var always_visible := false
@export var joystick_radius := 110.0
@export var jump_button_radius := 70.0

var _overlay: Control
var _joy_index := -1
var _joy_center := Vector2.ZERO
var _joy_knob := Vector2.ZERO
var _look_index := -1
var _jump_index := -1


func _ready() -> void:
	layer = 10
	_overlay = Control.new()
	_overlay.name = "Overlay"
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	visible = always_visible or DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")


func _jump_center() -> Vector2:
	var s := _overlay.get_viewport_rect().size
	return Vector2(s.x - jump_button_radius - 60.0, s.y - jump_button_radius - 60.0)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var half := _overlay.get_viewport_rect().size.x * 0.5
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if _blocked(t.position):
				return
			if t.position.distance_to(_jump_center()) <= jump_button_radius * 1.25 and _jump_index == -1:
				_jump_index = t.index
				Input.action_press("jump")
			elif t.position.x < half and _joy_index == -1:
				_joy_index = t.index
				_joy_center = t.position
				_joy_knob = t.position
			elif t.position.x >= half and _look_index == -1:
				_look_index = t.index
		else:
			if t.index == _jump_index:
				_jump_index = -1
				Input.action_release("jump")
			elif t.index == _joy_index:
				_joy_index = -1
				_set_move(Vector2.ZERO)
			elif t.index == _look_index:
				_look_index = -1
		_overlay.queue_redraw()
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _joy_index:
			var offset := d.position - _joy_center
			if offset.length() > joystick_radius:
				# Джойстик саусақтың артынан жылжиды. Base follows the finger.
				_joy_center = d.position - offset.normalized() * joystick_radius
				offset = d.position - _joy_center
			_joy_knob = d.position
			_set_move(offset / joystick_radius)
			_overlay.queue_redraw()
		elif d.index == _look_index:
			get_tree().call_group("camera_look", "look_delta", d.relative, true)
		get_viewport().set_input_as_handled()


## Батырмалар үстіндегі саусақты өткізіп жібереміз. Touches on UI buttons are left alone.
func _blocked(pos: Vector2) -> bool:
	for c in get_tree().get_nodes_in_group("touch_block"):
		var ctl := c as Control
		if ctl and ctl.is_visible_in_tree() and ctl.get_global_rect().has_point(pos):
			return true
	return false


func _set_move(v: Vector2) -> void:
	_press("move_right", maxf(v.x, 0.0))
	_press("move_left", maxf(-v.x, 0.0))
	_press("move_back", maxf(v.y, 0.0))
	_press("move_forward", maxf(-v.y, 0.0))


func _press(action: String, strength: float) -> void:
	if strength > 0.01:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


func _draw_overlay() -> void:
	var white := Color(1, 1, 1, 0.25)
	var strong := Color(1, 1, 1, 0.55)
	if _joy_index != -1:
		_overlay.draw_circle(_joy_center, joystick_radius, white)
		_overlay.draw_arc(_joy_center, joystick_radius, 0.0, TAU, 48, strong, 3.0)
		_overlay.draw_circle(_joy_knob, joystick_radius * 0.38, strong)
	else:
		var s := _overlay.get_viewport_rect().size
		var hint := Vector2(60.0 + joystick_radius, s.y - 60.0 - joystick_radius)
		_overlay.draw_arc(hint, joystick_radius, 0.0, TAU, 48, white, 3.0)
		_overlay.draw_circle(hint, joystick_radius * 0.38, white)
	var jc := _jump_center()
	_overlay.draw_circle(jc, jump_button_radius, strong if _jump_index != -1 else white)
	_overlay.draw_arc(jc, jump_button_radius, 0.0, TAU, 48, strong, 3.0)
	# Жоғары көрсеткі (секіру белгісі). Up arrow icon.
	var a := jump_button_radius * 0.45
	_overlay.draw_colored_polygon(PackedVector2Array([jc + Vector2(0, -a), jc + Vector2(a * 0.8, a * 0.35), jc + Vector2(-a * 0.8, a * 0.35)]), Color(1, 1, 1, 0.8))
