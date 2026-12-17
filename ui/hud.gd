extends CanvasLayer
## Экрандағы мәлімет: күй, жылдамдық, соңғы кедергінің өлшемі. F1 жасырады.
## Debug HUD: state, speed, last traversal check. F1 toggles.

@export var player_path: NodePath

var _label: Label
var _player: LabPlayer
var _help_btn: Button
## Көмек мәтіні (басқару тізімі) әдепкіде жасырын, «?» батырмасы не F1 ашады.
## The controls help is hidden by default; the "?" button or F1 shows it.
var show_help := false


func _ready() -> void:
	_player = get_node_or_null(player_path) as LabPlayer
	_help_btn = Button.new()
	_help_btn.name = "Help"
	_help_btn.text = "?"
	_help_btn.position = Vector2(12, 10)
	_help_btn.custom_minimum_size = Vector2(56, 56)
	_help_btn.add_theme_font_size_override("font_size", 26)
	_help_btn.focus_mode = Control.FOCUS_NONE
	_help_btn.add_to_group("touch_passthrough")
	_help_btn.pressed.connect(func() -> void: show_help = not show_help)
	add_child(_help_btn)
	_label = Label.new()
	_label.position = Vector2(80, 12)
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	add_child(_label)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_debug"):
		show_help = not show_help


func _process(_delta: float) -> void:
	if _player == null:
		return
	var names := {
		"move": "Қозғалыс", "jump": "Секіру", "jumpstand": "Тұрып секіру", "fall": "Құлау",
		"land": "Ауыр қону", "landsoft": "Жеңіл қону", "hang": "Жиекке асылу", "ledgeclimb": "Жиектен шығу", "wallrun": "Қабырғаны басып шығу", "swim": "Жүзу", "ladder": "Баспалдаққа өрмелеу", "roll": "Домалау", "crouch": "Отыру", "slide": "Сырғу", "slideexit": "Сырғудан тұру",
		"vault": "Секіріп өту (vault)", "mantle": "Үстіне шығу (mantle)",
		"ragdoll": "Құлады (рэгдолл)", "getup": "Тұрып жатыр",
		"attack1": "Соққы 1 (jab)", "attack2": "Соққы 2 (cross)", "attack3": "Соққы 3 (hook)",
		"sword1": "Қылыш 1", "sword2": "Қылыш 2", "sword3": "Қылыш 3 (айналып шабу)", "emote": "Анимация",
	}
	var text := "Күй: %s\nЖылдамдық: %.1f м/с" % [names.get(String(_player.state), String(_player.state)), _player.get_speed()]
	if _player.get_emote() != &"":
		text += "\nАнимация: " + String(_player.get_emote()).trim_prefix("lib/")
	if not show_help:
		_label.text = text
		return
	var info: Dictionary = _player.traversal.get_last_info()
	if not info.is_empty():
		var depth: float = info.get("depth", -1.0)
		text += "\nСоңғы кедергі: биіктігі %.2f м, қалыңдығы %s" % [info.get("height", 0.0), ("%.1f м" % depth) if depth > 0.0 else "ұзын"]
	text += "\n\nWASD / джойстик: жүру   Shift: баяу жүру   Ctrl / джойстикті сақинадан әрі тарту: sprint\nSpace / ▲ батырма: секіру, кедергі алдында өту, жиекке асылу\nC / ▼ батырма: отыру, жүгіріп келе жатып басса сырғу\nF / жұлдыз батырма: соққы (соққы біте бергенде тағы басса - 3 соққылық комбо), тапаншамен - ату\nҚаруды жерден ал (қылыш, тапанша)   Q / «Қару»: ауыстыру   X / «Тастау»: қаруды жерге тастау   R / «Оқтау»: тапаншаны оқтау\nE / «Анимациялар»: 101 анимацияның кез келгенін кейіпкерге ойнату\nG / «Оқ ату»: кейіпкерге оқ тиіп құлайды   V: жеңіл соққы (шайқалады)   B / «Жарылыс»: жарылыс\nҚұлағанда: біраздан соң өзі тұрады, Space / ▲ басса бірден тұрады\nАсылып тұрғанда: ▲ үстіне шығу, оңға-солға жылжу, артқа тарту немесе ▼ түсу\nЖүгіріп келіп биік қабырғаға ▲: табанмен басып, жиекті ұстап шығу\nСуда: жүру - жүзу, C / ▼ ұстап тұрса - сүңгу, жиекке қарап ▲ - судан шығу\nБаспалдаққа қарай жүрсең - өрмелейсің, кері тартсаң - түсесің, ▲ - секіріп түсу\nТышқанның оң батырмасы / экранды сүйреу: камера"
	_label.text = text
