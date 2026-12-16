extends Node
## Automated tests for Kazakh Fonts. Run from the project folder:
##   godot --headless res://tests/test_runner.tscn
## Exit code 0 = all tests passed, 1 = something failed.

const KZ = preload("res://addons/kazakh_fonts/kazakh_fonts.gd")
const DEMO_SCENE := "res://addons/kazakh_fonts/demo/demo.tscn"
const DEMO_SCRIPT = preload("res://addons/kazakh_fonts/demo/demo.gd")

var _passed := 0
var _failed := 0


func check(cond: bool, what: String) -> void:
	if cond:
		_passed += 1
		print("  PASS  ", what)
	else:
		_failed += 1
		printerr("  FAIL  ", what)


func info(what: String) -> void:
	print("  INFO  ", what)


func _ready() -> void:
	print("Kazakh Fonts tests on Godot ", Engine.get_version_info()["string"])
	_test_resources()
	_test_coverage()
	_test_shaping()
	_test_theme()
	_test_api()
	_test_autoload()
	await _test_demo()
	_test_info()
	print("RESULT: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _test_resources() -> void:
	print("[1] Resources load")
	for style in KZ.Style.values():
		var f := KZ.get_font(style)
		check(f is FontVariation and f.base_font is FontFile, "font %s loads as FontVariation" % KZ.Style.keys()[style])
	check(KZ.get_theme() is Theme, "theme loads")
	check(ResourceLoader.exists(DEMO_SCENE), "demo scene exists")


func _test_coverage() -> void:
	print("[2] Glyph coverage (has_char, including fallbacks)")
	var all := KZ.KAZAKH_ALPHABET_UPPER + KZ.KAZAKH_ALPHABET_LOWER
	check(KZ.KAZAKH_ALPHABET_UPPER.length() == 42 and KZ.KAZAKH_ALPHABET_LOWER.length() == 42, "alphabet constants have 42 letters")
	for style in KZ.Style.values():
		var f := KZ.get_font(style)
		var n: String = KZ.Style.keys()[style]
		check(KZ.missing_chars(f, all).is_empty(), n + ": Kazakh Cyrillic " + KZ.missing_chars(f, all))
		check(KZ.missing_chars(f.base_font, all).is_empty(), n + ": Kazakh Cyrillic in the main font itself (no fallback)")
		check(KZ.missing_chars(f, KZ.KAZAKH_LATIN_2021).is_empty(), n + ": Kazakh Latin 2021 " + KZ.missing_chars(f, KZ.KAZAKH_LATIN_2021))
		check(KZ.missing_chars(f, KZ.KAZAKH_TOTE).is_empty(), n + ": Tote " + KZ.missing_chars(f, KZ.KAZAKH_TOTE))
		check(KZ.missing_chars(f, KZ.KAZAKH_PUNCTUATION).is_empty(), n + ": punctuation and ₸ " + KZ.missing_chars(f, KZ.KAZAKH_PUNCTUATION))
	var res: Dictionary = DEMO_SCRIPT.run_self_test()
	check(res["ok"], "demo self-test reports all fonts OK")
	var sample: String = DEMO_SCRIPT.SAMPLE_CYRILLIC.to_lower()
	var lacking := ""
	for c in KZ.KAZAKH_SPECIAL_LOWER:
		if not sample.contains(c):
			lacking += c
	check(lacking.is_empty(), "demo sample sentence uses all 9 special letters " + lacking)


## Shapes real text with the text server and checks that no glyph is missing
## (index 0 = the "tofu" box) and that every glyph comes from our own fonts,
## not from a system font.
func _test_shaping() -> void:
	print("[3] Text shaping (real glyphs, no tofu, no system fonts)")
	var ts := TextServerManager.get_primary_interface()
	info("text server: " + ts.get_name())
	var texts := {
		"cyrillic": DEMO_SCRIPT.SAMPLE_CYRILLIC + " " + KZ.KAZAKH_ALPHABET_UPPER,
		"latin": DEMO_SCRIPT.SAMPLE_LATIN,
		"tote": DEMO_SCRIPT.SAMPLE_TOTE,
		"misc": DEMO_SCRIPT.SAMPLE_MISC,
	}
	for style in KZ.Style.values():
		var f := KZ.get_font(style)
		var own := f.get_rids()
		var n: String = KZ.Style.keys()[style]
		for key in texts:
			var line := TextLine.new()
			line.add_string(texts[key], f, 24)
			var glyphs: Array = ts.shaped_text_get_glyphs(line.get_rid())
			var bad := 0
			var foreign := 0
			for g in glyphs:
				var is_space := false
				var start: int = g["start"]
				if start >= 0 and start < texts[key].length():
					is_space = texts[key][start].strip_edges().is_empty()
				if is_space:
					continue
				if int(g["index"]) == 0:
					bad += 1
				elif not own.has(g["font_rid"]):
					foreign += 1
			check(glyphs.size() > 0 and bad == 0 and foreign == 0,
				"%s / %s: %d glyphs, missing %d, from other fonts %d" % [n, key, glyphs.size(), bad, foreign])
			if key == "tote" and ts.has_feature(TextServer.FEATURE_BIDI_LAYOUT):
				var rtl := 0
				var letters := 0
				for g in glyphs:
					var st: int = g["start"]
					if int(g["count"]) > 0 and st >= 0 and st < texts[key].length() and not texts[key][st].strip_edges().is_empty():
						letters += 1
						if int(g["flags"]) & TextServer.GRAPHEME_IS_RTL:
							rtl += 1
				check(letters > 0 and rtl == letters, "%s / tote is laid out right-to-left (%d of %d glyphs)" % [n, rtl, letters])


func _test_theme() -> void:
	print("[4] Theme")
	var t := KZ.get_theme()
	check(t.default_font == KZ.get_font(KZ.Style.SANS), "default font is Noto Sans (kz_sans)")
	check(t.default_font_size == 18, "default font size 18")
	for v in ["KzTitle", "KzSubtitle", "KzHeader", "KzBody", "KzCaption", "KzSerif", "KzSerifBold", "KzMono"]:
		check(t.get_type_variation_base(v) == &"Label" and t.has_font("font", v) and t.has_font_size("font_size", v), "variation " + v)
	for slot in ["normal_font", "bold_font", "italics_font", "bold_italics_font", "mono_font"]:
		check(t.has_font(slot, "RichTextLabel"), "RichTextLabel " + slot)
	check(t.get_font("bold_font", "RichTextLabel") == KZ.get_font(KZ.Style.SANS_BOLD), "RichTextLabel bold uses Noto Sans Bold")
	check(t.has_font("font", "CodeEdit"), "CodeEdit uses mono font")
	var holder := Control.new()
	holder.theme = t
	var l := Label.new()
	holder.add_child(l)
	add_child(holder)
	l.text = "Қазақ"
	check(l.get_theme_font("font") == KZ.get_font(KZ.Style.SANS), "a plain Label under the theme gets Noto Sans")
	l.theme_type_variation = &"KzTitle"
	check(l.get_theme_font("font") == KZ.get_font(KZ.Style.DISPLAY_BOLD) and l.get_theme_font_size("font_size") == 40, "KzTitle variation gives Montserrat Bold 40")
	holder.free()


func _test_api() -> void:
	print("[5] Script API")
	var l := Label.new()
	KZ.apply_to(l, KZ.Style.DISPLAY_BOLD, 33)
	check(l.has_theme_font_override("font") and l.get_theme_font_size("font_size") == 33, "apply_to(Label)")
	var r := RichTextLabel.new()
	KZ.apply_to(r, KZ.Style.SERIF, 21)
	check(r.has_theme_font_override("normal_font") and r.get_theme_font_size("normal_font_size") == 21, "apply_to(RichTextLabel)")
	var b := Button.new()
	KZ.apply_to(b, KZ.Style.MONO)
	check(b.has_theme_font_override("font") and not b.has_theme_font_size_override("font_size"), "apply_to(Button) without size")
	KZ.apply_to(null)
	check(true, "apply_to(null) does not crash")
	check(KZ.kz_upper("әғқңөұүһі") == "ӘҒҚҢӨҰҮҺІ", "kz_upper special letters")
	check(KZ.kz_lower("ӘҒҚҢӨҰҮҺІ") == "әғқңөұүһі", "kz_lower special letters")
	check(KZ.kz_upper("сәлем, әлем! hello") == "СӘЛЕМ, ӘЛЕМ! HELLO", "kz_upper mixed text")
	check(KZ.kz_latin_upper("qazaq tılı, İnju, iri") == "QAZAQ TILI, İNJU, İRİ", "kz_latin_upper (i → İ, ı → I)")
	check(KZ.kz_latin_lower("QAZAQ TILI, İRİ") == "qazaq tılı, iri", "kz_latin_lower (I → ı, İ → i)")
	check(KZ.supports_kazakh(KZ.get_font()), "supports_kazakh(kz_sans)")
	var tote_only: Font = KZ.get_font().fallbacks[0]
	check(not KZ.supports_kazakh(tote_only), "supports_kazakh(Arabic-only font) is false")
	check(KZ.missing_chars(tote_only, "аә").length() == 2, "missing_chars lists missing letters")
	check(KZ.missing_chars(tote_only, "әәә") == "ә", "missing_chars lists each letter once")
	var w := Window.new()
	KZ.use_in_window(w)
	check(w.theme == KZ.get_theme(), "use_in_window sets the theme")
	w.free()
	l.free()
	r.free()
	b.free()


func _test_autoload() -> void:
	print("[6] Autoload")
	var node := get_node_or_null("/root/KazakhFonts")
	check(node != null, "KazakhFonts autoload exists")
	if node:
		check(node.get_font(KZ.Style.SERIF) == KZ.get_font(KZ.Style.SERIF), "KazakhFonts.get_font() through the autoload")
		check(node.VERSION == KZ.VERSION, "version " + KZ.VERSION)


func _test_demo() -> void:
	print("[7] Demo scene")
	var scene: PackedScene = load(DEMO_SCENE)
	var demo: Control = scene.instantiate()
	add_child(demo)
	for i in 3:
		await get_tree().process_frame
	var tabs: TabContainer = demo.find_child("Tabs", true, false)
	check(tabs != null and tabs.get_tab_count() == 6, "demo has 6 tabs")
	if tabs:
		for i in tabs.get_tab_count():
			tabs.current_tab = i
			await get_tree().process_frame
			check(tabs.get_current_tab_control().is_visible_in_tree(), "tab opens: " + tabs.get_tab_title(i))
	var input: LineEdit = demo.find_child("Input", true, false)
	check(input != null, "typing box exists")
	if input:
		input.text = "Жаңа мәтін ӘҒҚ"
		input.text_changed.emit(input.text)
		var shown := 0
		for l in demo._preview_labels:
			if l.text == "Жаңа мәтін ӘҒҚ":
				shown += 1
		check(shown == 4, "typed text shows in all 4 fonts")
	var slider: HSlider = demo.find_child("Size", true, false)
	if slider:
		slider.value = 40
		var sized := 0
		for l in demo._preview_labels:
			if l.get_theme_font_size("font_size") == 40:
				sized += 1
		check(sized == 4, "size slider changes all 4 previews")
	_check_all_demo_text(demo)
	demo.queue_free()
	await get_tree().process_frame


## Every piece of text on every demo page must draw with real glyphs from
## its own font (no tofu boxes, no borrowed system fonts).
func _check_all_demo_text(demo: Node) -> void:
	var ts := TextServerManager.get_primary_interface()
	var items := []
	for n in demo.find_children("*", "Control", true, false):
		if n is Label or n is Button or n is LineEdit:
			if not str(n.text).is_empty():
				items.append([n.text, n.get_theme_font("font"), str(n.get_path()).get_file()])
		if n is TabContainer:
			for i in n.get_tab_count():
				items.append([n.get_tab_title(i), n.get_theme_font("font"), "tab title"])
	var bad_items := []
	for it in items:
		var text: String = it[0]
		var font: Font = it[1]
		var own := font.get_rids()
		var line := TextLine.new()
		line.add_string(text, font, 20)
		for g in ts.shaped_text_get_glyphs(line.get_rid()):
			var st: int = g["start"]
			if st < 0 or st >= text.length() or text[st].strip_edges().is_empty() or int(g["count"]) == 0:
				continue
			if int(g["index"]) == 0 or not own.has(g["font_rid"]):
				bad_items.append("'%s' in \"%s\"" % [text[st], text.left(40)])
				break
	check(items.size() > 40 and bad_items.is_empty(), "all %d texts on all demo pages draw from their own font %s" % [items.size(), ", ".join(PackedStringArray(bad_items))])


func _test_info() -> void:
	print("[8] Facts about plain Godot (for README, not pass/fail)")
	var all := KZ.KAZAKH_ALPHABET_UPPER + KZ.KAZAKH_ALPHABET_LOWER
	var fb := ThemeDB.fallback_font
	info("Godot built-in font missing: Cyrillic '%s' | Latin 2021 '%s' | Tote '%s' | punctuation '%s'" % [
		KZ.missing_chars(fb, all), KZ.missing_chars(fb, KZ.KAZAKH_LATIN_2021),
		KZ.missing_chars(fb, KZ.KAZAKH_TOTE), KZ.missing_chars(fb, KZ.KAZAKH_PUNCTUATION)])
	info("String.to_lower('QAZAQ TILI') = " + "QAZAQ TILI".to_lower() + "  (Kazakh Latin needs 'qazaq tılı')")
	info("String.to_upper('әғқңөұүһі') = " + "әғқңөұүһі".to_upper())
