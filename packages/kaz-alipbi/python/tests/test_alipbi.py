import json
import os
import subprocess
import sys

import pytest

import kaz_alipbi as ka

HERE = os.path.dirname(os.path.abspath(__file__))
VECTORS_PATH = os.path.join(HERE, "..", "..", "tests", "vectors.json")
with open(VECTORS_PATH, encoding="utf-8") as f:
    V = json.load(f)


@pytest.mark.parametrize("src,expected", V["cyr_to_lat"])
def test_cyr_to_lat(src, expected):
    assert ka.cyr_to_lat(src) == expected


@pytest.mark.parametrize("src,expected", V["lat_to_cyr"])
def test_lat_to_cyr(src, expected):
    assert ka.lat_to_cyr(src) == expected


@pytest.mark.parametrize("src,expected", V["cyr_to_tote"])
def test_cyr_to_tote(src, expected):
    assert ka.cyr_to_tote(src) == expected


@pytest.mark.parametrize("src,expected", V["tote_to_cyr"])
def test_tote_to_cyr(src, expected):
    assert ka.tote_to_cyr(src) == expected


@pytest.mark.parametrize("src,expected", V["detect"])
def test_detect(src, expected):
    assert ka.detect_script(src) == expected


@pytest.mark.parametrize("word", V["roundtrip_words"])
def test_roundtrip_word(word):
    # Cyrillic -> Latin -> Cyrillic is exact for native words
    assert ka.lat_to_cyr(ka.cyr_to_lat(word)) == word
    assert ka.cyr_to_lat(ka.lat_to_cyr(ka.cyr_to_lat(word))) == ka.cyr_to_lat(word)
    # Cyrillic -> Tote -> Cyrillic (Tote has no capitals)
    assert ka.tote_to_cyr(ka.cyr_to_tote(word), sentence_case=False) == word
    # Latin -> Tote -> Latin
    lat = ka.cyr_to_lat(word)
    assert ka.tote_to_lat(ka.lat_to_tote(lat), sentence_case=False) == lat


@pytest.mark.parametrize("text", V["roundtrip_sentences"])
def test_roundtrip_sentence(text):
    assert ka.lat_to_cyr(ka.cyr_to_lat(text)) == text
    upper = text.upper()
    assert ka.lat_to_cyr(ka.cyr_to_lat(upper)) == upper
    back = ka.tote_to_cyr(ka.cyr_to_tote(text), sentence_case=False)
    assert back == text.lower()


def test_sentence_case_flag():
    assert ka.tote_to_cyr("قازاق. ٴبىز", sentence_case=False) == "қазақ. біз"
    assert ka.tote_to_cyr("قازاق. ٴبىز") == "Қазақ. Біз"
    assert ka.tote_to_cyr("قازاق\nٴبىز") == "Қазақ\nБіз"


def test_convert_and_auto():
    assert ka.convert("Қазақ", "cyr", "lat") == "Qazaq"
    assert ka.convert("Qazaq", "auto", "tote") == "قازاق"
    assert ka.convert("قازاق", "auto", "lat") == "Qazaq"
    assert ka.convert("Qazaq", "lat", "lat") == "Qazaq"
    with pytest.raises(ValueError):
        ka.convert("x", "cyr", "greek")


def test_non_kazakh_untouched():
    s = "Hello! 123 @#$ 中文"
    assert ka.cyr_to_lat(s) == s
    assert ka.cyr_to_tote("123 @#$") == "123 @#$"
    assert ka.tote_to_cyr("123 @#$") == "123 @#$"
    assert ka.cyr_to_lat("") == ""
    assert ka.lat_to_cyr("") == ""
    assert ka.cyr_to_tote("") == ""
    assert ka.tote_to_cyr("") == ""


def test_every_cyrillic_letter_converts():
    from kaz_alipbi.core import CYR_LOWER, CYR_UPPER
    for ch in CYR_LOWER + CYR_UPPER:
        lat = ka.cyr_to_lat(ch)
        tote = ka.cyr_to_tote(ch)
        for out in (lat, tote):
            assert not any("Ѐ" <= c <= "ӿ" for c in out), (ch, out)


def test_cli():
    env = dict(os.environ, PYTHONIOENCODING="utf-8")
    r = subprocess.run([sys.executable, "-m", "kaz_alipbi", "--to", "lat", "Қазақ", "тілі"],
                       capture_output=True, text=True, encoding="utf-8", env=env, check=True)
    assert r.stdout == "Qazaq tılı\n"
    r = subprocess.run([sys.executable, "-m", "kaz_alipbi", "--from", "cyr", "--to", "tote"],
                       input="Әліпби", capture_output=True, text=True, encoding="utf-8",
                       env=env, check=True)
    assert r.stdout == "ٴالىپبي"


def test_add_tote_exception():
    assert ka.tote_to_cyr("كوفە") == "Көфе"  # loanword: general rule guesses soft
    ka.add_tote_exception("Кофе")
    try:
        assert ka.tote_to_cyr("كوفە") == "Кофе"
        assert ka.tote_to_cyr("كوفەنى") == "Кофені"
    finally:
        ka.TOTE_EXCEPTIONS.remove("кофе")
        ka.add_tote_exception("кітап")  # rebuild the table


def test_decomposed_latin_input():
    assert ka.lat_to_cyr("Äke") == "Әке"
    assert ka.lat_to_cyr("tañ") == "таң"
    assert ka.lat_to_cyr("Ağaş") == "Ағаш"
