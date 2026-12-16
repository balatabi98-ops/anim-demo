extends Node
## Kazakh Fonts for Godot 4 (Bala Kod).
##
## Ready-made fonts and a theme that show every Kazakh letter
## (Ә Ғ Қ Ң Ө Ұ Ү Һ І), Kazakh Latin (2021) and Tote (Arabic script).
## The plugin registers this script as the autoload [code]KazakhFonts[/code].
## It also works without the autoload:
## [codeblock]
## const KZ = preload("res://addons/kazakh_fonts/kazakh_fonts.gd")
## $Label.add_theme_font_override("font", KZ.get_font(KZ.Style.DISPLAY_BOLD))
## [/codeblock]

const VERSION := "1.0.0"
const ADDON_DIR := "res://addons/kazakh_fonts"
const THEME_PATH := "res://addons/kazakh_fonts/themes/kazakh_theme.tres"

## Font styles shipped with the pack.
enum Style {
	SANS,             ## Noto Sans: menus, buttons, body text.
	SANS_BOLD,        ## Noto Sans Bold.
	SANS_ITALIC,      ## Noto Sans Italic.
	SANS_BOLD_ITALIC, ## Noto Sans Bold Italic.
	SERIF,            ## Noto Serif: dialogue, stories, books.
	SERIF_BOLD,       ## Noto Serif Bold.
	DISPLAY,          ## Montserrat: titles, logos, big numbers.
	DISPLAY_BOLD,     ## Montserrat Bold.
	MONO,             ## JetBrains Mono: consoles, code, tables.
}

const _FONT_PATHS := {
	Style.SANS: "res://addons/kazakh_fonts/resources/kz_sans.tres",
	Style.SANS_BOLD: "res://addons/kazakh_fonts/resources/kz_sans_bold.tres",
	Style.SANS_ITALIC: "res://addons/kazakh_fonts/resources/kz_sans_italic.tres",
	Style.SANS_BOLD_ITALIC: "res://addons/kazakh_fonts/resources/kz_sans_bold_italic.tres",
	Style.SERIF: "res://addons/kazakh_fonts/resources/kz_serif.tres",
	Style.SERIF_BOLD: "res://addons/kazakh_fonts/resources/kz_serif_bold.tres",
	Style.DISPLAY: "res://addons/kazakh_fonts/resources/kz_display.tres",
	Style.DISPLAY_BOLD: "res://addons/kazakh_fonts/resources/kz_display_bold.tres",
	Style.MONO: "res://addons/kazakh_fonts/resources/kz_mono.tres",
}

## The nine letters of the Kazakh Cyrillic alphabet that Russian fonts often lack.
const KAZAKH_SPECIAL_UPPER := "ӘҒҚҢӨҰҮҺІ"
const KAZAKH_SPECIAL_LOWER := "әғқңөұүһі"
## The full Kazakh Cyrillic alphabet (42 letters).
const KAZAKH_ALPHABET_UPPER := "АӘБВГҒДЕЁЖЗИЙКҚЛМНҢОӨПРСТУҰҮФХҺЦЧШЩЪЫІЬЭЮЯ"
const KAZAKH_ALPHABET_LOWER := "аәбвгғдеёжзийкқлмнңоөпрстуұүфхһцчшщъыіьэюя"
## Kazakh Latin alphabet (2021).
const KAZAKH_LATIN_2021 := "AaÄäBbDdEeFfGgĞğHhIıİiJjKkLlMmNnÑñOoÖöPpQqRrSsŞşTtUuŪūÜüVvYyZz"
## Tote (Kazakh Arabic script) letters.
const KAZAKH_TOTE := "ابپتجحدرزسشعغفقكگڭلمنوۇۋۆۉەيىھٴ"
## Common punctuation and the tenge sign.
const KAZAKH_PUNCTUATION := "«»—–№…“”₸"

# Explicit Kazakh lower/upper pairs, so case mapping never depends on the engine's Unicode tables.
const _UPPER := "ӘҒҚҢӨҰҮҺІАБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ"
const _LOWER := "әғқңөұүһіабвгдеёжзийклмнопрстуфхцчшщъыьэюя"

static var _cache := {}


## Returns the font for [param style]. Fonts are loaded once and cached.
static func get_font(style: int = Style.SANS) -> Font:
	if not _FONT_PATHS.has(style):
		push_error("KazakhFonts: unknown style %d" % style)
		style = Style.SANS
	if not _cache.has(style):
		_cache[style] = load(_FONT_PATHS[style])
	return _cache[style]


## Returns the ready theme (Noto Sans 18 px plus Kz* label variations).
static func get_theme() -> Theme:
	return load(THEME_PATH) as Theme


## Sets the font (and size, if [param size] > 0) on one control.
## Works for Label, Button, LineEdit, TextEdit and RichTextLabel.
static func apply_to(control: Control, style: int = Style.SANS, size: int = -1) -> void:
	if control == null:
		return
	var font := get_font(style)
	if control is RichTextLabel:
		control.add_theme_font_override("normal_font", font)
		if size > 0:
			control.add_theme_font_size_override("normal_font_size", size)
	else:
		control.add_theme_font_override("font", font)
		if size > 0:
			control.add_theme_font_size_override("font_size", size)


## Applies the Kazakh theme to a whole window at runtime
## (by default the main window), so every control below it uses it.
static func use_in_window(window: Window) -> void:
	if window:
		window.theme = get_theme()


## Characters of [param text] that [param font] (with its fallbacks) cannot draw.
## Useful to check your own fonts: [code]KazakhFonts.missing_chars(my_font)[/code].
static func missing_chars(font: Font, text: String = "") -> String:
	if text.is_empty():
		text = KAZAKH_ALPHABET_UPPER + KAZAKH_ALPHABET_LOWER
	var missing := ""
	for i in text.length():
		var c := text[i]
		if c.strip_edges().is_empty():
			continue
		if not font.has_char(text.unicode_at(i)) and not missing.contains(c):
			missing += c
	return missing


## True when [param font] can draw every letter of the Kazakh Cyrillic alphabet.
static func supports_kazakh(font: Font) -> bool:
	return missing_chars(font).is_empty()


## Upper case that is always correct for Kazakh letters (ә → Ә, і → І ...).
static func kz_upper(text: String) -> String:
	return _map_case(text, _LOWER, _UPPER).to_upper()


## Lower case that is always correct for Kazakh letters (Ә → ә, І → і ...).
## Note: Latin "I" becomes "i"; for Kazakh Latin use [method kz_latin_lower].
static func kz_lower(text: String) -> String:
	return _map_case(text, _UPPER, _LOWER).to_lower()


## Lower case for Kazakh Latin (2021): I → ı, İ → i.
static func kz_latin_lower(text: String) -> String:
	return kz_lower(text.replace("I", "ı").replace("İ", "i"))


## Upper case for Kazakh Latin (2021): i → İ, ı → I.
static func kz_latin_upper(text: String) -> String:
	return kz_upper(text.replace("i", "İ").replace("ı", "I"))


static func _map_case(text: String, from: String, to: String) -> String:
	var out := ""
	for i in text.length():
		var c := text[i]
		var idx := from.find(c)
		out += to[idx] if idx >= 0 else c
	return out
