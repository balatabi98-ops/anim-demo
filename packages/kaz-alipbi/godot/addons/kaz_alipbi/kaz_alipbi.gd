class_name KazAlipbi
extends RefCounted
## Kazakh script converter: Cyrillic <-> Latin (2021) <-> Tote (Arabic-based).
##
## Same rules as the Python package `kaz_alipbi`; both are checked against
## tests/vectors.json. All functions are static:
## [codeblock]
## KazAlipbi.cyr_to_lat("Қазақстан")   # "Qazaqstan"
## KazAlipbi.cyr_to_tote("Әліпби")     # "ٴالىپبي"
## KazAlipbi.convert_text("Qazaq", "auto", "cyr")
## [/codeblock]

const VERSION := "0.1.0"
const SCRIPTS := ["cyr", "lat", "tote"]

const CYR_LOWER := "аәбвгғдеёжзийкқлмнңоөпрстуұүфхһцчшщъыіьэюя"
const CYR_UPPER := "АӘБВГҒДЕЁЖЗИЙКҚЛМНҢОӨПРСТУҰҮФХҺЦЧШЩЪЫІЬЭЮЯ"
# Turkic casing: І = I/ı (dotless), И/Й = İ/i (dotted)
const LAT_LOWER := "abcdefghijklmnopqrstuvwxyzäğñöşūüıçŋǵ"
const LAT_UPPER := "ABCDEFGHİJKLMNOPQRSTUVWXYZÄĞÑÖŞŪÜIÇŊǴ"

const C2L := {
	"а": "a", "ә": "ä", "б": "b", "в": "v", "г": "g", "ғ": "ğ", "д": "d",
	"е": "e", "ё": "io", "ж": "j", "з": "z", "и": "i", "й": "i", "к": "k",
	"қ": "q", "л": "l", "м": "m", "н": "n", "ң": "ñ", "о": "o", "ө": "ö",
	"п": "p", "р": "r", "с": "s", "т": "t", "у": "u", "ұ": "ū", "ү": "ü",
	"ф": "f", "х": "h", "һ": "h", "ц": "ts", "ч": "tş", "ш": "ş",
	"щ": "ştş", "ъ": "", "ы": "y", "і": "ı", "ь": "", "э": "e", "ю": "iu",
	"я": "ia",
}

const L2C := {
	"a": "а", "ä": "ә", "b": "б", "d": "д", "e": "е", "f": "ф", "g": "г",
	"ğ": "ғ", "h": "х", "ı": "і", "j": "ж", "k": "к", "l": "л", "m": "м",
	"n": "н", "ñ": "ң", "o": "о", "ö": "ө", "p": "п", "q": "қ", "r": "р",
	"s": "с", "ş": "ш", "t": "т", "u": "у", "ū": "ұ", "ü": "ү", "v": "в",
	"y": "ы", "z": "з",
	# aliases from earlier drafts of the alphabet
	"ŋ": "ң", "ǵ": "ғ", "ç": "ч",
}

const LAT_VOWELS_Y := "aäeoöūüyıi"
const LAT_VOWELS_YA := "aäeoöuūüyıi"
const LAT_YA := {"a": "я", "u": "ю", "o": "ё"}
const CYR_YA := {"а": "я", "у": "ю", "о": "ё"}

const LAT_COMPOSE := [
	["I\u0307", "İ"], ["i\u0307", "i"],
	["A\u0308", "Ä"], ["a\u0308", "ä"],
	["O\u0308", "Ö"], ["o\u0308", "ö"],
	["U\u0308", "Ü"], ["u\u0308", "ü"],
	["U\u0304", "Ū"], ["u\u0304", "ū"],
	["G\u0306", "Ğ"], ["g\u0306", "ğ"],
	["N\u0303", "Ñ"], ["n\u0303", "ñ"],
	["S\u0327", "Ş"], ["s\u0327", "ş"],
	["C\u0327", "Ç"], ["c\u0327", "ç"],
]

const HAMZA := "\u0674"  # dәyekshe (high hamza)
const HAMZA_CHARS := "\u0674\u0621"

