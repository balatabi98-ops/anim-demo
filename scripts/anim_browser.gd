extends Node3D
## Анимация кітапханасын қарау: library/ ішіндегі екі кейіпкердің барлық анимациясы
## тізіммен шығады, біреуін бассаңыз ойнайды. Модельдер GLB файлынан тікелей оқылады.
## Animation browser: lists every clip of both library characters; tap one to play it.
## The GLB files are read at run time, so library/ stays out of the Godot import.

const SETS := [
	{
		"key": "ual",
		"title": "Адам манекені",
		"glb": "res://library/humans/ual_mannequin/BalaKod_Human_UAL.glb",
		"clips": "res://library/humans/ual_mannequin/clips.json",
	},
	{
		"key": "kaykit",
		"title": "KayKit кейіпкері",
		"glb": "res://library/humans/kaykit_rig_medium/BalaKod_Human_KayKit.glb",
		"clips": "res://library/humans/kaykit_rig_medium/clips.json",
	},
]

## Жамбас сүйегінің мүмкін аттары: камера соған қарайды. Hip bone names the camera follows.
const HIP_BONES := ["pelvis", "hips", "Hips", "DEF-hips"]

var current_set := -1
var current_clip: StringName = &""
var anim_player: AnimationPlayer
var skeleton: Skeleton3D

var _models := {} # set index -> Node3D
var _infos := {} # set index -> {clip name: Dictionary from clips.json}
var _hip := -1
var _cam: Camera3D
var _target := Vector3(0, 1, 0)
var _yaw := 0.0
var _pitch := -12.0
var _dist := 3.6
var _drag_index := -1
var _touches := {}
var _pinch_dist := 0.0

var _set_buttons: Array[Button] = []
var _search: LineEdit
var _list_box: VBoxContainer
var _scroll: ScrollContainer
var _info: Label
var _status: Label
var _play_btn: Button
var _loop_check: CheckButton
var _speed: HSlider
var _speed_label: Label
var _panel: PanelContainer
var _clip_buttons := {} # clip name -> Button


func _ready() -> void:
	_build_world()
	_build_ui()
	var back := CanvasLayer.new()
	back.name = "MenuButton"
	back.set_script(load("res://ui/menu_button.gd"))
	add_child(back)
	select_set(0)


# ------------------------------------------------------------------ world

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.62, 0.7)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.8, 0.88)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)

	# Тор сызықты еден: аяқтың сырғығанын көруге болады (1 м шаршы).
	# Grid floor with 1 m squares, so foot sliding and travel are easy to see.
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "Floor"
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	floor_mesh.mesh = plane
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 g = abs(fract(wp.xz - 0.5) - 0.5) / fwidth(wp.xz);
	float line = 1.0 - clamp(min(g.x, g.y), 0.0, 1.0);
	vec2 g10 = abs(fract(wp.xz * 0.2 - 0.5) - 0.5) / fwidth(wp.xz * 0.2);
	float major = 1.0 - clamp(min(g10.x, g10.y), 0.0, 1.0);
	vec3 base = vec3(0.42, 0.44, 0.46);
	ALBEDO = mix(base, vec3(0.25, 0.27, 0.3), max(line * 0.7, major));
	ROUGHNESS = 0.9;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	floor_mesh.material_override = mat
	add_child(floor_mesh)

	_cam = Camera3D.new()
	_cam.name = "Camera3D"
	_cam.fov = 55.0
	_cam.current = true
	add_child(_cam)


func _load_model(index: int) -> Node3D:
	if _models.has(index):
		return _models[index]
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(SETS[index]["glb"], state)
	if err != OK:
		push_error("cannot read " + str(SETS[index]["glb"]))
		return null
	var model := doc.generate_scene(state) as Node3D
	model.name = "Model_" + str(SETS[index]["key"])
	add_child(model)
	_models[index] = model
	var infos := {}
	var f := FileAccess.open(SETS[index]["clips"], FileAccess.READ)
	if f != null:
		var data: Variant = JSON.parse_string(f.get_as_text())
		if data is Dictionary:
			for c: Dictionary in data.get("clips", []):
				infos[StringName(c["name"])] = c
	_infos[index] = infos
	return model


# ------------------------------------------------------------------ ui

