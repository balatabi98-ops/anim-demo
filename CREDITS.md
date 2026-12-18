# Credits / Дерек көздері

Барлық сыртқы ассет CC0 1.0 (Public Domain Dedication) лицензиясымен. Коммерциялық жобада қолдануға, өзгертуге және сатылатын өнімге қосуға болады. Авторды көрсету міндетті емес, бірақ біз көрсетеміз.
All third-party assets are CC0 1.0: free for commercial use, modification and redistribution, including in products you sell.

## Character and animations
| File | Source | Author | License |
|---|---|---|---|
| `characters/ual/UAL2_Standard.glb` (mannequin + UAL 2 animations) | Universal Animation Library 2 [Standard], https://opengameart.org/content/universal-animation-library-2 | Quaternius | CC0 (`characters/ual/License_UAL2.txt`) |
| `third_party/quaternius_ual1/AnimationLibrary_Godot_Standard.glb` | Universal Animation Library [Standard], https://opengameart.org/content/universal-animation-library | Quaternius | CC0 (`third_party/quaternius_ual1/License.txt`) |
| `third_party/kaykit/Knight.glb` (model + Adventurers animations) | KayKit Character Pack: Adventurers 1.0, https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0 (commit 672074b) | Kay Lousberg, kaylousberg.com | CC0 (`third_party/kaykit/License_Adventurers.txt`) |
| `third_party/kaykit/Skeleton_Minion.glb` (Skeletons animations) | KayKit Character Pack: Skeletons 1.0, https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Skeletons-1.0 (commit 15b62b9) | Kay Lousberg, kaylousberg.com | CC0 (`third_party/kaykit/License_Skeletons.txt`) |
| `characters/ual/ual_anims.res` | Built from the two files above by `tools/build_character.gd` | Quaternius (animations) | CC0 |

## Environment (Poly Haven, https://polyhaven.com/license)
| Asset | Author(s) |
|---|---|
| Textures: `concrete_floor_02`, `red_brick_03`, `green_metal_rust` | Rob Tuytel |
| Textures: `concrete_wall_003`, `weathered_brown_planks` | Dimitrios Savva, Rico Cilliers |
| Texture: `corrugated_iron_02` | Sergej Majboroda, Jenelle van Heerden |
| Model: `concrete_road_barrier` | Amal Kumar |
| Model: `wooden_crate_02` | James Ray Cock, Jurita Burger |
| Model: `Barrel_01` | Jorge Camacho |

Not used on purpose: Epic Games / Fab "Game Animation Sample" (its license allows use only in Unreal Engine projects).

## Animation library (`library/`)
`library/humans/ual_mannequin/` (GLB, FBX, BVH) is built from the two Quaternius files above by `library/tools/build.mjs`: all original clips keep their names, `BK_` clips are Bala Kod edits (trimmed, held in place, reversed or joined). Same license: CC0 1.0.
`library/humans/kaykit_rig_medium/` is built the same way from the two KayKit files above, clips unchanged. Same license: CC0 1.0.

## Props (`props/`)
`barrel.png`, `crate.png`, `inside.png`, `crack.wav`, `explosion.wav` were made for this project (copies of `packages/bala-destruction/example/`). Released with it under MIT, or CC0 1.0 if you prefer.
