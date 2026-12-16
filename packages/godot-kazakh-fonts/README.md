# Kazakh Fonts for Godot 4 · Godot 4 үшін қазақ қаріптері

*English below.*

Godot 4 ойындары мен қосымшаларына арналған тегін, ашық қаріптер жинағы. Қазақ тілінің барлық 42 әрпін (Ә Ғ Қ Ң Ө Ұ Ү Һ І қоса), латын әліпбиін (2021), төте жазуды және ₸ белгісін дұрыс көрсетеді. Бір батырмамен бүкіл жобаға қосылады.

![Демо: Noto Sans беті](docs/screenshot_sans.png)

![Демо: өзін-өзі тексеру беті](docs/screenshot_selftest.png)

## Не бар

- **9 қаріп стилі:** Noto Sans (кәдімгі, жуан, көлбеу, жуан көлбеу), Noto Serif (кәдімгі, жуан), Montserrat (кәдімгі, жуан), JetBrains Mono.
- **Үш жазу:** кирилл (42 әріп), латын 2021 (Ä Ğ Ñ Ö Ş Ū Ü I ı İ), төте (әр стильге Noto Sans Arabic қосалқы қаріп ретінде қосылған, оңнан солға жазылады).
- **Дайын тақырып (Theme):** барлық батырма, мәзір, мәтін өрісі қазақша қаріппен шығады. Label үшін дайын стильдер: `KzTitle`, `KzSubtitle`, `KzHeader`, `KzBody`, `KzCaption`, `KzSerif`, `KzSerifBold`, `KzMono`.
- **`KazakhFonts` скрипті:** қаріпті бір жолмен қою, кез келген қаріпте қай әріп жоқ екенін тексеру, қазақ латынының бас/кіші әріптерін дұрыс ауыстыру.
- **Демо сахна:** 6 бет, соның ішінде өз мәтініңізді жазып көретін бет және өзін-өзі тексеру беті.
- **Тексерулер:** 151 автоматты тексеру. Godot 4.2.2, 4.3, 4.5.1 және 4.7 нұсқаларында сыналды.

## Орнату

1. Осы репозиторийді жүктеп алыңыз (Code → Download ZIP).
2. `addons/kazakh_fonts` қалтасын өз жобаңыздың `addons/` қалтасына көшіріңіз.
3. Godot-та: **Project → Project Settings → Plugins** → **Kazakh Fonts** жанындағы **Enable** белгісін қойыңыз. Бұл `KazakhFonts` автожүктемесін (autoload) қосады.
4. Бүкіл жобаға қосу үшін: **Project → Tools → Kazakh Fonts: Use as project theme**. Енді жобадағы әр батырма мен мәтін Noto Sans қарпімен, 18 px өлшеммен шығады.

Плагинсіз де болады: **Project Settings → GUI → Theme → Custom** өрісіне `res://addons/kazakh_fonts/themes/kazakh_theme.tres` жолын жазыңыз.

## Қолдану

```gdscript
# Бір Label-ге Montserrat Bold, 40 px
KazakhFonts.apply_to($Title, KazakhFonts.Style.DISPLAY_BOLD, 40)

# Тақырыптағы дайын стиль (инспекторда Theme Type Variation өрісі)
$Title.theme_type_variation = "KzTitle"

# Тек бір терезеге немесе бүкіл ойынға тақырып қою
KazakhFonts.use_in_window(get_tree().root)

# Өз қаріпіңізде қай қазақ әрпі жоқ екенін тексеру
var my_font: Font = load("res://fonts/MyFont.ttf")
print(KazakhFonts.missing_chars(my_font))   # мысалы: "ӘәҢңҺһ"

# Қазақ латыны: I/ı және İ/i дұрыс ауысады
KazakhFonts.kz_latin_lower("QAZAQ TILI")   # "qazaq tılı"  (String.to_lower() "qazaq tili" береді)
```

Автожүктемесіз де қолдануға болады:

```gdscript
const KZ = preload("res://addons/kazakh_fonts/kazakh_fonts.gd")
KZ.apply_to($Label, KZ.Style.SERIF, 22)
```

### Стильдер

| `Style` | Қаріп | Қайда қолданған жөн |
|---|---|---|
| `SANS`, `SANS_BOLD`, `SANS_ITALIC`, `SANS_BOLD_ITALIC` | Noto Sans | мәзір, батырма, негізгі мәтін |
| `SERIF`, `SERIF_BOLD` | Noto Serif | диалог, ертегі, кітап мәтіні |
| `DISPLAY`, `DISPLAY_BOLD` | Montserrat | ойын атауы, тақырыптар, ұпай |
| `MONO` | JetBrains Mono | консоль, кесте, код |