func _build_ui() -> void:
	var ui := CanvasLayer.new()
	ui.name = "UI"
	add_child(ui)

	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.add_to_group("browser_ui")
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = 0
	_panel.offset_right = 400
	_panel.offset_bottom = -110
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.09, 0.11, 0.85)
	_panel.add_theme_stylebox_override("panel", sb)
	ui.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	_panel.add_child(col)

	var sets_row := HBoxContainer.new()
	col.add_child(sets_row)
	for i in SETS.size():
		var b := Button.new()
		b.name = "Set_" + str(SETS[i]["key"])
		b.toggle_mode = true
		b.text = str(SETS[i]["title"])
		b.custom_minimum_size = Vector2(0, 60)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(select_set.bind(i))
		sets_row.add_child(b)
		_set_buttons.append(b)

	_search = LineEdit.new()
	_search.name = "Search"
	_search.placeholder_text = "Іздеу (мысалы: walk, sword, jump)"
	_search.custom_minimum_size = Vector2(0, 52)
	_search.add_theme_font_size_override("font_size", 20)
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_t: String) -> void: _filter())
	col.add_child(_search)

	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list_box)

	# Төменгі жолақ: алдыңғы, ойнату/тоқтату, келесі, цикл, жылдамдық.
	# Bottom bar: previous, play/pause, next, loop, speed.
	var bar := PanelContainer.new()
	bar.name = "Bar"
	bar.add_to_group("browser_ui")
	bar.anchor_left = 0.0
	bar.anchor_right = 1.0
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_top = -100
	bar.add_theme_stylebox_override("panel", sb)
	ui.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_child(row)
	row.add_child(_bar_button("Prev", "◀◀", func() -> void: step_clip(-1)))
	_play_btn = _bar_button("Play", "Тоқтату", toggle_pause)
	_play_btn.custom_minimum_size.x = 170
	row.add_child(_play_btn)
	row.add_child(_bar_button("Next", "▶▶", func() -> void: step_clip(1)))
	_loop_check = CheckButton.new()
	_loop_check.name = "Loop"
	_loop_check.text = "Қайталау"
	_loop_check.button_pressed = true
	_loop_check.add_theme_font_size_override("font_size", 22)
	_loop_check.toggled.connect(func(_on: bool) -> void: _apply_loop())
	row.add_child(_loop_check)
	_speed_label = Label.new()
	_speed_label.add_theme_font_size_override("font_size", 22)
	_speed_label.custom_minimum_size.x = 150
	row.add_child(_speed_label)
	_speed = HSlider.new()
	_speed.name = "Speed"
	_speed.min_value = 0.1
	_speed.max_value = 2.0
	_speed.step = 0.05
	_speed.value = 1.0
	_speed.custom_minimum_size = Vector2(260, 60)
	_speed.value_changed.connect(set_speed)
	row.add_child(_speed)
	set_speed(1.0)

	_info = Label.new()
	_info.name = "Info"
	_info.position = Vector2(420, 16)
	_info.add_theme_font_size_override("font_size", 26)
	_info.add_theme_color_override("font_outline_color", Color.BLACK)
	_info.add_theme_constant_override("outline_size", 6)
	ui.add_child(_info)
	_status = Label.new()
	_status.name = "Status"
	_status.position = Vector2(420, 56)
	_status.add_theme_font_size_override("font_size", 20)
	_status.add_theme_color_override("font_outline_color", Color.BLACK)
	_status.add_theme_constant_override("outline_size", 5)
	ui.add_child(_status)


func _bar_button(node_name: String, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.custom_minimum_size = Vector2(90, 70)
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(cb)
	return b


# ------------------------------------------------------------------ actions

## Кейіпкер жинағын таңдау (0 = адам манекені, 1 = KayKit). Pick a character set.
func select_set(index: int) -> void:
	for i in _set_buttons.size():
		_set_buttons[i].set_pressed_no_signal(i == index)
	if index == current_set:
		return
	var model := _load_model(index)
	if model == null:
		_info.text = "Файлды оқу мүмкін болмады: " + str(SETS[index]["glb"])
		return
	current_set = index
	for i: int in _models:
		_models[i].visible = i == index
		var ap := _find_player(_models[i])
		if ap != null and i != index:
			ap.stop()
	anim_player = _find_player(model)
	skeleton = _find_skeleton(model)
	_hip = -1
	if skeleton != null:
		for n: String in HIP_BONES:
			_hip = skeleton.find_bone(n)
			if _hip >= 0:
				break
	_fill_list()
	var names := get_clip_names()
	var first: StringName = names[0] if not names.is_empty() else &""
	for n in names:
		if String(n).begins_with("Idle"):
			first = n
			break
	if first != &"":
		play_clip(first)


func get_clip_names() -> Array[StringName]:
	var out: Array[StringName] = []
	if anim_player == null:
		return out
	for n in anim_player.get_animation_list():
		out.append(StringName(n))
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a).naturalnocasecmp_to(String(b)) < 0)
	return out


## Бір анимацияны ойнату. Play one clip by name.
func play_clip(clip: StringName) -> bool:
	if anim_player == null or not anim_player.has_animation(clip):
		return false
	current_clip = clip
	_apply_loop()
	anim_player.speed_scale = _speed.value
	anim_player.play(clip, 0.15)
	_play_btn.text = "Тоқтату"
	for n: StringName in _clip_buttons:
		_clip_buttons[n].set_pressed_no_signal(n == clip)
	var info: Dictionary = _infos.get(current_set, {}).get(clip, {})
	var a := anim_player.get_animation(clip)
	var parts := ["%.2f с" % a.length, "цикл" if info.get("loop", false) else "бір рет"]
	if info.has("source"):
		parts.append("көзі: %s" % info["source"])
	_info.text = "%s   (%s)" % [clip, ", ".join(parts)]
	return true