const C2T := {
	"а": "\u0627", "ә": "\u0627", "б": "\u0628", "в": "\u06C6",
	"г": "\u06AF", "ғ": "\u0639", "д": "\u062F", "е": "\u06D5",
	"ё": "\u064A\u0648", "ж": "\u062C", "з": "\u0632", "и": "\u064A",
	"й": "\u064A", "к": "\u0643", "қ": "\u0642", "л": "\u0644",
	"м": "\u0645", "н": "\u0646", "ң": "\u06AD", "о": "\u0648",
	"ө": "\u0648", "п": "\u067E", "р": "\u0631", "с": "\u0633",
	"т": "\u062A", "у": "\u06CB", "ұ": "\u06C7", "ү": "\u06C7",
	"ф": "\u0641", "х": "\u062D", "һ": "\u06BE", "ц": "\u062A\u0633",
	"ч": "\u0686", "ш": "\u0634", "щ": "\u0634\u0634", "ъ": "",
	"ы": "\u0649", "і": "\u0649", "ь": "", "э": "\u06D5",
	"ю": "\u064A\u06CB", "я": "\u064A\u0627",
}

const T2C := {
	"\u0628": "б", "\u06C6": "в", "\u06AF": "г", "\u0639": "ғ",
	"\u062F": "д", "\u06D5": "е", "\u062C": "ж", "\u0632": "з",
	"\u0643": "к", "\u0642": "қ", "\u0644": "л", "\u0645": "м",
	"\u0646": "н", "\u06AD": "ң", "\u067E": "п", "\u0631": "р",
	"\u0633": "с", "\u062A": "т", "\u06CB": "у", "\u0641": "ф",
	"\u062D": "х", "\u06BE": "һ", "\u0686": "ч", "\u0634": "ш",
}
# ambiguous vowels: [hard, soft]
const T_VOWELS := {
	"\u0627": ["а", "ә"],
	"\u0648": ["о", "ө"],
	"\u06C7": ["ұ", "ү"],
	"\u0649": ["ы", "і"],
}
const T_YEH := "\u064A"
const T_U := "\u06CB"
const T_SOFT_MARKERS := "\u06D5\u0643\u06AF"
const T_HARD_MARKERS := "\u0642\u0639"

const T_ALIASES := {
	"\u0675": "\u0674\u0627",
	"\u0676": "\u0674\u0648",
	"\u0677": "\u0674\u06C7",
	"\u0678": "\u0674\u0649",
	"\u063A": "\u0639",
	"\u06A9": "\u0643",
	"\u0647": "\u06D5",
	"\u06CC": "\u0649",
}
const T_DROP := (
	"\u064B\u064C\u064D\u064E\u064F\u0650\u0651\u0652"
	+ "\u0670\u0640\u200C\u200D\u200E\u200F"
)

const PUNCT_TO_TOTE := {",": "\u060C", "?": "\u061F", ";": "\u061B"}
const PUNCT_FROM_TOTE := {"\u060C": ",", "\u061F": "?", "\u061B": ";", "\u06D4": "."}

const CYR_VOWELS := "аәеёиоөуұүыіэюя"

## Words with mixed vowel harmony that the general Tote rule cannot recover.
## Add your own with [method add_tote_exception].
static var tote_exceptions: Array = ["кітап", "мұғалім", "таңертең"]


# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------
static func _has(chars: String, ch: String) -> bool:
	return ch != "" and chars.find(ch) != -1


static func _is_cyr(ch: String) -> bool:
	return _has(CYR_LOWER, ch) or _has(CYR_UPPER, ch)


static func _is_lat(ch: String) -> bool:
	return _has(LAT_LOWER, ch) or _has(LAT_UPPER, ch)


static func _is_upper(ch: String) -> bool:
	return _has(CYR_UPPER, ch) or _has(LAT_UPPER, ch)


static func _is_digit(ch: String) -> bool:
	return ch != "" and ch >= "0" and ch <= "9"


