extends Control
## Demo for Kazakh Fonts: every font, every Kazakh letter, a typing box and a
## self-test that checks each font really contains the letters.

const KZ = preload("res://addons/kazakh_fonts/kazakh_fonts.gd")

const SAMPLE_CYRILLIC := "Әсем Ұлжан бүгін Өскеменнен оралып, үйге ыстық бауырсақ әкелді. Нұрғали ағасы жаңа жиһаз алып, «Рақмет, қарындасым!» деді."
const SAMPLE_LATIN := "Äsem Ūljan bügın Öskemennen oralyp, üige ystyq bauyrsaq äkeldı. Nūrğali ağasy jaña jihaz aldy."
const SAMPLE_TOTE := "قازاق ٴتىلى"
const SAMPLE_MISC := "Бағасы: 1 250 ₸ · №7 ойыншы · «Ойын басталды!» — 3…2…1"

const FAMILIES := [
	["Noto Sans", KZ.Style.SANS, KZ.Style.SANS_BOLD],
	["Noto Serif", KZ.Style.SERIF, KZ.Style.SERIF_BOLD],
	["Montserrat", KZ.Style.DISPLAY, KZ.Style.DISPLAY_BOLD],
	["JetBrains Mono", KZ.Style.MONO, KZ.Style.MONO],
]

var _preview_labels: Array[Label] = []
var _size_value := 24
var _input: LineEdit


func _ready() -> void:
	theme = KZ.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("1d2330")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	root.add_child(_label("Қазақ қаріптері · Godot 4", "KzTitle"))
	root.add_child(_label("Ә Ғ Қ Ң Ө Ұ Ү Һ І — Bala Kod · Kazakh Fonts v" + KZ.VERSION, "KzSubtitle"))

	var tabs := TabContainer.new()
	tabs.name = "Tabs"
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(tabs)

	for fam in FAMILIES:
		var page := _font_page(fam[0], fam[1], fam[2])
		tabs.add_child(page)
		tabs.set_tab_title(tabs.get_tab_count() - 1, fam[0])

	tabs.add_child(_typing_page())
	tabs.set_tab_title(tabs.get_tab_count() - 1, "Жазып көр")

	tabs.add_child(_self_test_page())
	tabs.set_tab_title(tabs.get_tab_count() - 1, "Тексеру")


func _label(text: String, variation: String = "", autowrap := true) -> Label:
	var l := Label.new()
	l.text = text
	if variation != "":
		l.theme_type_variation = variation
	if autowrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _font_page(title: String, regular: int, bold: int) -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = title.replace(" ", "")
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	scroll.add_child(box)

	var big := _label(KZ.KAZAKH_SPECIAL_UPPER + "  " + KZ.KAZAKH_SPECIAL_LOWER)
	KZ.apply_to(big, bold, 44)
	box.add_child(big)

	for text in [KZ.KAZAKH_ALPHABET_UPPER, KZ.KAZAKH_ALPHABET_LOWER, SAMPLE_CYRILLIC]:
		var l := _label(text)
		KZ.apply_to(l, regular, 22)
		box.add_child(l)

	var latin := _label("Latın 2021: " + SAMPLE_LATIN)
	KZ.apply_to(latin, regular, 20)
	box.add_child(latin)

	var tote := _label("Төте: " + SAMPLE_TOTE)
	KZ.apply_to(tote, regular, 26)
	box.add_child(tote)

	var misc := _label(SAMPLE_MISC)
	KZ.apply_to(misc, bold, 20)
	box.add_child(misc)

	var btn := Button.new()
	btn.text = "Ойынды бастау · Баптаулар · Шығу"
	btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	KZ.apply_to(btn, bold, 20)
	box.add_child(btn)
	return scroll


func _typing_page() -> Control:
	var box := VBoxContainer.new()
	box.name = "Typing"
	box.add_theme_constant_override("separation", 10)
	box.add_child(_label("Өз мәтініңізді жазыңыз:"))

	_input = LineEdit.new()
	_input.name = "Input"
	_input.text = "Сәлем, әлем! Қазақша ойын жасаймыз."
	_input.text_changed.connect(_on_text_changed)
	box.add_child(_input)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.add_child(_label("Өлшемі:", "", false))
	var slider := HSlider.new()
	slider.name = "Size"
	slider.min_value = 12
	slider.max_value = 64
	slider.value = _size_value
	slider.custom_minimum_size.x = 320
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(_on_size_changed)
	row.add_child(slider)
	box.add_child(row)

	for fam in FAMILIES:
		var l := _label("")
		l.set_meta("style", fam[1])
		box.add_child(_label(fam[0], "KzCaption"))
		box.add_child(l)
		_preview_labels.append(l)
	_refresh_previews()
	return box


func _on_text_changed(_t: String) -> void:
	_refresh_previews()


func _on_size_changed(v: float) -> void:
	_size_value = int(v)
	_refresh_previews()


func _refresh_previews() -> void:
	for l in _preview_labels:
		l.text = _input.text
		KZ.apply_to(l, l.get_meta("style"), _size_value)


func _self_test_page() -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "SelfTest"
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	var results := run_self_test()
	for line in results["lines"]:
		var l := _label(line, "KzMono")
		var ok: bool = not line.contains("✗")
		l.add_theme_color_override("font_color", Color("8fe388") if ok else Color("ff8080"))
		box.add_child(l)
	var summary := "Барлық қаріп барлық әріпті көрсетеді." if results["ok"] else "Кейбір әріптер жоқ!"
	box.add_child(_label(summary, "KzHeader"))
	box.add_child(_label("kz_upper(\"әғқңөұүһі\") = " + KZ.kz_upper("әғқңөұүһі")))
	box.add_child(_label("Godot-тың өз қарпінде (ThemeDB.fallback_font) жоқ таңбалар: " + _default_font_report(), "KzCaption"))
	return scroll


func _default_font_report() -> String:
	var all := KZ.KAZAKH_ALPHABET_UPPER + KZ.KAZAKH_ALPHABET_LOWER + KZ.KAZAKH_LATIN_2021 + KZ.KAZAKH_TOTE + KZ.KAZAKH_PUNCTUATION
	var miss := KZ.missing_chars(ThemeDB.fallback_font, all)
	if miss.is_empty():
		return "жоқ, бәрі бар"
	var spaced := PackedStringArray()
	for c in miss:
		spaced.append(c)
	return " ".join(spaced)


## Checks every shipped font against every character set.
## Returns {"ok": bool, "lines": Array[String]} and is also used by tests.
static func run_self_test() -> Dictionary:
	var sets := {
		"Кирилл": KZ.KAZAKH_ALPHABET_UPPER + KZ.KAZAKH_ALPHABET_LOWER,
		"Latın": KZ.KAZAKH_LATIN_2021,
		"Төте": KZ.KAZAKH_TOTE,
		"Белгілер": KZ.KAZAKH_PUNCTUATION,
	}
	var ok := true
	var lines: Array[String] = []
	for style in KZ.Style.values():
		var font := KZ.get_font(style)
		var style_name: String = KZ.Style.keys()[style]
		var parts: Array[String] = []
		for set_name in sets:
			var miss := KZ.missing_chars(font, sets[set_name])
			if miss.is_empty():
				parts.append(set_name + " ✓")
			else:
				ok = false
				parts.append(set_name + " ✗ " + miss)
		lines.append(style_name.rpad(17) + " " + "  ".join(PackedStringArray(parts)))
	return {"ok": ok, "lines": lines}
