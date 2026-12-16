extends CanvasLayer
## Экрандағы мәлімет: күй, жылдамдық, соңғы кедергінің өлшемі. F1 жасырады.
## Debug HUD: state, speed, last traversal check. F1 toggles.

@export var player_path: NodePath

var _label: Label
var _player: LabPlayer


func _ready() -> void:
	_player = get_node_or_null(player_path) as LabPlayer
	_label = Label.new()
	_label.position = Vector2(16, 12)
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	add_child(_label)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_debug"):
		visible = not visible


func _process(_delta: float) -> void:
	if _player == null:
		return
	var names := {
		"move": "Қозғалыс", "jump": "Секіру", "jumpstand": "Тұрып секіру", "fall": "Құлау",
		"land": "Ауыр қону", "landsoft": "Жеңіл қону", "hang": "Жиекке асылу", "ledgeclimb": "Жиектен шығу", "roll": "Домалау", "crouch": "Отыру", "slide": "Сырғу", "slideexit": "Сырғудан тұру",
		"vault": "Секіріп өту (vault)", "mantle": "Үстіне шығу (mantle)",
		"ragdoll": "Құлады (рэгдолл)", "getup": "Тұрып жатыр",
		"attack1": "Соққы 1 (jab)", "attack2": "Соққы 2 (cross)", "attack3": "Соққы 3 (hook)",
	}
	var text := "Күй: %s\nЖылдамдық: %.1f м/с" % [names.get(String(_player.state), String(_player.state)), _player.get_speed()]
	var info: Dictionary = _player.traversal.get_last_info()
	if not info.is_empty():
		var depth: float = info.get("depth", -1.0)
		text += "\nСоңғы кедергі: биіктігі %.2f м, қалыңдығы %s" % [info.get("height", 0.0), ("%.1f м" % depth) if depth > 0.0 else "ұзын"]
	text += "\n\nWASD / джойстик: жүру   Shift: баяу жүру   Ctrl / джойстикті сақинадан әрі тарту: sprint\nSpace / ▲ батырма: секіру, кедергі алдында өту, жиекке асылу\nC / ▼ батырма: отыру, жүгіріп келе жатып басса сырғу\nF / жұлдыз батырма: соққы (соққы біте бергенде тағы басса - 3 соққылық комбо)\nG / «Оқ ату»: кейіпкерге оқ тиіп құлайды   V: жеңіл соққы (шайқалады)   B / «Жарылыс»: жарылыс\nҚұлағанда: біраздан соң өзі тұрады, Space / ▲ басса бірден тұрады\nАсылып тұрғанда: ▲ үстіне шығу, оңға-солға жылжу, артқа тарту немесе ▼ түсу\nТышқанның оң батырмасы / экранды сүйреу: камера"
	_label.text = text
