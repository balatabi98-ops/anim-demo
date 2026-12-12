extends CanvasLayer
## Телефонға арналған басқару: сол төменгі бұрышта бір орында тұратын джойстик,
## экранның қалған жерінде камераны саусақпен бұру, оң төменгі бұрышта секіру батырмасы.
## Touch controls: fixed joystick (bottom-left, never moves), camera drag anywhere else,
## jump button bottom-right. Pull the knob past the ring to sprint.

@export var always_visible := false
@export var joystick_radius := 110.0
## Джойстикті ұстап алу аймағы (радиустың еселігі). Touch-capture zone around the base.
@export var joystick_grab_scale := 1.7
## Саусақ сақинадан осынша алыс кетсе, sprint. (Pull this far past the ring to sprint.)
@export var sprint_pull_scale := 1.35
@export var jump_button_radius := 70.0
@export var margin := 70.0

var _overlay: Control
var _joy_index := -1
var _joy_knob := Vector2.ZERO
var _sprinting := false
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
	return Vector2(s.x - jump_button_radius - margin, s.y - jump_button_radius - margin)


## Джойстиктің тұрақты орны. The joystick base never moves.
func _joy_center() -> Vector2:
	var s := _overlay.get_viewport_rect().size
	return Vector2(margin + joystick_radius, s.y - margin - joystick_radius)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if t.position.distance_to(_jump_center()) <= jump_button_radius * 1.25 and _jump_index == -1:
				_jump_index = t.index
				Input.action_press("jump")
			elif t.position.distance_to(_joy_center()) <= joystick_radius * joystick_grab_scale and _joy_index == -1:
				_joy_index = t.index
				_update_joystick(t.position)
			elif _look_index == -1:
				_look_index = t.index
		else:
			if t.index == _jump_index:
				_jump_index = -1
				Input.action_release("jump")
			elif t.index == _joy_index:
				_joy_index = -1
				_joy_knob = Vector2.ZERO
				_set_move(Vector2.ZERO)
				_set_sprint(false)
			elif t.index == _look_index:
				_look_index = -1
		_overlay.queue_redraw()
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _joy_index:
			_update_joystick(d.position)
			_overlay.queue_redraw()
		elif d.index == _look_index:
			get_tree().call_group("camera_look", "look_delta", d.relative, true)
		get_viewport().set_input_as_handled()


## Джойстик орнында қалады, тек тұтқасы саусақпен бірге шеңбер ішінде жүреді.
## Base stays fixed; only the knob follows the finger, clamped to the ring.
func _update_joystick(finger: Vector2) -> void:
	var knob_offset := finger - _joy_center()
	_set_sprint(knob_offset.length() > joystick_radius * sprint_pull_scale)
	knob_offset = knob_offset.limit_length(joystick_radius)
	_joy_knob = knob_offset
	_set_move(knob_offset / joystick_radius)


func _set_sprint(on: bool) -> void:
	if on == _sprinting:
		return
	_sprinting = on
	if on:
		Input.action_press("sprint")
	else:
		Input.action_release("sprint")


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
	var c := _joy_center()
	var active := _joy_index != -1
	_overlay.draw_circle(c, joystick_radius, Color(1, 1, 1, 0.18) if active else Color(1, 1, 1, 0.1))
	_overlay.draw_arc(c, joystick_radius, 0.0, TAU, 48, strong if active else white, 3.0)
	if _sprinting:
		_overlay.draw_arc(c, joystick_radius * sprint_pull_scale, 0.0, TAU, 48, Color(0.4, 1.0, 0.5, 0.7), 4.0)
	_overlay.draw_circle(c + _joy_knob, joystick_radius * 0.38, strong if active else white)
	var jc := _jump_center()
	_overlay.draw_circle(jc, jump_button_radius, strong if _jump_index != -1 else white)
	_overlay.draw_arc(jc, jump_button_radius, 0.0, TAU, 48, strong, 3.0)
	# Жоғары көрсеткі (секіру белгісі). Up arrow icon.
	var a := jump_button_radius * 0.45
	_overlay.draw_colored_polygon(PackedVector2Array([jc + Vector2(0, -a), jc + Vector2(a * 0.8, a * 0.35), jc + Vector2(-a * 0.8, a * 0.35)]), Color(1, 1, 1, 0.8))
