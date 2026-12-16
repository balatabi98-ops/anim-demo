extends CanvasLayer
## Телефонға арналған басқару: сол төменгі бұрышта бір орында тұратын джойстик,
## экранның қалған жерінде камераны саусақпен бұру, оң төменгі бұрышта секіру батырмасы.
## Touch controls: fixed joystick (bottom-left, never moves), camera drag anywhere else,
## jump button bottom-right, crouch/slide button left of it. Pull the knob past the ring to sprint.

@export var always_visible := false
@export var joystick_radius := 110.0
## Джойстикті ұстап алу аймағы (радиустың еселігі). Touch-capture zone around the base.
@export var joystick_grab_scale := 1.7
## Саусақ сақинадан осынша алыс кетсе, sprint. (Pull this far past the ring to sprint.)
@export var sprint_pull_scale := 1.35
@export var jump_button_radius := 70.0
## Отыру батырмасы: тұрып басса - отырады/тұрады, жүгіріп келе жатып басса - сырғиды.
## Crouch button: toggles crouch; while running it starts a slide.
@export var crouch_button_radius := 55.0
## Соққы батырмасы (секіру батырмасының үстінде). Attack button, above the jump button.
@export var attack_button_radius := 55.0
@export var margin := 70.0

var _overlay: Control
var _joy_index := -1
var _joy_knob := Vector2.ZERO
var _sprinting := false
var _look_index := -1
var _jump_index := -1
var _crouch_index := -1
var _attack_index := -1
var _crouch_lit := false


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


func _crouch_center() -> Vector2:
	var s := _overlay.get_viewport_rect().size
	var jc := _jump_center()
	return Vector2(jc.x - jump_button_radius - 40.0 - crouch_button_radius, s.y - margin - crouch_button_radius)


func _attack_center() -> Vector2:
	var jc := _jump_center()
	return Vector2(jc.x, jc.y - jump_button_radius - 30.0 - attack_button_radius)


## "touch_passthrough" тобындағы батырмалардың үстіндегі саусақты өзіміз алмаймыз.
## Touches on buttons in the "touch_passthrough" group are left to the GUI.
func _over_gui_button(pos: Vector2) -> bool:
	for n in get_tree().get_nodes_in_group("touch_passthrough"):
		var c := n as Control
		if c != null and c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
			return true
	return false


## Кейіпкер отырса, батырма жарық болады. Light the button while crouched or sliding.
func _process(_delta: float) -> void:
	if not visible:
		return
	var lit := false
	for n in get_tree().get_nodes_in_group("camera_look"):
		if n.has_method("is_crouching") and n.is_crouching():
			lit = true
	if lit != _crouch_lit:
		_crouch_lit = lit
		_overlay.queue_redraw()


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
			if _over_gui_button(t.position):
				return
			if t.position.distance_to(_attack_center()) <= attack_button_radius * 1.2 and _attack_index == -1:
				_attack_index = t.index
				Input.action_press("attack")
			elif t.position.distance_to(_jump_center()) <= jump_button_radius * 1.25 and _jump_index == -1:
				_jump_index = t.index
				Input.action_press("jump")
			elif t.position.distance_to(_crouch_center()) <= crouch_button_radius * 1.2 and _crouch_index == -1:
				_crouch_index = t.index
				Input.action_press("crouch")
			elif t.position.distance_to(_joy_center()) <= joystick_radius * joystick_grab_scale and _joy_index == -1:
				_joy_index = t.index
				_update_joystick(t.position)
			elif _look_index == -1:
				_look_index = t.index
		else:
			if t.index == _attack_index:
				_attack_index = -1
				Input.action_release("attack")
			elif t.index == _jump_index:
				_jump_index = -1
				Input.action_release("jump")
			elif t.index == _crouch_index:
				_crouch_index = -1
				Input.action_release("crouch")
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
	var cc := _crouch_center()
	var on := _crouch_index != -1 or _crouch_lit
	_overlay.draw_circle(cc, crouch_button_radius, Color(0.4, 1.0, 0.5, 0.35) if _crouch_lit else (strong if on else white))
	_overlay.draw_arc(cc, crouch_button_radius, 0.0, TAU, 48, strong, 3.0)
	# Төмен көрсеткі (отыру белгісі). Down arrow icon.
	var b := crouch_button_radius * 0.45
	_overlay.draw_colored_polygon(PackedVector2Array([cc + Vector2(0, b), cc + Vector2(b * 0.8, -b * 0.35), cc + Vector2(-b * 0.8, -b * 0.35)]), Color(1, 1, 1, 0.8))
	var ac := _attack_center()
	_overlay.draw_circle(ac, attack_button_radius, Color(1.0, 0.55, 0.3, 0.45) if _attack_index != -1 else white)
	_overlay.draw_arc(ac, attack_button_radius, 0.0, TAU, 48, strong, 3.0)
	# Жұлдыз (соққы белгісі). Star burst icon for the attack.
	var star := PackedVector2Array()
	for i in 16:
		var r := attack_button_radius * (0.5 if i % 2 == 0 else 0.22)
		var ang := TAU * i / 16.0 - PI * 0.5
		star.append(ac + Vector2(cos(ang), sin(ang)) * r)
	_overlay.draw_colored_polygon(star, Color(1, 1, 1, 0.8))
