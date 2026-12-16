# Bala Kod Animation Library

Free, open game animations that work in any engine, plus ready-made movement systems for Godot 4.
A [Bala Kod](#қазақша) project. Code is MIT, all animations and models are CC0 (public domain).

**Work in progress:** the library keeps growing. More human moves and **animal animations** are on the way.

## What's inside

| Folder | What | Works in |
|---|---|---|
| [`library/`](library/README.md) | The animation library: rigged model + clips in **GLB, FBX and BVH** | Blender, Unity, Unreal, Godot, three.js, Babylon.js, Maya, MotionBuilder, Cascadeur ... |
| [`library/humans/ual_mannequin/`](library/humans/ual_mannequin/CLIPS.md) | Human mannequin, 65 bones, **101 clips** (locomotion forward and backward, jumps, vault, mantle, ledge climb, slide, roll, crouch, swim, combat, interactions) | all of the above |
| [`library/humans/kaykit_rig_medium/`](library/humans/kaykit_rig_medium/CLIPS.md) | Stylised character (KayKit Knight), 41 bones, **95 clips** (strafes, dodges, 1H/2H aim, shoot and reload, sword, axe and dual-wield attacks, block, spells, lie down, sit, hits, deaths, cheer, taunt, pick up, throw) | all of the above |
| `library/animals/` | Animal sets (coming next) | |
| [`addons/traversal_vault/`](addons/traversal_vault/README.md) | Vault and mantle system for `CharacterBody3D` | Godot 4 |
| [`addons/ledge_hang/`](addons/ledge_hang/README.md) | Ledge grab, shimmy, climb-up with hand IK | Godot 4.6+ |
| `scenes/lab.tscn` | Playable test arena that uses all of the above | Godot 4.7 |

## Quick start

- **Any engine:** download `library/humans/ual_mannequin/BalaKod_Human_UAL.glb` or `library/humans/kaykit_rig_medium/BalaKod_Human_KayKit.glb` (or the `.fbx`) and import it. Every clip is a separate animation. See [library/README.md](library/README.md) for Unity, Unreal, Blender and Godot steps.
- **Godot lab:** open `project.godot` in Godot 4.7+, press F5. Details (in Kazakh) are in [GODOT_LAB.md](GODOT_LAB.md).

## Licenses

- Code (`addons/`, `scripts/`, `tools/`, `library/tools/`, `tests/`): MIT, see [LICENSE](LICENSE).
- Animations, models, textures: CC0 1.0, by Quaternius, Kay Lousberg (KayKit) and Poly Haven artists, edited and combined by Bala Kod. Full list in [CREDITS.md](CREDITS.md). You can use them in free and paid games, no credit required.

## Қазақша

**Bala Kod анимация кітапханасы.** Кез келген ойын қозғалтқышында ашылатын тегін, ашық анимациялар және Godot 4-ке арналған дайын қозғалыс жүйелері.

- `library/` ішінде екі кейіпкер жинағы бар: адам манекені (101 анимация) және KayKit кейіпкері (95 анимация: бүйірлей жүгіру, секіріп жалтару, нысанаға алу, ату, оқ салу, қылыш пен балта, қалқан, сиқыр, жату, отыру, соққы алу, өлу). Барлығы **GLB, FBX және BVH** пішімдерінде. Оларды Blender, Unity, Unreal, Godot, three.js және басқа бағдарламалар ашады.
- `addons/` ішінде Godot 4-ке арналған екі жүйе бар: кедергіден секіріп өту (vault, mantle) және жиекке асылу.
- Кітапхана әлі толып жатыр: адам қимылдары көбейеді, **жануарлардың анимациялары** да қосылады.
- Код MIT лицензиясымен, анимациялар мен модельдер CC0 (қоғамдық игілік): тегін ойында да, сатылатын ойында да қолдана беріңіз.
- Жаңа анимация қосу жолы: [library/CONTRIBUTING.md](library/CONTRIBUTING.md).
- Godot зертханасының толық сипаттамасы: [GODOT_LAB.md](GODOT_LAB.md).
