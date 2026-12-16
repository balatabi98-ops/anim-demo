# KazAlipbi (Godot 4.1+)

Kazakh script converter: Cyrillic ⇄ Latin (2021) ⇄ Tote. Қазақ жазуын аударғыш.

Copy this folder to `res://addons/kaz_alipbi`. Then:

```gdscript
KazAlipbi.cyr_to_lat("Қазақстан")              # "Qazaqstan"
KazAlipbi.cyr_to_tote("Әліпби")                # "ٴالىپبي"
KazAlipbi.convert_text("Qazaq", "auto", "cyr")  # "Қазақ"
```

Full documentation, rules and sources: see the README in the repository root. MIT License.
