extends Control
## Type Kazakh text in any script; the three boxes show it in Cyrillic,
## Latin (2021) and Tote. Use a font with Kazakh Cyrillic and Arabic letters.

@onready var input: TextEdit = $VBox/Input
@onready var cyr: Label = $VBox/Cyr
@onready var lat: Label = $VBox/Lat
@onready var tote: Label = $VBox/Tote


func _ready() -> void:
	input.text_changed.connect(_update)
	input.text = "Қазақ тілі – біздің ана тіліміз."
	_update()


func _update() -> void:
	var src := KazAlipbi.detect_script(input.text)
	if src == "":
		src = "cyr"
	cyr.text = KazAlipbi.convert_text(input.text, src, "cyr")
	lat.text = KazAlipbi.convert_text(input.text, src, "lat")
	tote.text = KazAlipbi.convert_text(input.text, src, "tote")
