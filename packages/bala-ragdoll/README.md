# Bala Ragdoll for Godot 4

Turn any skinned humanoid into a ragdoll in one click. Knock characters down,
make them flinch when they are shot, blow them up, and let them get back up
with a smooth blend to animation. Built for mobile: settled bodies cost almost
nothing, and a budget keeps the number of moving ragdolls under control.

![Standing](screenshots/01_standing.png)
![Falling](screenshots/03_falling.png)

* Needs Godot **4.3 or newer** (tested on 4.3, 4.5.1 and 4.7).
* Works with **GodotPhysics** and **Jolt Physics** (tested on both).
* One node, `BalaRagdoll`. No extra code to set up a character.
* MIT license. The example mannequin is the CC0 mannequin from Quaternius'
  [Universal Animation Library](https://quaternius.com/packs/universalanimationlibrary.html)
  (see `examples/mannequin/LICENSE.txt`).
* Version 1.1.0. See the changelog at the end.

## Features

* **One-click setup.** A "Build ragdoll" button in the inspector creates the
  physical bones, collision shapes, masses and joint limits. Bone names are
  detected automatically: Godot humanoid profile, Mixamo, Unreal, 3ds Max Biped,
  VRM, Rigify and most hand-made rigs. Anything that is not a humanoid gets a
  generic capsule chain (tails, snakes, ropes).
* **Three detail levels:** FULL (15 bodies), MEDIUM (11) and LOW (9, best for
  crowds on phones).
* **Full ragdoll** with an impulse at the exact hit point.
* **Flinch on hit** (partial ragdoll): only the hit arm, head or upper body goes
  limp for a moment and blends back, the character keeps standing.
* **Explosions:** push every body part away from a point, with fall-off.
* **Keeps momentum:** a running character tumbles forward instead of dropping on
  the spot.
* **Get up:** the character is moved to where the body lies (onto the floor,
  facing the right way), then blends from the ragdoll pose back to animation.
  Optional face-up / face-down get-up animations.
* **Cheap when still:** once a body stops moving it is put to sleep (or frozen
  into static colliders), and wakes up again when something hits it.
* **Budget:** at most `max_active_ragdolls` move at once; the oldest one is
  settled when a new one starts.
* **Hitboxes:** optional kinematic hitboxes that follow the animation, so a ray
  can tell which body part was hit while the character is alive.
* **Stable:** joint limits that bend knees and elbows the right way only, mass
  ratios the solvers like, strong hits shared between body parts so hands and
  feet are never torn off, a spin limit for light parts, and a joint guard
  that puts a body part back if the solver ever pulls it off its joint.

## Install

1. Copy `addons/bala_ragdoll` into your project's `addons` folder.
2. Project > Project Settings > Plugins: enable **Bala Ragdoll**.

## Set up a character (1 minute)

1. Open your character scene (for example a `CharacterBody3D` with your model).
2. Add a child node: **BalaRagdoll**.
3. In the inspector set **Skeleton** (or leave it empty: the first `Skeleton3D`
   under the parent is used), **Animation Player** and **Character Body**.
4. Press **Build ragdoll**. Save. That's it.

If your model is an instanced `.glb` / `.tscn`, the button switches on
"Editable Children" for it, because Godot only saves added nodes that way.
The button works with undo / redo (undo leaves "Editable Children" on).

You can also skip step 4: with `build_at_runtime_if_missing` on (the default)
the ragdoll is built when the game starts.

## Use it from code

```gdscript
@onready var ragdoll: BalaRagdoll = $BalaRagdoll

func die(hit_dir: Vector3, hit_pos: Vector3) -> void:
	ragdoll.ragdoll(hit_dir * 80.0, hit_pos)   # impulse in N*s at the hit point

func on_bullet(hit_dir: Vector3, hit_pos: Vector3) -> void:
	ragdoll.hit(hit_dir * 40.0, hit_pos)       # flinch while alive, push once down

func on_grenade(origin: Vector3) -> void:
	ragdoll.explode(origin, 300.0, 5.0)        # impulse, radius

func revive() -> void:
	ragdoll.recover()                          # move to the body, blend back to animation
```

Find the character from a raycast (works for the character's capsule and for any
body part):

```gdscript
var hit := space.intersect_ray(query)
var r := BalaRagdoll.from_collider(hit.collider)
if r:
	r.hit(dir * 40.0, hit.position)
```

Your movement script should stop while the character is down:

```gdscript
func _physics_process(delta):
	if ragdoll.is_ragdoll():
		return
	...
```

### API

| Method | What it does |
|---|---|
| `ragdoll(impulse = ZERO, hit_position = INF, bone_name = &"")` | Full ragdoll. Also pushes a ragdoll that is already down. |
| `hit(impulse, hit_position = INF, bone_name = &"")` | Flinch while alive, push when down. |
| `explode(origin, impulse, radius, knock_down = true)` | Push away from a point. |
| `recover(blend_time = -1)` | Get up and blend back to animation. |
| `reset()` | Back to animation at once (respawn, pooling). |
| `settle()` | Put the ragdoll to sleep / freeze it now. |
| `is_ragdoll()`, `is_face_up()`, `state` | Current state. |
| `get_ragdoll_position()` | World position of the hips (for cameras). |
| `get_body_for_bone(name)`, `get_physical_bones()` | The `PhysicalBone3D` nodes. |
| `get_bone_for_role(role)` | Bone name for a body part on any rig, e.g. `get_bone_for_role("l_lower_arm")`. |
| `BalaRagdoll.from_collider(collider)` | The ragdoll that owns a collider. |
| `BalaRagdoll.active_count()` | How many ragdolls are moving right now. |

Signals: `ragdoll_started`, `ragdoll_settled`, `recovery_started(face_up)`,
`recovered`, `hit_reaction_started(bone_name)`.

States: `ANIMATED`, `HIT_REACTION`, `RAGDOLL`, `SETTLED`, `RECOVERING`.

### Main settings

| Setting | Default | Meaning |
|---|---|---|
| `detail` | MEDIUM | FULL 15 / MEDIUM 11 / LOW 9 bodies. Rebuild after changing. |
| `total_mass` | 70 kg | Spread over the body parts like a real body. |
| `thickness` | 1.0 | Makes the collision shapes fatter or thinner. |
| `joint_looseness` | 1.0 | Larger = floppier joints. |
| `bone_overrides` | {} | Fix detection by hand, e.g. `{"l_upper_arm": "arm_L"}`. |
| `inherit_velocity` | on | A moving character keeps its speed when it falls. |
| `knee_buckle` | 1 m/s | Bends the knees when a standing character goes limp, so it collapses instead of staying folded over on straight legs. 0 = off. |
| `hit_reaction_time` / `hit_reaction_influence` | 0.5 s / 0.9 | Length and strength of a flinch. |
| `max_hit_speed` | 10 m/s | A hit stronger than this is shared with the parent parts. |
| `keep_hitboxes` | off | Body parts follow the animation as hitboxes while alive. |
| `recover_blend_time` | 0.6 s | Blend from ragdoll pose to animation. |
| `get_up_face_up_animation` / `get_up_face_down_animation` / `idle_animation` | empty | Animations to play when getting up. |
| `settle_mode` | SLEEP | SLEEP (wakes on hits) or FREEZE (static, cheapest). |
| `settle_speed` / `settle_time` | 0.15 m/s / 0.6 s | When a body counts as still. |
| `max_ragdoll_time` | 8 s | Settle anyway after this long. |
| `max_active_ragdolls` | 6 | Budget of moving ragdolls (0 = no limit). |
| `max_angular_speed` | 25 rad/s | Spin limit for body parts. |
| `self_collision` | off | Body parts collide with each other (more cost). |
| `joint_guard` | on | Puts a body part back on its joint if the solver tears it off in a hard hit. |

## Mobile tips

* Use **LOW** or **MEDIUM** detail, keep `max_active_ragdolls` at 3 to 6.
* Keep `settle_mode = SLEEP` (or FREEZE for corpses that should never move).
* Leave `self_collision` and `keep_hitboxes` off unless you need them.
* Use the character's own capsule for shooting while it is alive; `from_collider`
  finds the ragdoll from it.

## Demo

Open the project and run it (`examples/demo.tscn`):

* Click / tap: shoot. Shift+click or double tap: knock down.
* E: explosion, K: everyone down, R: everyone up, A: automatic get up,
  T: slow motion, arrow keys: camera.

## Tests

The project has automated tests (106 checks in the game, 14 in the real editor): bone detection for six naming
styles, the three detail levels, bodies matching the rest pose, falls and
settling, impulse direction, momentum, flinches, getting up, the budget, sleep
and freeze, explosions, raycast lookup, joint limits over 10 hard falls (no
knee or elbow bending backwards, no joints tearing apart), scaled characters,
non-humanoid rigs, saving a built ragdoll in a scene, reuse, the demo scene
and a frame-time comparison. The game checks run twice: on the rounded example
mannequin (Rigify bone names) and on a simple box mannequin in `tests/fixtures/`
(Godot humanoid bone names).

```bash
godot --headless --path . --fixed-fps 60 -s res://tests/run_tests.gd
# one or more tests only:
BALA_TEST=test_explode,test_joint_limits godot --headless --path . --fixed-fps 60 -s res://tests/run_tests.gd
# the same checks on the box mannequin:
BALA_CHARACTER=res://tests/fixtures/box_character.tscn godot --headless --path . --fixed-fps 60 -s res://tests/run_tests.gd
# the inspector button, undo/redo and saving, inside the real editor:
tests/run_editor_check.sh /path/to/godot
```

Results on 2026-12-17: all checks pass for both mannequins on Godot 4.3, 4.5.1 and 4.7 with
GodotPhysics, and on 4.5.1 and 4.7 with Jolt (Jolt is built into Godot from 4.4).
The editor check passes on 4.3, 4.5.1 and 4.7.

What the tests do **not** cover: how the motion looks and feels (that needs a
human eye), real phones (frame times were measured on a desktop CPU only), and
real third-party models (Mixamo, Unreal and the others were tested with
generated skeletons that use their bone names, not with downloaded models).

Known engine message: Godot 4.3 in headless mode prints
`Parameter "m" is null` from its dummy renderer when a skinned mesh is shown.
It comes from the engine, not from this addon, and does not happen with a
real renderer.

## How it works (short)

`BalaRagdollBuilder` reads the skeleton's rest pose, finds the humanoid bones
(`BalaRagdollBoneMap`), and creates a `PhysicalBoneSimulator3D` with one
`PhysicalBone3D` per body part: boxes for pelvis and torso, a sphere for the
head, capsules for limbs. Elbows and knees are hinges that only bend forward,
other joints are cone-twist joints. `BalaRagdoll` drives the simulator: full or
partial simulation, influence blending for flinches, sleeping, and a small
`SkeletonModifier3D` (`BalaRagdollPoseHold`) that holds the last ragdoll pose
and fades it out while the animation takes over.

---

## Қазақша қысқаша

**Bala Ragdoll** — Godot 4 үшін рагдолл (денесі босап құлайтын кейіпкер) аддоны.

* **Орнату:** `addons/bala_ragdoll` папкасын жобаңызға көшіріп, Project Settings >
  Plugins ішінен **Bala Ragdoll**-ды қосыңыз.
* **Баптау:** кейіпкерге **BalaRagdoll** түйінін қосып, инспектордағы
  **Build ragdoll** батырмасын басыңыз. Сүйектердің аты өзі танылады (Mixamo,
  Unreal, VRM, Rigify және т.б.).
* **Кодтан:** `ragdoll(...)` толық құлату, `hit(...)` оқ тигенде селт ету,
  `explode(...)` жарылыс, `recover()` орнынан тұру.
* **Телефонға:** LOW немесе MEDIUM деңгейін алыңыз, `max_active_ragdolls` 3–6
  болсын. Қозғалмай қалған дене "ұйықтайды", сондықтан ресурс жемейді.
* **Мысал:** `examples/demo.tscn` іске қосыңыз. Тінтуірмен басу — ату, Shift+басу —
  құлату, E — жарылыс, K — бәрін құлату, R — бәрін тұрғызу.
* **Тексерілді:** Godot 4.3, 4.5.1, 4.7; GodotPhysics және Jolt. Нақты
  телефонда және сыртқы модельдермен тексерілген жоқ.

* **1.1.0 жаңасы:** мысалда енді дөңгелек, адамға ұқсас манекен (Quaternius, CC0).
  Тік тұрған кейіпкер құлағанда тізесі бүгіледі, қатты соққыда қол-аяқ
  буынынан ажырамайды, сақталған сахна дұрыс құлайды.

Лицензия: MIT. Мысалдағы манекен: CC0 (Quaternius Universal Animation Library).

---

## Changelog

**1.1.0 (2026-12-17)**

* The example scene uses a rounded CC0 mannequin (Quaternius Universal Animation
  Library) instead of the box mannequin. The box mannequin moved to
  `tests/fixtures/` and the tests run on both.
* New `knee_buckle` setting: a standing character that goes limp bends at the
  knees and collapses instead of staying folded over on straight legs.
* New `joint_guard` setting: a body part that the solver pulls off its joint in
  a hard hit is put back.
* Joints are rebuilt from the rest pose when the ragdoll starts. A scene saved
  while the skeleton was posed could pull the forearms off on the first step.
* New `get_bone_for_role(role)` to find a body part's bone on any rig.
* Demo: auto get up no longer misses a character, new camera and prop layout.

**1.0.0 (2026-12-16)**

* First release.
