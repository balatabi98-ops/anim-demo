"""Run:  pip install ./python   then   python examples/example.py"""
import kaz_alipbi as ka

text = "Қазақ тілі – біздің ана тіліміз. Сіз кітап оқисыз ба?"

latin = ka.cyr_to_lat(text)
tote = ka.cyr_to_tote(text)

print("Кирилл:", text)
print("Латын: ", latin)
print("Төте:  ", tote)
print("Төте → кирилл:", ka.tote_to_cyr(tote))
print("Латын → кирилл:", ka.lat_to_cyr(latin))

# script detection and one entry point for everything
print(ka.detect_script("Qazaq tılı"))              # lat
print(ka.convert("Qazaq tılı", "auto", "tote"))    # قازاق ٴتىلى

# loanwords with mixed vowel harmony can be taught to the Tote decoder
print(ka.tote_to_cyr("كوفە"))   # Көфе (general rule)
ka.add_tote_exception("кофе")
print(ka.tote_to_cyr("كوفە"))   # Кофе