func step_clip(dir: int) -> void:
	var names := _visible_names()
	if names.is_empty():
		return
	var i := names.find(current_clip)
	i = wrapi(i + dir, 0, names.size()) if i >= 0 else 0
	play_clip(names[i])
	var b: Button = _clip_buttons.get(names[i])
	if b != null:
		_scroll.ensure_control_visible(b)


func toggle_pause() -> void:
	if anim_player == null:
		return
	if anim_player.is_playing():
		anim_player.pause()
		_play_btn.text = "Ойнату"
	else:
		anim_player.play()
		_play_btn.text = "Тоқтату"


func set_speed(v: float) -> void:
	_speed_label.text = "Жылдамдық %.2fx" % v
	if anim_player != null:
		anim_player.speed_scale = v


## "Қайталау" қосулы болса, бір реттік анимация да қайталана береді.
## With Loop on, one-shot clips repeat too, so they are easy to study.
func _apply_loop() -> void:
	if anim_player == null or current_clip == &"":
		return
	var a := anim_player.get_animation(current_clip)
	var info: Dictionary = _infos.get(current_set, {}).get(current_clip, {})
	var natural: bool = info.get("loop", false)
	a.loop_mode = Animation.LOOP_LINEAR if (_loop_check.button_pressed or natural) else Animation.LOOP_NONE
	if not anim_player.is_playing() and _loop_check.button_pressed and anim_player.current_animation == current_clip:
		anim_player.play(current_clip)


func _fill_list() -> void:
	for c in _list_box.get_children():
		c.queue_free()
	_clip_buttons.clear()
	var infos: Dictionary = _infos.get(current_set, {})
	for n in get_clip_names():
		var b := Button.new()
		b.toggle_mode = true
		var info: Dictionary = infos.get(n, {})
		b.text = String(n) + ("  ↻" if info.get("loop", false) else "")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 50)
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(play_clip.bind(n))
		_list_box.add_child(b)
		_clip_buttons[n] = b
	_filter()


func _filter() -> void:
	var q := _search.text.strip_edges().to_lower()
	var shown := 0
	for n: StringName in _clip_buttons:
		var vis := q == "" or String(n).to_lower().contains(q)
		_clip_buttons[n].visible = vis
		if vis:
			shown += 1
	_status.text = "%s: %d анимация%s" % [SETS[current_set]["title"], _clip_buttons.size(),
		("" if q == "" else ", табылды %d" % shown)]


func _visible_names() -> Array[StringName]:
	var out: Array[StringName] = []
	for n in get_clip_names():
		var b: Button = _clip_buttons.get(n)
		if b == null or b.visible:
			out.append(n)
	return out


func _find_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_player(c)
		if r != null:
			return r
	return null


func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var r := _find_skeleton(c)
		if r != null:
			return r
	return null


# ------------------------------------------------------------------ camera

func _over_ui(pos: Vector2) -> bool:
	for n in get_tree().get_nodes_in_group("browser_ui"):
		if (n as Control).get_global_rect().has_point(pos):
			return true
	for n in get_tree().get_nodes_in_group("touch_passthrough"):
		if (n as Control).get_global_rect().has_point(pos):
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and not _over_ui(t.position):
			_touches[t.index] = t.position
		else:
			_touches.erase(t.index)
		_pinch_dist = 0.0
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if not _touches.has(d.index):
			return
		_touches[d.index] = d.position
		if _touches.size() >= 2:
			var pts: Array = _touches.values()
			var dist: float = (pts[0] as Vector2).distance_to(pts[1])
			if _pinch_dist > 0.0:
				_dist = clampf(_dist * _pinch_dist / dist, 1.2, 12.0)
			_pinch_dist = dist
		else:
			_yaw -= d.relative.x * 0.3
			_pitch = clampf(_pitch - d.relative.y * 0.3, -80.0, 30.0)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist = maxf(_dist * 0.9, 1.2)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist = minf(_dist * 1.1, 12.0)


func _process(delta: float) -> void:
	if anim_player != null and current_clip != &"" and anim_player.current_animation == current_clip:
		var a := anim_player.get_animation(current_clip)
		_status.text = "%s: %d анимация   уақыт %.2f / %.2f с" % [SETS[current_set]["title"], _clip_buttons.size(), anim_player.current_animation_position, a.length]
	# Камера жамбасқа ілеседі (root motion анимацияларында кейіпкер жылжиды).
	# The camera follows the hips, so root-motion clips stay in view.
	var want := Vector3(0, 1.0, 0)
	if skeleton != null and _hip >= 0:
		var hp := skeleton.global_transform * skeleton.get_bone_global_pose(_hip).origin
		# Жерден шығатын анимацияларда камера төмен түседі. Follow down for clips that rise from the ground.
		want = Vector3(hp.x, minf(1.0, hp.y + 0.6), hp.z)
	_target = _target.lerp(want, clampf(6.0 * delta, 0.0, 1.0))
	var rot := Basis.from_euler(Vector3(deg_to_rad(_pitch), deg_to_rad(_yaw), 0.0))
	_cam.global_position = _target + rot * Vector3(0, 0, _dist)
	_cam.look_at(_target, Vector3.UP)
