# Alipbi — Kazakh script converter (kaz-alipbi)

A free, open library that converts Kazakh text between **Cyrillic ⇄ Latin (2021) ⇄ Tote** (the Arabic-based Kazakh script).
One set of rules, two implementations: a **Python** package and a **Godot 4** addon, both checked against the same test vectors.

Part of the *Bala Kod* open projects. License: MIT. [Қазақша README](README.md)

```
Қазақ тілі – біздің ана тіліміз.
Qazaq tılı – bızdıñ ana tılımız.
قازاق ٴتىلى – ٴبىزدىڭ انا ٴتىلىمىز.
```

## Features

- Cyrillic ⇄ Latin (2021, 31 letters), Cyrillic ⇄ Tote (with the dәyekshe hamza), Latin ⇄ Tote.
- Correct Turkic casing: І = **I/ı**, И/Й = **İ/i**; multi-letter capitals follow the word (`ЯКУТ → İAKUT`, `Я → İa`).
- Punctuation `, ? ;` ⇄ `، ؟ ؛` (a decimal comma such as `3,5` is kept).
- Script detection: `detect_script()`.
- Sentence-case restoration when reading Tote (optional).
- No dependencies. Python 3.8+ (tested on 3.11, 3.12, 3.13), Godot 4.1+.

## Install

Python (not on PyPI yet): `pip install ./python`

Godot 4.1+: copy `godot/addons/kaz_alipbi` into your project's `addons/`. The global class `KazAlipbi` is available right away (enabling the plugin is optional). Use a font with Arabic letters (for example Noto Naskh Arabic) to display Tote.

## Usage

```python
import kaz_alipbi as ka
ka.cyr_to_lat("Қазақстан")           # 'Qazaqstan'
ka.lat_to_cyr("Älıpbi")              # 'Әліпби'
ka.cyr_to_tote("Әліпби")             # 'ٴالىپبي'
ka.tote_to_cyr("ٴالىپبي")             # 'Әліпби'
ka.convert("Qazaq", "auto", "tote")  # 'قازاق'
```

```bash
python -m kaz_alipbi --to lat "Қазақ тілі"      # Qazaq tılı
echo "Әліпби" | kaz-alipbi --from cyr --to tote
```

```gdscript
var lat := KazAlipbi.cyr_to_lat("Қазақстан")               # "Qazaqstan"
var cyr := KazAlipbi.convert_text("Qazaq", "auto", "cyr")  # "Қазақ"
```

API: `cyr_to_lat`, `lat_to_cyr`, `cyr_to_tote`, `tote_to_cyr(text, sentence_case=True)`, `lat_to_tote`, `tote_to_lat`, `convert` (Python) / `convert_text` (both), `detect_script`, `add_tote_exception`. Examples: `examples/example.py` and the Godot demo scene `godot/examples/demo.tscn`.

## Letter table

| А а | A a | ا |
| Ә ә | Ä ä | ا |
| Б б | B b | ب |
| В в | V v | ۆ |
| Г г | G g | گ |
| Ғ ғ | Ğ ğ | ع |
| Д д | D d | د |
| Е е | E e | ە |
| Ё ё | İo io | يو |
| Ж ж | J j | ج |
| З з | Z z | ز |
| И и | İ i | ي |
| Й й | İ i | ي |
| К к | K k | ك |
| Қ қ | Q q | ق |
| Л л | L l | ل |
| М м | M m | م |
| Н н | N n | ن |
| Ң ң | Ñ ñ | ڭ |
| О о | O o | و |
| Ө ө | Ö ö | و |
| П п | P p | پ |
| Р р | R r | ر |
| С с | S s | س |
| Т т | T t | ت |
| У у | U u | ۋ |
| Ұ ұ | Ū ū | ۇ |
| Ү ү | Ü ü | ۇ |
| Ф ф | F f | ف |
| Х х | H h | ح |
| Һ һ | H h | ھ |
| Ц ц | Ts ts | تس |
| Ч ч | Tş tş | چ |
| Ш ш | Ş ş | ش |
| Щ щ | Ştş ştş | شش |
| Ъ ъ | — | — |
| Ы ы | Y y | ى |
| І і | I ı | ى |
| Ь ь | — | — |
| Э э | E e | ە |
| Ю ю | İu iu | يۋ |
| Я я | İa ia | يا |

