extends CanvasLayer
## Оң жақ жоғарғы бұрыштағы "Мәзір" батырмасы және Esc: басты мәзірге қайтады.
## "Menu" button (top right) and Esc: back to the start menu.

const MENU_SCENE := "res://scenes/menu.tscn"

var button: Button


func _ready() -> void:
	layer = 20
	button = Button.new()
	button.name = "Back"
	button.text = "◀ Мәзір"
	button.add_theme_font_size_override("font_size", 26)
	button.custom_minimum_size = Vector2(170, 64)
	button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	button.offset_left = -186.0
	button.offset_right = -16.0
	button.offset_top = 16.0
	button.offset_bottom = 80.0
	button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	button.add_to_group("touch_passthrough")
	button.pressed.connect(go_to_menu)
	add_child(button)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		go_to_menu()


func go_to_menu() -> void:
	if ResourceLoader.exists(MENU_SCENE):
		get_tree().change_scene_to_file(MENU_SCENE)