static func _map_chars(s: String, from_chars: String, to_chars: String) -> String:
	var out := ""
	for i in s.length():
		var c := s[i]
		var idx := from_chars.find(c)
		out += to_chars[idx] if idx != -1 else c
	return out


static func _lat_upper(s: String) -> String:
	return _map_chars(s, LAT_LOWER, LAT_UPPER)


static func _lat_lower(s: String) -> String:
	return _map_chars(s, LAT_UPPER, LAT_LOWER)


static func _cyr_upper(s: String) -> String:
	return _map_chars(s, CYR_LOWER, CYR_UPPER)


static func _cyr_lower(s: String) -> String:
	return _map_chars(s, CYR_UPPER, CYR_LOWER)


static func _char_at(s: String, i: int) -> String:
	if i < 0 or i >= s.length():
		return ""
	return s[i]


static func _is_tote_letter(ch: String) -> bool:
	return T2C.has(ch) or T_VOWELS.has(ch) or ch == T_YEH or _has(HAMZA_CHARS, ch)


# ---------------------------------------------------------------------------
# Cyrillic -> Latin
# ---------------------------------------------------------------------------
## Convert Kazakh Cyrillic text to the 2021 Latin alphabet.
static func cyr_to_lat(text: String) -> String:
	var out := ""
	var n := text.length()
	for i in n:
		var ch := text[i]
		if not _is_cyr(ch):
			out += ch
			continue
		var low := _cyr_lower(ch)
		var lat: String = C2L[low]
		if ch == low or lat == "":
			out += lat
			continue
		if lat.length() == 1:
			out += _lat_upper(lat)
			continue
		var nxt := _char_at(text, i + 1)
		var prv := _char_at(text, i - 1)
		var nxt_letter := _is_cyr(nxt) or _is_lat(nxt)
		if (nxt_letter and _is_upper(nxt)) or (not nxt_letter and prv != "" and _is_upper(prv)):
			out += _lat_upper(lat)
		else:
			out += _lat_upper(lat.substr(0, 1)) + lat.substr(1)
	return out


# ---------------------------------------------------------------------------
# Latin -> Cyrillic
# ---------------------------------------------------------------------------
static func _normalize_latin(text: String) -> String:
	for pair in LAT_COMPOSE:
		text = text.replace(pair[0], pair[1])
	return text


## Convert 2021 Latin Kazakh text to Cyrillic. Letters outside the alphabet
## (c, w, x) are left unchanged.
static func lat_to_cyr(text: String) -> String:
	text = _normalize_latin(text)
	var low := _lat_lower(text)
	var out := ""
	var n := text.length()
	var i := 0
	while i < n:
		var ch := text[i]
		var c := low[i]
		var upper := ch != c
		if c == "ş" and low.substr(i, 3) == "ştş":
			out += "Щ" if upper else "щ"
			i += 3
			continue
		if c == "i":
			var prv := _char_at(low, i - 1)
			var nxt := _char_at(low, i + 1)
			var prv_letter := prv != "" and _is_lat(prv)
			if LAT_YA.has(nxt) and (not prv_letter or _has(LAT_VOWELS_YA, prv)):
				var ya: String = LAT_YA[nxt]
				out += _cyr_upper(ya) if upper else ya
				i += 2
				continue
			var yi := "й" if (prv_letter and _has(LAT_VOWELS_Y, prv)) else "и"
			out += _cyr_upper(yi) if upper else yi
			i += 1
			continue
		if L2C.has(c):
			var cyr: String = L2C[c]
			out += _cyr_upper(cyr) if upper else cyr
		else:
			out += ch
		i += 1
	return out


# ---------------------------------------------------------------------------
# Cyrillic -> Tote
# ---------------------------------------------------------------------------
static func _word_to_tote(word_lower: String) -> String:
	var soft := false
	var blocked := false
	var body := ""
	for k in word_lower.length():
		var c := word_lower[k]
		if _has("әөүі", c):
			soft = true
		if _has("екгэ", c):
			blocked = true
		body += C2T[c]
	if soft and not blocked and body != "":
		return HAMZA + body
	return body