## Rules

**Latin (2021).** The 31-letter version presented in 2021: A Ä B D E F G Ğ H I İ J K L M N Ñ O Ö P Q R S Ş T U Ū Ü V Y Z. І → I ı, И/Й → İ i, Ы → Y y, Х and Һ → H. Russian-only letters are spelled with existing letters: Ц → Ts, Ч → Tş, Щ → Ştş, Ё → İo, Ю → İu, Я → İa, Э → E; Ь and Ъ are dropped.

**Tote.** The dәyekshe (ٴ) is written once, at the start of a soft-vowel word (one containing ә, ө, ү or і), and only when the word has no е, к or г, since those letters already mark the word as soft. Ә/А, Ө/О, Ү/Ұ and І/Ы share one letter each and are told apart by the word's vowel harmony. Ғ is written ع (غ is accepted on input). Each part of a hyphenated word is treated as its own word.

### Defaults chosen for ambiguous cases

Latin → Cyrillic:
- `i` after a vowel → **й** (`keiın → кейін`), otherwise **и** (`kiım → киім`); after `u` it stays **и** (`İasaui → Ясауи`).
- `ia / iu / io` → **я / ю / ё** at word start, after a vowel or after `i` (`aiu → аю`, `siiaqty → сияқты`); after a consonant → и + а (`diagnoz → диагноз`).
- `ts` → **тс** and `tş` → **тш** (common in native words: `jetse → жетсе`, `atşy → атшы`); `ştş` → **щ**; `h` → **х**.
- c, w, x are left unchanged; ŋ, ǵ, ç from earlier drafts are accepted as ң, ғ, ч.

Tote → Cyrillic:
- A word is soft if it has the dәyekshe or ە ك گ, hard if it has ق ع. If it has both (Arabic/Persian loans such as `құрмет`, `қабілет`), each vowel follows the nearest marker.
- ي after a vowel → й, otherwise и; ي + а/у/о → я/ю/ё.
- A small exception list handles mixed words: **кітап, мұғалім, таңертең**, with suffixes. Add your own with `add_tote_exception()`.
- Tote has no capital letters, so only sentence starts are capitalised.

## Known limitations

- Cyrillic → Latin → Cyrillic is exact for native Kazakh words. Loanwords with Ц, Ч, Щ, Х/Һ, Ь, Ъ, Э change (`Центр → Tsentr → Тсентр`, `жиһаз → jihaz → жихаз`).
- Cyrillic → Tote → Cyrillic is exact for native words except capitals. Loanwords may decode wrongly (`кофе → көфе`, fixable with the exception list).
- Words like ия, сияқты, қиял are written `ييا` (и + я) in Tote so they can be read back.
- English words inside Latin text are converted too (`Python → Пытхон`).

## Tests

All test cases live in `tests/vectors.json`, shared by Python and Godot.

```bash
pip install pytest ./python
python -m pytest -q python/tests          # 331 tests
godot --headless --path godot -s res://tests/test_kaz_alipbi.gd
```

## Sources

- Wikipedia, "Kazakh alphabets" (Cyrillic, 2021 Latin and Arabic tables; hamza rule): https://en.wikipedia.org/wiki/Kazakh_alphabets
- KZ Fonts, "Kazakh Alphabet: All 42 Letters, Latin 2021" (31-letter 2021 set; spelling of Ц, Ч, Щ, Ё, Ю, Я): https://kzfonts.com/en/alphabet/
- IgMin Research paper comparing the January and April 2021 drafts (Ç, Ŋ, Ǵ): https://www.igminresearch.jp/articles/a-pdf/igmin148.pdf

If the final official Latin table changes, update the `C2L`/`L2C` tables in `core.py` and `kaz_alipbi.gd`.

## Contributing

Add the failing example to `tests/vectors.json` and fix both implementations (Python and GDScript) the same way.
