extends CanvasLayer
## Ойын батырмалары: қару ауыстыру, тапаншаны оқтау, кітапханадағы 101 анимация тізімі,
## тапанша ұстағанда экран ортасындағы көздеу белгісі. Пернелер: Q, R, E.
## Game buttons: switch weapon, reload, the list of all 101 library clips, and a
## crosshair while holding the pistol. Keys: Q, R, E.

@export var player_path: NodePath

var player: LabPlayer
var _weapon_btn: Button
var _reload_btn: Button
var _drop_btn: Button
var _emote_btn: Button
var _panel: PanelContainer
var _list: VBoxContainer
var _search: LineEdit
var _status: Label
var _cross: Control

const WEAPON_NAMES := {&"fists": "Жұдырық", &"sword": "Қылыш", &"pistol": "Тапанша"}


func _ready() -> void:
	layer = 16
	player = get_node_or_null(player_path) as LabPlayer
	var bar := HBoxContainer.new()
	bar.name = "Bar"
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 14)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.add_theme_constant_override("separation", 12)
	add_child(bar)
	_weapon_btn = _button("Weapon", "Қару: Жұдырық", _on_weapon)
	_reload_btn = _button("Reload", "Оқтау", _on_reload)
	_drop_btn = _button("Drop", "Тастау", _on_drop)
	_emote_btn = _button("Emotes", "Анимациялар (101)", toggle_panel)
	bar.add_child(_weapon_btn)
	bar.add_child(_reload_btn)
	bar.add_child(_drop_btn)
	bar.add_child(_emote_btn)
	_cross = Control.new()
	_cross.name = "Crosshair"
	_cross.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.draw.connect(_draw_cross)
	add_child(_cross)
	_build_panel()
	if player:
		player.weapon_changed.connect(func(_w: StringName) -> void: _refresh())
	_refresh()


func _button(node_name: String, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.custom_minimum_size = Vector2(150, 60)
	b.add_theme_font_size_override("font_size", 22)
	b.focus_mode = Control.FOCUS_NONE
	b.add_to_group("touch_passthrough")
	b.pressed.connect(cb)
	return b


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.name = "EmotePanel"
	_panel.add_to_group("touch_passthrough")
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -260
	_panel.offset_right = 260
	_panel.offset_top = 90
	_panel.offset_bottom = -20
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.1, 0.9)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(12)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.visible = false
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_panel.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var title := Label.new()
	title.text = "Адам манекенінің анимациялары"
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := Button.new()
	close.name = "Close"
	close.text = "✕"
	close.custom_minimum_size = Vector2(56, 48)
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(toggle_panel)
	head.add_child(close)
	_status = Label.new()
	_status.text = "Анимацияны басыңыз. Жүрсеңіз не секірсеңіз, тоқтайды. ↻ - қайталанатын"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 16)
	_status.modulate = Color(1, 1, 1, 0.75)
	v.add_child(_status)
	_search = LineEdit.new()
	_search.name = "Search"
	_search.placeholder_text = "Іздеу (мысалы: sword, dance, sit)"
	_search.add_theme_font_size_override("font_size", 20)
	_search.text_changed.connect(func(_t: String) -> void: _fill_list())
	v.add_child(_search)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_list = VBoxContainer.new()
	_list.name = "List"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)


func _fill_list() -> void:
	for c in _list.get_children():
		c.queue_free()
	var f := _search.text.strip_edges().to_lower()
	for info: Dictionary in LibraryClips.get_infos():
		var n := str(info.get("name", ""))
		if f != "" and not n.to_lower().contains(f):
			continue
		var b := Button.new()
		b.text = ("↻ " if info.get("loop", false) else "") + n + "  (%.1f с)" % float(info.get("length", 0.0))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 46)
		b.add_theme_font_size_override("font_size", 19)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(play_clip.bind(StringName(n)))
		_list.add_child(b)


## Тізімді ашу/жабу. Бірінші ашқанда анимациялар жүктеледі (бірнеше секунд).
## Open or close the list. The clips load the first time it opens.
func toggle_panel() -> void:
	_panel.visible = not _panel.visible
	if _panel.visible and _list.get_child_count() == 0:
		_fill_list()


func play_clip(clip: StringName) -> bool:
	if player == null:
		return false
	var ok := player.play_emote(clip)
	if ok:
		_panel.visible = false
	else:
		_status.text = "Қазір ойнату мүмкін емес (кейіпкер жерде тұруы керек): " + String(clip)
	return ok


func _on_weapon() -> void:
	if player:
		player.next_weapon()


func _on_drop() -> void:
	if player:
		player.drop_weapon()


func _on_reload() -> void:
	if player:
		player.reload()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("emote_menu"):
		toggle_panel()


func _process(_delta: float) -> void:
	_refresh()


func _refresh() -> void:
	if player == null:
		return
	var w := player.weapon
	var txt := "Қару: " + str(WEAPON_NAMES.get(w, w))
	if _weapon_btn.text != txt:
		_weapon_btn.text = txt
	var pistol := w == &"pistol"
	_reload_btn.visible = pistol
	var armed := w != &"fists"
	if _drop_btn.visible != armed:
		_drop_btn.visible = armed
	var r := "Оқтап жатыр..." if player.is_reloading() else "Оқтау %d/%d" % [player.ammo, player.magazine_size]
	if _reload_btn.text != r:
		_reload_btn.text = r
	if _cross.visible != pistol:
		_cross.visible = pistol
		_cross.queue_redraw()


func _draw_cross() -> void:
	var c := _cross.get_viewport_rect().size * 0.5
	var col := Color(1, 1, 1, 0.85)
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		_cross.draw_line(c + d * 6.0, c + d * 16.0, Color(0, 0, 0, 0.6), 4.0)
		_cross.draw_line(c + d * 6.0, c + d * 16.0, col, 2.0)
	_cross.draw_circle(c, 2.0, col)