## Convert Kazakh Cyrillic text to Tote. The dәyekshe (ٴ) is written once at
## the start of a soft-vowel word, only when the word has no е, к, г.
static func cyr_to_tote(text: String) -> String:
	var out := ""
	var n := text.length()
	var i := 0
	while i < n:
		var ch := text[i]
		if _is_cyr(ch):
			var j := i
			while j < n and _is_cyr(text[j]):
				j += 1
			out += _word_to_tote(_cyr_lower(text.substr(i, j - i)))
			i = j
			continue
		if PUNCT_TO_TOTE.has(ch):
			if ch == "," and _is_digit(_char_at(text, i - 1)) and _is_digit(_char_at(text, i + 1)):
				out += ch
			else:
				out += PUNCT_TO_TOTE[ch]
		else:
			out += ch
		i += 1
	return out


# ---------------------------------------------------------------------------
# Tote -> Cyrillic
# ---------------------------------------------------------------------------
static func _normalize_tote(text: String) -> String:
	var out := ""
	for i in text.length():
		var ch := text[i]
		if _has(T_DROP, ch):
			continue
		out += T_ALIASES[ch] if T_ALIASES.has(ch) else ch
	return out


static func _vowel_at(letters: String, k: int, word_soft: bool, mixed: bool,
		soft_pos: Array, hard_pos: Array) -> String:
	var pair: Array = T_VOWELS[letters[k]]
	if not mixed:
		return pair[1] if word_soft else pair[0]
	var ds := 1 << 30
	for p in soft_pos:
		ds = mini(ds, absi(k - p))
	var dh := 1 << 30
	for p in hard_pos:
		dh = mini(dh, absi(k - p))
	return pair[0] if dh < ds else pair[1]


static func _decode_letters(letters: String, has_hamza: bool, default_soft: bool,
		prev_cyr: String) -> String:
	var soft_pos := []
	var hard_pos := []
	var n := letters.length()
	for idx in n:
		if _has(T_SOFT_MARKERS, letters[idx]):
			soft_pos.append(idx)
		if _has(T_HARD_MARKERS, letters[idx]):
			hard_pos.append(idx)
	var mixed := false
	var word_soft := default_soft
	if has_hamza:
		word_soft = true
	elif not soft_pos.is_empty() and not hard_pos.is_empty():
		word_soft = true
		mixed = true
	elif not soft_pos.is_empty():
		word_soft = true
	elif not hard_pos.is_empty():
		word_soft = false

	var out := ""
	var prev := prev_cyr
	var k := 0
	while k < n:
		var c := letters[k]
		var cyr := ""
		if T_VOWELS.has(c):
			cyr = _vowel_at(letters, k, word_soft, mixed, soft_pos, hard_pos)
		elif c == T_YEH:
			var nxt := _char_at(letters, k + 1)
			var nxt_cyr := ""
			if T_VOWELS.has(nxt):
				nxt_cyr = _vowel_at(letters, k + 1, word_soft, mixed, soft_pos, hard_pos)
			elif nxt == T_U:
				nxt_cyr = "у"
			if (prev == "" or _has("аәеоөұүыіиу", prev)) and CYR_YA.has(nxt_cyr):
				cyr = CYR_YA[nxt_cyr]
				k += 1
			elif _has("аәеоөұүыіи", prev):
				cyr = "й"
			else:
				cyr = "и"
		else:
			cyr = T2C[c] if T2C.has(c) else c
		out += cyr
		if cyr != "":
			prev = cyr.right(1)
		k += 1
	return out


## Add a word with mixed vowel harmony (e.g. a loanword) so Tote text decodes
## it correctly, together with its suffixes.
static func add_tote_exception(word: String) -> void:
	var w := _cyr_lower(word)
	if not tote_exceptions.has(w):
		tote_exceptions.append(w)


