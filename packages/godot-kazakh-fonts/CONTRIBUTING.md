# Contributing / Үлес қосу

Ұсыныс, қате туралы хабар және жаңа қаріп қосу қуана қабылданады (Issues / Pull requests).
Ideas, bug reports and new fonts are welcome (Issues / Pull requests).

## Adding a font / Жаңа қаріп қосу

1. The font must have an open license (SIL OFL 1.1 is best). Put the license file in `addons/kazakh_fonts/fonts/licenses/`.
2. Check it: `python3 tools/check_coverage.py YourFont.ttf` must say `Kazakh Cyrillic OK`.
3. Add a `FontVariation` in `addons/kazakh_fonts/resources/` with Noto Sans Arabic as a fallback, and a new `Style` in `kazakh_fonts.gd`.
4. Run the tests (below). All must pass.

## Running the tests / Тексерулерді іске қосу

```
godot --headless --editor --quit          # first time only: imports the fonts
godot --headless res://tests/test_runner.tscn
```

Exit code 0 means every test passed. Screenshots of every demo page (needs a display):

```
godot --rendering-driver opengl3 res://tests/screenshots.tscn -- /path/to/folder
```

Note: Godot 4.3 in `--headless` mode can crash during the very first import of a project that has any editor plugin enabled (it happens with an empty plugin too). Open the project once in the normal editor, or import with the plugin disabled, then run the tests.