## Неге керек

Godot-тың өз қарпі қазақ кириллицасын көрсетеді, бірақ төте жазуды және ₸ белгісін көрсетпейді (4.2–4.7 нұсқаларында тексерілді). Ал интернеттегі әдемі ойын қаріптерінің көбінде Ә, Ғ, Қ, Ң, Ө, Ұ, Ү, Һ, І әріптері жоқ, сондықтан олардың орнына бос шаршы шығады. Бұл жинақ үш жазуды да толық көрсететін, тексерілген қаріптерді дайын тақырыппен бірге береді, ал `missing_chars()` кез келген қаріпті тексеруге көмектеседі.

Қаріп файлын компьютерде тексеру: `python3 tools/check_coverage.py MyFont.ttf` (алдымен `pip install fonttools`).

## Лицензия

- Код (GDScript, сахналар, тақырып, құралдар): **MIT**, [LICENSE](LICENSE).
- Қаріптер: **SIL Open Font License 1.1**, әр қаріптің лицензиясы `addons/kazakh_fonts/fonts/licenses/` қалтасында. Ойыныңызды сатсаңыз да қолдануға болады, тек лицензия файлдарын қаріппен бірге қалдырыңыз. Толығы: [fonts/README.md](addons/kazakh_fonts/fonts/README.md).

Бұл жобаны **Bala Kod** жасады. Ұсыныс пен қате туралы хабарды Issues бөліміне жазыңыз, үлес қосу тәртібі: [CONTRIBUTING.md](CONTRIBUTING.md).

---

## English

Free, open fonts for Godot 4 games and apps that draw every Kazakh letter correctly: all 42 Cyrillic letters (including Ә Ғ Қ Ң Ө Ұ Ү Һ І), the Kazakh Latin alphabet (2021), Tote (Kazakh Arabic script) and the tenge sign ₸.

**What's inside**

- 9 font styles: Noto Sans (regular, bold, italic, bold italic), Noto Serif (regular, bold), Montserrat (regular, bold), JetBrains Mono. Every style has Noto Sans Arabic as a fallback, so Tote text works everywhere (right-to-left, shaped).
- A ready Theme with Label variations `KzTitle`, `KzSubtitle`, `KzHeader`, `KzBody`, `KzCaption`, `KzSerif`, `KzSerifBold`, `KzMono`.
- `KazakhFonts` autoload: `get_font()`, `apply_to()`, `use_in_window()`, `missing_chars()`, `supports_kazakh()`, `kz_upper()`, `kz_lower()`, `kz_latin_upper()`, `kz_latin_lower()`.
- Demo scene with 6 pages, including a typing page and a self-test page.
- 151 automated tests; tested on Godot 4.2.2, 4.3, 4.5.1 and 4.7. Requires Godot 4.2 or newer.

**Install**

1. Copy `addons/kazakh_fonts` into your project's `addons/` folder.
2. Project → Project Settings → Plugins → enable **Kazakh Fonts** (adds the `KazakhFonts` autoload).
3. Project → Tools → **Kazakh Fonts: Use as project theme** to make it the default for every control. Or set Project Settings → GUI → Theme → Custom to `res://addons/kazakh_fonts/themes/kazakh_theme.tres`.

**Why**

Godot's built-in font covers Kazakh Cyrillic but not Tote or ₸ (checked on 4.2 to 4.7), and many popular game fonts lack the nine Kazakh-specific letters, so players see empty boxes. This pack bundles fonts verified to cover all three scripts, plus `missing_chars()` to check any other font. `kz_latin_lower()` / `kz_latin_upper()` handle the Kazakh Latin I/ı and İ/i pairs that `String.to_lower()` gets wrong.

**Tests**

```
godot --headless --editor --quit                 # imports the fonts (first time)
godot --headless res://tests/test_runner.tscn    # exit code 0 = all passed
```

The tests shape real text with Godot's text server and fail if any glyph is missing or comes from a system font instead of the bundled ones. See [CONTRIBUTING.md](CONTRIBUTING.md).

**License**

Code: MIT ([LICENSE](LICENSE)). Fonts: SIL Open Font License 1.1, each with its license file in `addons/kazakh_fonts/fonts/licenses/`; you may use them in commercial games, keep the license files with the fonts.

Made by **Bala Kod**.