static func _exception_table() -> Array:
	var table := []
	for word in tote_exceptions:
		var key := _word_to_tote(word).replace(HAMZA, "")
		var last_soft := false
		for idx in range(word.length() - 1, -1, -1):
			var c: String = word[idx]
			if _has(CYR_VOWELS, c):
				last_soft = _has("әеөүіэ", c)
				break
		table.append([key, word, last_soft])
	table.sort_custom(func(a, b): return a[0].length() > b[0].length())
	return table


static func _decode_word(word: String, table: Array) -> String:
	var has_hamza := false
	var letters := ""
	for i in word.length():
		var c := word[i]
		if _has(HAMZA_CHARS, c):
			has_hamza = true
		else:
			letters += c
	for entry in table:
		var key: String = entry[0]
		if letters.begins_with(key):
			var cyr: String = entry[1]
			return cyr + _decode_letters(letters.substr(key.length()), false, entry[2], cyr.right(1))
	return _decode_letters(letters, has_hamza, false, "")


static func _sentence_case(text: String) -> String:
	var out := ""
	var cap_next := true
	for i in text.length():
		var ch := text[i]
		if _is_cyr(ch):
			out += _cyr_upper(ch) if cap_next else ch
			cap_next = false
		elif _has(".!?…\n", ch):
			out += ch
			cap_next = true
		elif _is_lat(ch) or _is_digit(ch) or _is_tote_letter(ch):
			out += ch
			cap_next = false
		else:
			out += ch
	return out


## Convert Tote text to Kazakh Cyrillic. Tote has no capitals; with
## sentence_case (default) the first letter of each sentence is capitalised.
static func tote_to_cyr(text: String, sentence_case: bool = true) -> String:
	text = _normalize_tote(text)
	var table := _exception_table()
	var out := ""
	var n := text.length()
	var i := 0
	while i < n:
		var ch := text[i]
		if _is_tote_letter(ch):
			var j := i
			while j < n and _is_tote_letter(text[j]):
				j += 1
			out += _decode_word(text.substr(i, j - i), table)
			i = j
			continue
		out += PUNCT_FROM_TOTE[ch] if PUNCT_FROM_TOTE.has(ch) else ch
		i += 1
	return _sentence_case(out) if sentence_case else out


# ---------------------------------------------------------------------------
# Combined
# ---------------------------------------------------------------------------
## Latin 2021 -> Tote (through Cyrillic).
static func lat_to_tote(text: String) -> String:
	return cyr_to_tote(lat_to_cyr(text))


## Tote -> Latin 2021 (through Cyrillic).
static func tote_to_lat(text: String, sentence_case: bool = true) -> String:
	return cyr_to_lat(tote_to_cyr(text, sentence_case))


## Return "cyr", "lat", "tote" or "" (no Kazakh letters found).
static func detect_script(text: String) -> String:
	var counts := {"cyr": 0, "lat": 0, "tote": 0}
	for i in text.length():
		var ch := text[i]
		if _is_cyr(ch):
			counts["cyr"] += 1
		elif _is_tote_letter(ch) or T_ALIASES.has(ch):
			counts["tote"] += 1
		elif _is_lat(ch):
			counts["lat"] += 1
	var best := ""
	var best_count := 0
	for s in SCRIPTS:
		if counts[s] > best_count:
			best = s
			best_count = counts[s]
	return best


## Convert text from src to dst ("cyr", "lat", "tote"). src may be "auto".
## Returns "" and reports an error for an unknown script name.
static func convert_text(text: String, src: String, dst: String) -> String:
	if src == "auto":
		src = detect_script(text)
		if src == "":
			src = dst
	if not SCRIPTS.has(src) or not SCRIPTS.has(dst):
		push_error("KazAlipbi: script must be one of %s" % [SCRIPTS])
		return ""
	var result := text
	match [src, dst]:
		["cyr", "lat"]:
			result = cyr_to_lat(text)
		["lat", "cyr"]:
			result = lat_to_cyr(text)
		["cyr", "tote"]:
			result = cyr_to_tote(text)
		["tote", "cyr"]:
			result = tote_to_cyr(text)
		["lat", "tote"]:
			result = lat_to_tote(text)
		["tote", "lat"]:
			result = tote_to_lat(text)
	return result
