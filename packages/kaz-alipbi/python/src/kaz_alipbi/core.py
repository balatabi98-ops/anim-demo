"""Kazakh script converter: Cyrillic <-> Latin (2021) <-> Tote (Arabic-based).

Pure Python, no dependencies. The Godot addon (addons/kaz_alipbi/kaz_alipbi.gd)
implements exactly the same rules; both are checked against tests/vectors.json.
"""

__all__ = [
    "cyr_to_lat",
    "lat_to_cyr",
    "cyr_to_tote",
    "tote_to_cyr",
    "lat_to_tote",
    "tote_to_lat",
    "convert",
    "convert_text",
    "add_tote_exception",
    "detect_script",
    "SCRIPTS",
]

SCRIPTS = ("cyr", "lat", "tote")

# ---------------------------------------------------------------------------
# Cyrillic
# ---------------------------------------------------------------------------
CYR_LOWER = "аәбвгғдеёжзийкқлмнңоөпрстуұүфхһцчшщъыіьэюя"
CYR_UPPER = "АӘБВГҒДЕЁЖЗИЙКҚЛМНҢОӨПРСТУҰҮФХҺЦЧШЩЪЫІЬЭЮЯ"
_CYR_TO_LOWER = dict(zip(CYR_UPPER, CYR_LOWER))
_CYR_TO_UPPER = dict(zip(CYR_LOWER, CYR_UPPER))

# ---------------------------------------------------------------------------
# Latin (2021). Turkic casing: І = I/ı (dotless), И/Й = İ/i (dotted).
# ---------------------------------------------------------------------------
LAT_LOWER = "abcdefghijklmnopqrstuvwxyzäğñöşūüıçŋǵ"
LAT_UPPER = "ABCDEFGHİJKLMNOPQRSTUVWXYZÄĞÑÖŞŪÜIÇŊǴ"
_LAT_TO_LOWER = dict(zip(LAT_UPPER, LAT_LOWER))
_LAT_TO_UPPER = dict(zip(LAT_LOWER, LAT_UPPER))

# Cyrillic (lower) -> Latin 2021 (lower)
_C2L = {
    "а": "a", "ә": "ä", "б": "b", "в": "v", "г": "g", "ғ": "ğ", "д": "d",
    "е": "e", "ё": "io", "ж": "j", "з": "z", "и": "i", "й": "i", "к": "k",
    "қ": "q", "л": "l", "м": "m", "н": "n", "ң": "ñ", "о": "o", "ө": "ö",
    "п": "p", "р": "r", "с": "s", "т": "t", "у": "u", "ұ": "ū", "ү": "ü",
    "ф": "f", "х": "h", "һ": "h", "ц": "ts", "ч": "tş", "ш": "ş",
    "щ": "ştş", "ъ": "", "ы": "y", "і": "ı", "ь": "", "э": "e", "ю": "iu",
    "я": "ia",
}

# Latin (lower, single letter) -> Cyrillic (lower). "i" is handled by context.
_L2C = {
    "a": "а", "ä": "ә", "b": "б", "d": "д", "e": "е", "f": "ф", "g": "г",
    "ğ": "ғ", "h": "х", "ı": "і", "j": "ж", "k": "к", "l": "л", "m": "м",
    "n": "н", "ñ": "ң", "o": "о", "ö": "ө", "p": "п", "q": "қ", "r": "р",
    "s": "с", "ş": "ш", "t": "т", "u": "у", "ū": "ұ", "ü": "ү", "v": "в",
    "y": "ы", "z": "з",
    # aliases from earlier drafts of the alphabet
    "ŋ": "ң", "ǵ": "ғ", "ç": "ч",
}

# vowels after which Latin "i" becomes й ("u" is excluded: Ясауи -> Iasaui)
_LAT_VOWELS_Y = "aäeoöūüyıi"
# vowels after which "ia/iu/io" become я/ю/ё
_LAT_VOWELS_YA = "aäeoöuūüyıi"

