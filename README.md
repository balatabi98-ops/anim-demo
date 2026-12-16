# Bala Kod: free game animations and tools

Free, open game animations that work in any engine, ready-made movement systems for Godot 4, and more free packages (Kazakh fonts, a Kazakh script converter, a destruction system, a ragdoll system).
A [Bala Kod](#қазақша) project. Code is MIT, all animations and models are CC0 (public domain), fonts are SIL OFL 1.1.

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
| `addons/bala_ragdoll/`, `addons/bala_destruction/` | Copies of the ragdoll and destruction packages used by the test game | Godot 4.3+ |
| `scenes/menu.tscn` | Start menu: play the test game, or browse all 196 clips | Godot 4.7 |
| `scenes/lab.tscn` | Playable test arena: traversal course plus a small test game (sword, pistol, five dummies that react and ragdoll, breakable crates, exploding barrels) | Godot 4.7 |

## More free packages

Each folder in `packages/` is a complete, separate project with its own README, license and tests. Copy the folder you need into your own project.

| Folder | What | Works in | License |
|---|---|---|---|
| [`packages/godot-kazakh-fonts/`](packages/godot-kazakh-fonts/README.md) | 9 font styles that show all 42 Kazakh letters, Latin 2021, Tote (Arabic script) and the ₸ sign, a ready Theme, one-click setup | Godot 4.2+ | Code MIT, fonts OFL 1.1 |
| [`packages/kaz-alipbi/`](packages/kaz-alipbi/README.md) | Kazakh text converter: Cyrillic, Latin 2021 and Tote, in both directions | Python 3.8+, Godot 4.1+ | MIT |
| [`packages/bala-destruction/`](packages/bala-destruction/README.md) | Breakable walls, crates, barrels and pillars, explosions with push and damage, debris pool for phones | Godot 4.3+ | MIT |
| [`packages/bala-ragdoll/`](packages/bala-ragdoll/README.md) | One-click ragdoll for any skinned humanoid: knock down, flinch on hit, explode, get back up with a blend to animation | Godot 4.3+ | MIT |

## Quick start

- **Any engine:** download `library/humans/ual_mannequin/BalaKod_Human_UAL.glb` or `library/humans/kaykit_rig_medium/BalaKod_Human_KayKit.glb` (or the `.fbx`) and import it. Every clip is a separate animation. See [library/README.md](library/README.md) for Unity, Unreal, Blender and Godot steps.
- **Godot lab:** open `project.godot` in Godot 4.7+, press F5 and pick Play or All animations. Controls and details (in Kazakh) are in [GODOT_LAB.md](GODOT_LAB.md).

## Licenses

- Code (`addons/`, `scripts/`, `tools/`, `library/tools/`, `tests/`): MIT, see [LICENSE](LICENSE).
- `packages/`: each package has its own LICENSE file (MIT for code; the fonts in `godot-kazakh-fonts` are SIL OFL 1.1).
- Animations, models, textures: CC0 1.0, by Quaternius, Kay Lousberg (KayKit) and Poly Haven artists, edited and combined by Bala Kod. Full list in [CREDITS.md](CREDITS.md). You can use them in free and paid games, no credit required.

## Қазақша

**Bala Kod анимация кітапханасы.** Кез келген ойын қозғалтқышында ашылатын тегін, ашық анимациялар және Godot 4-ке арналған дайын қозғалыс жүйелері.

- `library/` ішінде екі кейіпкер жинағы бар: адам манекені (101 анимация) және KayKit кейіпкері (95 анимация: бүйірлей жүгіру, секіріп жалтару, нысанаға алу, ату, оқ салу, қылыш пен балта, қалқан, сиқыр, жату, отыру, соққы алу, өлу). Барлығы **GLB, FBX және BVH** пішімдерінде. Оларды Blender, Unity, Unreal, Godot, three.js және басқа бағдарламалар ашады.
- `addons/` ішінде Godot 4-ке арналған екі жүйе бар: кедергіден секіріп өту (vault, mantle) және жиекке асылу.
- Godot жобасын ашып F5 бассаңыз, мәзір шығады: сынақ ойыны (қылыш, тапанша, бес манекен, жарылатын бөшкелер) немесе 196 анимацияны бір-бірлеп қарау.
- `packages/` ішінде тағы төрт тегін пакет бар, әрқайсысы өз алдына толық жоба:
  - `godot-kazakh-fonts`: Godot 4 үшін қазақ қаріптері (42 әріп, латын 2021, төте, ₸).
  - `kaz-alipbi`: кирилл, латын 2021 және төте жазуы арасында мәтін аударғыш (Python және Godot).
  - `bala-destruction`: Godot 4 үшін қирау мен жарылыс жүйесі (қабырға, жәшік, бөшке, жарылыс толқыны).
  - `bala-ragdoll`: Godot 4 үшін рэгдолл (құлау, соққыдан шайқалу, жарылыста ұшу, қайта тұру).
- Кітапхана әлі толып жатыр: адам қимылдары көбейеді, **жануарлардың анимациялары** да қосылады.
- Код MIT лицензиясымен, анимациялар мен модельдер CC0 (қоғамдық игілік): тегін ойында да, сатылатын ойында да қолдана беріңіз.
- Жаңа анимация қосу жолы: [library/CONTRIBUTING.md](library/CONTRIBUTING.md).
- Godot зертханасының толық сипаттамасы: [GODOT_LAB.md](GODOT_LAB.md).
