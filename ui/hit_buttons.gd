extends CanvasLayer
## Рэгдолл сынағы: «Маған оқ» (кейіпкер құлайды) және «Маған жарылыс» батырмалары,
## пернетақтада G (оқ), V (жеңіл соққы), B (жарылыс).
## Ragdoll test buttons: Shot (knock down) and Explosion; keys G, V (flinch), B.

@export var player_path: NodePath

var player: LabPlayer


func _ready() -> void:
	layer = 15
	player = get_node_or_null(player_path) as LabPlayer
	var box := VBoxContainer.new()
	box.name = "Box"
	box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	box.offset_top = 96
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.add_theme_constant_override("separation", 12)
	add_child(box)
	box.add_child(_button("Shot", "Маған оқ", shoot_player))
	box.add_child(_button("Blast", "Маған жарылыс", blast_near_player))


func _button(node_name: String, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.custom_minimum_size = Vector2(200, 60)
	b.add_theme_font_size_override("font_size", 24)
	b.focus_mode = Control.FOCUS_NONE
	b.add_to_group("touch_passthrough")
	b.pressed.connect(cb)
	return b


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match (event as InputEventKey).physical_keycode:
		KEY_G:
			shoot_player()
		KEY_V:
			if player:
				player.flinch(_shot_dir())
		KEY_B:
			blast_near_player()


## Оқ камера жағынан ұшады (артта тұрған мерген сияқты). The shot comes from the camera side.
func _shot_dir() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	var d := Vector3.FORWARD
	if cam and player:
		d = player.global_position + Vector3.UP * 1.3 - cam.global_position
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else Vector3.FORWARD


func shoot_player() -> void:
	if player:
		player.shot(_shot_dir())


func blast_near_player() -> void:
	if player == null:
		return
	# Жарылыс кейіпкердің сәл алдында, камера жағында. A little in front, on the camera side.
	var origin := player.global_position - _shot_dir() * 1.2 + Vector3.UP * 0.2
	player.blast(origin)
	Flash.spawn(player.get_parent(), origin)