# ---------------------------------------------------------------------------
# Tote (Arabic-based Kazakh script)
# ---------------------------------------------------------------------------
HAMZA = "\u0674"          # ٴ  dәyekshe (high hamza)
_HAMZA_CHARS = "\u0674\u0621"  # ٴ and ء (accepted on input)

_C2T = {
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

# Tote letters that map to one Cyrillic letter regardless of the word
_T2C = {
    "\u0628": "б", "\u06C6": "в", "\u06AF": "г", "\u0639": "ғ",
    "\u062F": "д", "\u06D5": "е", "\u062C": "ж", "\u0632": "з",
    "\u0643": "к", "\u0642": "қ", "\u0644": "л", "\u0645": "м",
    "\u0646": "н", "\u06AD": "ң", "\u067E": "п", "\u0631": "р",
    "\u0633": "с", "\u062A": "т", "\u06CB": "у", "\u0641": "ф",
    "\u062D": "х", "\u06BE": "һ", "\u0686": "ч", "\u0634": "ш",
}
# ambiguous vowels: (hard, soft)
_T_VOWELS = {
    "\u0627": ("а", "ә"),
    "\u0648": ("о", "ө"),
    "\u06C7": ("ұ", "ү"),
    "\u0649": ("ы", "і"),
}
_T_YEH = "\u064A"  # ي  и / й
_T_SOFT_MARKERS = "\u06D5\u0643\u06AF"  # ە ك گ
_T_HARD_MARKERS = "\u0642\u0639"        # ق ع

# Characters folded into the standard set before decoding Tote
_T_ALIASES = {
    "\u0675": HAMZA + "\u0627",  # ٵ
    "\u0676": HAMZA + "\u0648",  # ٶ
    "\u0677": HAMZA + "\u06C7",  # ٷ
    "\u0678": HAMZA + "\u0649",  # ٸ
    "\u063A": "\u0639",          # غ -> ع
    "\u06A9": "\u0643",          # ک -> ك
    "\u0647": "\u06D5",          # ه -> ە
    "\u06CC": "\u0649",          # ی -> ى
}
# Characters dropped before decoding Tote: harakat, tatweel, joiners, marks
_T_DROP = set(
    [chr(c) for c in range(0x064B, 0x0653)]
    + ["\u0670", "\u0640", "\u200C", "\u200D", "\u200E", "\u200F"]
)

_T_LETTERS = set(_T2C) | set(_T_VOWELS) | {_T_YEH} | set(_HAMZA_CHARS)

_PUNCT_TO_TOTE = {",": "\u060C", "?": "\u061F", ";": "\u061B"}
_PUNCT_FROM_TOTE = {"\u060C": ",", "\u061F": "?", "\u061B": ";", "\u06D4": "."}

# Words whose vowel harmony is mixed and cannot be recovered from Tote by the
# general rule. Stored as Cyrillic; their Tote keys are built at import time.
TOTE_EXCEPTIONS = ["кітап", "мұғалім", "таңертең"]

_CYR_VOWELS = "аәеёиоөуұүыіэюя"


# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------
def _is_cyr(ch):
    return ch in _CYR_TO_UPPER or ch in _CYR_TO_LOWER


def _is_lat(ch):
    return ch in _LAT_TO_UPPER or ch in _LAT_TO_LOWER


def _is_upper(ch):
    return ch in _CYR_TO_LOWER or ch in _LAT_TO_LOWER


def _lat_upper(s):
    return "".join(_LAT_TO_UPPER.get(c, c) for c in s)


def _lat_lower(s):
    return "".join(_LAT_TO_LOWER.get(c, c) for c in s)


def _cyr_upper(s):
    return "".join(_CYR_TO_UPPER.get(c, c) for c in s)


def _cyr_lower(s):
    return "".join(_CYR_TO_LOWER.get(c, c) for c in s)


# Decomposed letters (base + combining mark) folded to the precomposed form.
# Explicit table instead of NFC so the Godot port behaves identically.
_LAT_COMPOSE = [
    ("I\u0307", "\u0130"), ("i\u0307", "i"),
    ("A\u0308", "\u00C4"), ("a\u0308", "\u00E4"),
    ("O\u0308", "\u00D6"), ("o\u0308", "\u00F6"),
    ("U\u0308", "\u00DC"), ("u\u0308", "\u00FC"),
    ("U\u0304", "\u016A"), ("u\u0304", "\u016B"),
    ("G\u0306", "\u011E"), ("g\u0306", "\u011F"),
    ("N\u0303", "\u00D1"), ("n\u0303", "\u00F1"),
    ("S\u0327", "\u015E"), ("s\u0327", "\u015F"),
    ("C\u0327", "\u00C7"), ("c\u0327", "\u00E7"),
]


def _is_digit(ch):
    return ch != "" and "0" <= ch <= "9"


def _normalize_latin(text):
    for decomposed, composed in _LAT_COMPOSE:
        text = text.replace(decomposed, composed)
    return text


# ---------------------------------------------------------------------------
# Cyrillic -> Latin
# ---------------------------------------------------------------------------
def cyr_to_lat(text):
    """Convert Kazakh Cyrillic text to the 2021 Latin alphabet."""
    out = []
    n = len(text)
    for i, ch in enumerate(text):
        if not _is_cyr(ch):
            out.append(ch)
            continue
        low = _CYR_TO_LOWER.get(ch, ch)
        lat = _C2L[low]
        if ch == low or lat == "":
            out.append(lat)
            continue
        if len(lat) == 1:
            out.append(_lat_upper(lat))
            continue
        # multi-letter output (Ц, Ч, Щ, Ё, Ю, Я): ALL CAPS inside upper-case
        # words, Title case otherwise.
        nxt = text[i + 1] if i + 1 < n else ""
        prv = text[i - 1] if i > 0 else ""
        nxt_letter = _is_cyr(nxt) or _is_lat(nxt)
        if (nxt_letter and _is_upper(nxt)) or (
            not nxt_letter and prv and _is_upper(prv)
        ):
            out.append(_lat_upper(lat))
        else:
            out.append(_lat_upper(lat[0]) + lat[1:])
    return "".join(out)


# ---------------------------------------------------------------------------
# Latin -> Cyrillic
# ---------------------------------------------------------------------------
def lat_to_cyr(text):
    """Convert 2021 Latin Kazakh text to Cyrillic.

    Letters that are not part of the alphabet (c, w, x) are left unchanged.
    """
    text = _normalize_latin(text)
    low = _lat_lower(text)
    out = []
    n = len(text)
    i = 0
    while i < n:
        ch = text[i]
        c = low[i]
        upper = ch != c
        if c == "ş" and low[i:i + 3] == "ştş":
            out.append("Щ" if upper else "щ")
            i += 3
            continue
        if c == "i":
            prv = low[i - 1] if i > 0 else ""
            nxt = low[i + 1] if i + 1 < n else ""
            prv_letter = prv != "" and _is_lat(prv)
            if nxt in ("a", "u", "o") and (
                not prv_letter or prv in _LAT_VOWELS_YA
            ):
                cyr = {"a": "я", "u": "ю", "o": "ё"}[nxt]
                out.append(_cyr_upper(cyr) if upper else cyr)
                i += 2
                continue
            cyr = "й" if (prv_letter and prv in _LAT_VOWELS_Y) else "и"
            out.append(_cyr_upper(cyr) if upper else cyr)
            i += 1
            continue
        cyr = _L2C.get(c)
        if cyr is None:
            out.append(ch)
        else:
            out.append(_cyr_upper(cyr) if upper else cyr)
        i += 1
    return "".join(out)


# ---------------------------------------------------------------------------
# Cyrillic -> Tote
# ---------------------------------------------------------------------------
def _word_to_tote(word_lower):
    soft = any(c in "әөүі" for c in word_lower)
    blocked = any(c in "екгэ" for c in word_lower)
    body = "".join(_C2T[c] for c in word_lower)
    if soft and not blocked and body:
        return HAMZA + body
    return body


def cyr_to_tote(text):
    """Convert Kazakh Cyrillic text to Tote (Arabic-based) script.

    The dәyekshe (\u0674) is written once at the start of a soft-vowel word, and
    only when the word has no е, к, г (those already mark it soft).
    """
    out = []
    n = len(text)
    i = 0
    while i < n:
        ch = text[i]
        if _is_cyr(ch):
            j = i
            while j < n and _is_cyr(text[j]):
                j += 1
            out.append(_word_to_tote(_cyr_lower(text[i:j])))
            i = j
            continue
        if ch in _PUNCT_TO_TOTE:
            prv = text[i - 1] if i > 0 else ""
            nxt = text[i + 1] if i + 1 < n else ""
            if ch == "," and _is_digit(prv) and _is_digit(nxt):
                out.append(ch)  # decimal comma: 3,5
            else:
                out.append(_PUNCT_TO_TOTE[ch])
        else:
            out.append(ch)
        i += 1
    return "".join(out)


# ---------------------------------------------------------------------------
# Tote -> Cyrillic
# ---------------------------------------------------------------------------
def _normalize_tote(text):
    out = []
    for ch in text:
        if ch in _T_DROP:
            continue
        out.append(_T_ALIASES.get(ch, ch))
    return "".join(out)


def _decode_letters(letters, has_hamza, default_soft, prev_cyr):
    soft_pos = [k for k, c in enumerate(letters) if c in _T_SOFT_MARKERS]
    hard_pos = [k for k, c in enumerate(letters) if c in _T_HARD_MARKERS]
    mixed = False
    if has_hamza:
        word_soft = True
    elif soft_pos and hard_pos:
        word_soft = True
        mixed = True
    elif soft_pos:
        word_soft = True
    elif hard_pos:
        word_soft = False
    else:
        word_soft = bool(default_soft)

    def vowel_at(k):
        hard, soft = _T_VOWELS[letters[k]]
        if not mixed:
            return soft if word_soft else hard
        ds = min(abs(k - p) for p in soft_pos)
        dh = min(abs(k - p) for p in hard_pos)
        return hard if dh < ds else soft

    out = []
    prev = prev_cyr
    n = len(letters)
    k = 0
    while k < n:
        c = letters[k]
        if c in _T_VOWELS:
            cyr = vowel_at(k)
        elif c == _T_YEH:
            nxt = letters[k + 1] if k + 1 < n else ""
            nxt_cyr = ""
            if nxt in _T_VOWELS:
                nxt_cyr = vowel_at(k + 1)
            elif nxt == "\u06CB":
                nxt_cyr = "у"
            if (prev == "" or prev in "аәеоөұүыіиу") and nxt_cyr in ("а", "у", "о"):
                cyr = {"а": "я", "у": "ю", "о": "ё"}[nxt_cyr]
                k += 1
            elif prev != "" and prev in "аәеоөұүыіи":
                cyr = "й"
            else:
                cyr = "и"
        else:
            cyr = _T2C.get(c, c)
        out.append(cyr)
        prev = cyr[-1] if cyr else prev
        k += 1
    return "".join(out)


def _build_exceptions():
    table = []
    for word in TOTE_EXCEPTIONS:
        key = _word_to_tote(word).replace(HAMZA, "")
        last_soft = False
        for c in reversed(word):
            if c in _CYR_VOWELS:
                last_soft = c in "әеөүіэ"
                break
        table.append((key, word, last_soft))
    table.sort(key=lambda t: -len(t[0]))
    return table


_EXCEPTION_TABLE = _build_exceptions()


def add_tote_exception(word):
    """Register a word with mixed vowel harmony (e.g. a loanword) so that Tote
    text decodes it correctly, together with its suffixes."""
    global _EXCEPTION_TABLE
    word = _cyr_lower(word)
    if word not in TOTE_EXCEPTIONS:
        TOTE_EXCEPTIONS.append(word)
    _EXCEPTION_TABLE = _build_exceptions()


def _decode_word(word):
    has_hamza = any(c in _HAMZA_CHARS for c in word)
    letters = "".join(c for c in word if c not in _HAMZA_CHARS)
    for key, cyr, last_soft in _EXCEPTION_TABLE:
        if letters.startswith(key):
            return cyr + _decode_letters(letters[len(key):], False, last_soft, cyr[-1])
    return _decode_letters(letters, has_hamza, None, "")


def _sentence_case(text):
    out = []
    cap_next = True
    for ch in text:
        if _is_cyr(ch):
            out.append(_CYR_TO_UPPER.get(ch, ch) if cap_next else ch)
            cap_next = False
        elif ch in ".!?…\n":
            out.append(ch)
            cap_next = True
        elif _is_lat(ch) or _is_digit(ch) or ch in _T_LETTERS:
            out.append(ch)
            cap_next = False
        else:
            out.append(ch)
    return "".join(out)


def tote_to_cyr(text, sentence_case=True):
    """Convert Tote text to Kazakh Cyrillic.

    Tote has no capital letters; with ``sentence_case=True`` (default) the
    first letter of each sentence is capitalised.
    """
    text = _normalize_tote(text)
    out = []
    n = len(text)
    i = 0
    while i < n:
        ch = text[i]
        if ch in _T_LETTERS:
            j = i
            while j < n and text[j] in _T_LETTERS:
                j += 1
            out.append(_decode_word(text[i:j]))
            i = j
            continue
        out.append(_PUNCT_FROM_TOTE.get(ch, ch))
        i += 1
    result = "".join(out)
    return _sentence_case(result) if sentence_case else result


# ---------------------------------------------------------------------------
# Combined
# ---------------------------------------------------------------------------
def lat_to_tote(text):
    """Latin 2021 -> Tote (through Cyrillic)."""
    return cyr_to_tote(lat_to_cyr(text))


def tote_to_lat(text, sentence_case=True):
    """Tote -> Latin 2021 (through Cyrillic)."""
    return cyr_to_lat(tote_to_cyr(text, sentence_case))


def detect_script(text):
    """Return "cyr", "lat", "tote" or "" (no Kazakh letters found)."""
    counts = {"cyr": 0, "lat": 0, "tote": 0}
    for ch in text:
        if _is_cyr(ch):
            counts["cyr"] += 1
        elif ch in _T_LETTERS or ch in _T_ALIASES:
            counts["tote"] += 1
        elif _is_lat(ch):
            counts["lat"] += 1
    best = max(counts, key=lambda k: counts[k])
    return best if counts[best] > 0 else ""


_FUNCS = {
    ("cyr", "lat"): cyr_to_lat,
    ("lat", "cyr"): lat_to_cyr,
    ("cyr", "tote"): cyr_to_tote,
    ("tote", "cyr"): tote_to_cyr,
    ("lat", "tote"): lat_to_tote,
    ("tote", "lat"): tote_to_lat,
}


def convert(text, src, dst):
    """Convert ``text`` from ``src`` to ``dst`` ("cyr", "lat", "tote").

    ``src`` may be "auto" to detect the script.
    """
    if src == "auto":
        src = detect_script(text) or dst
    if src not in SCRIPTS or dst not in SCRIPTS:
        raise ValueError("script must be one of %s" % (SCRIPTS,))
    if src == dst:
        return text
    return _FUNCS[(src, dst)](text)


# same name as in the Godot addon
convert_text = convert
