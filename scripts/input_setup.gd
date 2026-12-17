extends Node
## Пернетақта мен геймпад әрекеттерін іске қосу кезінде тіркейді.
## (Registers keyboard / gamepad input actions at startup, so project.godot stays simple.)

const ACTIONS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"jump": [KEY_SPACE],
	"walk": [KEY_SHIFT],
	"sprint": [KEY_CTRL],
	"crouch": [KEY_C],
	"attack": [KEY_F, KEY_J],
	"reload": [KEY_R],
	"weapon_next": [KEY_Q],
	"drop_weapon": [KEY_X],
	"emote_menu": [KEY_E],
	"toggle_debug": [KEY_F1],
}


func _ready() -> void:
	for action: String in ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for key: Key in ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
	_add_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_add_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)
	var jb := InputEventJoypadButton.new()
	jb.button_index = JOY_BUTTON_A
	InputMap.action_add_event("jump", jb)
	var sb := InputEventJoypadButton.new()
	sb.button_index = JOY_BUTTON_LEFT_STICK
	InputMap.action_add_event("sprint", sb)
	var cb := InputEventJoypadButton.new()
	cb.button_index = JOY_BUTTON_B
	InputMap.action_add_event("crouch", cb)
	var ab := InputEventJoypadButton.new()
	ab.button_index = JOY_BUTTON_X
	InputMap.action_add_event("attack", ab)
	var yb := InputEventJoypadButton.new()
	yb.button_index = JOY_BUTTON_Y
	InputMap.action_add_event("weapon_next", yb)
	var rb := InputEventJoypadButton.new()
	rb.button_index = JOY_BUTTON_RIGHT_SHOULDER
	InputMap.action_add_event("reload", rb)


func _add_axis(action: String, axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)
