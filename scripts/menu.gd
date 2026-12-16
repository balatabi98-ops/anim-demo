extends Control
## Басты мәзір: ойнау (зертхана) немесе барлық анимацияны қарау.
## Start menu: play the lab, or browse every animation in the library.

const LAB_SCENE := "res://scenes/lab.tscn"
const BROWSER_SCENE := "res://scenes/anim_browser.tscn"


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.11, 0.13, 0.16)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.name = "Box"
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 24)
	add_child(box)

	var title := Label.new()
	title.text = "Bala Kod: анимация зертханасы"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	box.add_child(title)
	var sub := Label.new()
	sub.text = "Кейіпкерді өзіңіз жүргізіп көріңіз немесе кітапханадағы әр анимацияны жеке қараңыз."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(640, 0)
	sub.add_theme_font_size_override("font_size", 22)
	sub.modulate = Color(1, 1, 1, 0.75)
	box.add_child(sub)

	box.add_child(_button("Play", "Ойнау: кейіпкерді жүргізу", LAB_SCENE))
	box.add_child(_button("Browse", "Барлық анимация (196)", BROWSER_SCENE))


func _button(node_name: String, text: String, scene: String) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.custom_minimum_size = Vector2(560, 96)
	b.add_theme_font_size_override("font_size", 30)
	b.pressed.connect(func() -> void: get_tree().change_scene_to_file(scene))
	return b
