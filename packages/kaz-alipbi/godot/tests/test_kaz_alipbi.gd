extends SceneTree
## Run: godot --headless --path godot -s res://tests/test_kaz_alipbi.gd
## Checks KazAlipbi against the shared vectors (same file as the Python tests).

var passed := 0
var failed := 0


func _init() -> void:
	var file := FileAccess.open("res://tests/vectors.json", FileAccess.READ)
	if file == null:
		print("cannot open res://tests/vectors.json")
		quit(2)
		return
	var v: Dictionary = JSON.parse_string(file.get_as_text())
	for case in v["cyr_to_lat"]:
		check("cyr_to_lat", KazAlipbi.cyr_to_lat(case[0]), case[1])
	for case in v["lat_to_cyr"]:
		check("lat_to_cyr", KazAlipbi.lat_to_cyr(case[0]), case[1])
	for case in v["cyr_to_tote"]:
		check("cyr_to_tote", KazAlipbi.cyr_to_tote(case[0]), case[1])
	for case in v["tote_to_cyr"]:
		check("tote_to_cyr", KazAlipbi.tote_to_cyr(case[0]), case[1])
	for case in v["detect"]:
		check("detect", KazAlipbi.detect_script(case[0]), case[1])
	for word in v["roundtrip_words"]:
		var lat := KazAlipbi.cyr_to_lat(word)
		check("rt lat " + word, KazAlipbi.lat_to_cyr(lat), word)
		check("rt tote " + word, KazAlipbi.tote_to_cyr(KazAlipbi.cyr_to_tote(word), false), word)
		check("rt lat-tote " + word, KazAlipbi.tote_to_lat(KazAlipbi.lat_to_tote(lat), false), lat)
	for text in v["roundtrip_sentences"]:
		check("rt sentence", KazAlipbi.lat_to_cyr(KazAlipbi.cyr_to_lat(text)), text)
		var up: String = KazAlipbi._cyr_upper(text)
		check("rt upper", KazAlipbi.lat_to_cyr(KazAlipbi.cyr_to_lat(up)), up)
		var back := KazAlipbi.tote_to_cyr(KazAlipbi.cyr_to_tote(text), false)
		check("rt tote sentence", back, KazAlipbi._cyr_lower(text))
	check("sentence_case off", KazAlipbi.tote_to_cyr("قازاق. ٴبىز", false), "қазақ. біз")
	check("sentence_case on", KazAlipbi.tote_to_cyr("قازاق. ٴبىز"), "Қазақ. Біз")
	check("convert", KazAlipbi.convert_text("Қазақ", "cyr", "lat"), "Qazaq")
	check("convert auto", KazAlipbi.convert_text("Qazaq", "auto", "tote"), "قازاق")
	check("convert auto tote", KazAlipbi.convert_text("قازاق", "auto", "lat"), "Qazaq")
	check("decomposed", KazAlipbi.lat_to_cyr("Äke"), "Әке")
	check("exception before", KazAlipbi.tote_to_cyr("كوفە"), "Көфе")
	KazAlipbi.add_tote_exception("Кофе")
	check("exception after", KazAlipbi.tote_to_cyr("كوفەنى"), "Кофені")
	print("KazAlipbi tests: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func check(name: String, got: String, expected: String) -> void:
	if got == expected:
		passed += 1
	else:
		failed += 1
		print("FAIL %s: got [%s] expected [%s]" % [name, got, expected])
