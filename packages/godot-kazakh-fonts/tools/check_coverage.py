#!/usr/bin/env python3
"""Check which Kazakh characters a font file (.ttf/.otf) can draw.

Usage:  pip install fonttools
        python3 tools/check_coverage.py path/to/Font.ttf [more fonts...]

Exit code 0 when every font has the full Kazakh Cyrillic alphabet.
"""
import sys

try:
    from fontTools.ttLib import TTFont
except ImportError:
    sys.exit("Install fontTools first:  pip install fonttools")

KZ_UPPER = "АӘБВГҒДЕЁЖЗИЙКҚЛМНҢОӨПРСТУҰҮФХҺЦЧШЩЪЫІЬЭЮЯ"
KZ_LOWER = "аәбвгғдеёжзийкқлмнңоөпрстуұүфхһцчшщъыіьэюя"
SETS = {
    "Kazakh Cyrillic": KZ_UPPER + KZ_LOWER,
    "Kazakh Latin 2021": "AaÄäBbDdEeFfGgĞğHhIıİiJjKkLlMmNnÑñOoÖöPpQqRrSsŞşTtUuŪūÜüVvYyZz",
    "Tote (Arabic script)": "ابپتجحدرزسشعغفقكگڭلمنوۇۋۆۉەيىھٴ",
    "Punctuation + tenge": "«»—–№…“”₸",
}


def main(paths):
    if not paths:
        print(__doc__)
        return 2
    all_ok = True
    for path in paths:
        cmap = TTFont(path, fontNumber=0).getBestCmap()
        print(path)
        for name, chars in SETS.items():
            missing = "".join(c for c in chars if ord(c) not in cmap)
            print(f"  {name:22} {'OK' if not missing else 'MISSING: ' + missing}")
            if name == "Kazakh Cyrillic" and missing:
                all_ok = False
    return 0 if all_ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
