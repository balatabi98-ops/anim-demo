# The library

Each **set** is one rigged model with all of its clips, exported the same way:

```
library/<category>/<set>/
  spec.json          what goes into the set (sources, bone map, edited clips)
  <Set>.glb          model + skeleton + every clip (glTF 2.0 binary)
  <Set>.fbx          the same, as FBX 7.4 (one take per clip)
  bvh/<Clip>.bvh     skeleton motion only, one file per clip
  clips.json         list of clips: name, seconds, loop, source, author, license
  CLIPS.md           the same list as a table
```

Categories: `humans/`, `animals/` (coming). Godot ignores this folder (`.gdignore`), so it does not slow the Godot lab down.

## Sets

| Set | Bones | Clips | Notes |
|---|---|---|---|
| [humans/ual_mannequin](humans/ual_mannequin/CLIPS.md) | 65 | 101 | Quaternius Universal Animation Library 1 + 2 on one mannequin, plus 13 `BK_` clips edited for games |
| [humans/kaykit_rig_medium](humans/kaykit_rig_medium/CLIPS.md) | 41 | 95 | KayKit Character Pack: Adventurers + Skeletons by Kay Lousberg, on the Knight model. The clips fit every KayKit "Rig_Medium" character (Barbarian, Mage, Rogue, Skeleton Warrior ...) |

`BK_` clips are Bala Kod edits made for responsive game controls: `BK_Jump`, `BK_JumpStand`, `BK_JumpRun`, `BK_Land`, `BK_Vault`, `BK_Mantle_InPlace`, `BK_LedgeClimb`, `BK_RollLand`, `BK_Slide`, and the backward loops `BK_Walk_Bwd_Loop`, `BK_Jog_Bwd_Loop`, `BK_Crouch_Bwd_Loop`, `BK_Swim_Bwd_Loop` (forward loops played in reverse). Every other clip keeps its original Quaternius name. Clips ending in `_Loop` are meant to loop. Clips ending in `_RM` carry root motion on the `root` bone.

## Formats

| Format | Units, axes | Best for |
|---|---|---|
| GLB | metres, Y up | Godot, Blender, three.js, Babylon.js, Unity (glTFast), Unreal 5 (Interchange) |
| FBX | same size as the GLB (Blender exporter, apply scale: all) | Unity Humanoid/Mecanim, Unreal, Maya, 3ds Max, MotionBuilder |
| BVH | centimetres, Y up, ZXY rotations | motion editors, Blender, MotionBuilder, Cascadeur, research tools |

The KayKit set keeps its own clip names. Its rig has 20 bones that move the mesh and 21 helper bones (IK targets, foot-roll controls, hand slots for weapons). `Spawn_Air` and `Spawn_Ground` scale the whole body from zero (a pop-in effect); BVH has no scale channel, so those two BVH files play at full size.

The UAL bone names (`pelvis`, `spine_01`, `clavicle_l`, `upperarm_l`, `lowerarm_l`, `hand_l`, `thigh_l`, `calf_l`, `foot_l`, `ball_l` ...) follow the Unreal mannequin naming, so retargeting to Unreal and to Unity Humanoid needs little or no manual mapping.

## Using a set

**Blender:** File > Import > glTF 2.0 and pick the `.glb`. Every clip becomes an Action (Dope Sheet > Action Editor). For BVH: File > Import > Motion Capture (.bvh), Scale 0.01.

**Unity:** drop the `.fbx` into Assets. Rig tab: Animation Type = Humanoid, Configure, Apply. Animation tab: every clip is listed, tick Loop Time on the `_Loop` clips. (Or install the glTFast package and drop the `.glb`.)

**Unreal Engine 5:** Import the `.fbx` as a Skeletal Mesh with Import Animations on: every clip becomes an Animation Sequence. To use the clips on another character, make an IK Rig for each skeleton and an IK Retargeter.

**Godot 4:** drop the `.glb` into the project. In the Import dock you can save the animations as an AnimationLibrary. The ready-made library used by the lab is `characters/ual/ual_anims.res`.

**Web (three.js, Babylon.js):** load the `.glb` with GLTFLoader / SceneLoader, each clip is in `gltf.animations`.

## Not in the library yet

Wanted, if you have CC0 clips or can make them (see [CONTRIBUTING.md](CONTRIBUTING.md)): rifle and shotgun handling on the UAL mannequin, prone crawl, ladder and wall climbing, horse riding, spear and bow, vehicle enter and exit, more emotes, and all animals (horse, dog, wolf, sheep ...).

## What stays Godot-only

The clips work everywhere. The two movement **systems** in `addons/` are GDScript and run only in Godot. How they work, if you want to rebuild them in another engine:

- **Traversal Vault:** on jump, cast rays forward to measure the obstacle height (0.35 to 1.35 m for vault, up to 2.25 m for mantle) and depth, check that the landing spot is free, then move the capsule along a fixed path while `BK_Vault` or `BK_Mantle_InPlace` plays.
- **Ledge Hang:** in the air, look for a ledge 1.5 to 2.2 m above the feet in front of the character, snap the body below the edge, place the hands on it with two-bone IK, shimmy along the edge, pull up with `BK_LedgeClimb` if there is room on top.

Full details are in each addon's README.

## Checks

Every build is checked automatically (see [CONTRIBUTING.md](CONTRIBUTING.md#check)):

- glTF: official Khronos validator, 0 errors.
- Blender 5.3: the GLB, every BVH and the FBX are imported and every clip is compared at 5 moments on every bone that moves the mesh (helper bones carry no skin and are left out). Largest difference: BVH 0.01 mm, FBX 0.02 mm. The two KayKit clips that scale bones are loaded from BVH but not compared.
- Source match: copied clips move exactly like the original files (0.00 mm), including the UAL 1 clips moved to the UAL 2 skeleton.
- three.js r181: all 101 + 95 clips load and play.

Not checked here: opening the FBX in Unity and Unreal (those editors were not available). Please open an issue if a clip looks wrong there.
