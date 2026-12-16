# Bala Destruction

Destruction and explosions for **Godot 4.3+**: walls, crates, barrels and pillars that break into real 3D pieces, explosions that push and damage everything around them, and debris that stays cheap enough for phones.

Pure GDScript, no C++ module, no extra downloads. MIT license.

![Wall blast](screenshots/2_wall_blast.jpg)
![Chain reaction](screenshots/3_chain_reaction.jpg)

## Features

- **Voronoi fracture** of any mesh into 2 to 128 convex pieces. Outer faces keep the original texture (UVs are carried over), inner faces get their own "inside" material.
- **Bake in the editor** (one click in the inspector) so breaking costs almost nothing in game, or **fracture at runtime** with smaller pieces near the hit.
- **`BalaDestructible`** node: health, damage threshold, break on hard impact, break sound, a scene to spawn on break (for example an explosion, which gives chain reactions), signals `damaged` and `broken`.
- **`BalaExplosion`** node: radial push with falloff, damage, upward lift, optional cover check (walls block the blast), delay, built-in particles and flash, sound. Pushes `RigidBody3D` and `PhysicalBone3D` (ragdolls), and calls `apply_damage` on anything that has it, so your own characters and vehicles react too.
- **`BalaDebris`** manager: a hard limit on live pieces (the oldest go first), lifetime with shrink-out, node pooling, a kill height. Cleared with the scene.
- Undo/redo for baking in the editor, plus **Project > Tools > Bala Destruction: Bake selected**.
- Example scene: a brick wall, two stone pillars, two stacks of crates, explosive barrels and balls. Tap or click to explode, switch to gun mode, three blast sizes, works with touch.

## Install

1. Copy `addons/bala_destruction` into your project's `addons` folder.
2. **Project > Project Settings > Plugins**, enable **Bala Destruction**.

To try the example, open this folder as a project in Godot 4.3 or newer and press Play.

## Quick start

### Something that breaks

```
BalaDestructible          <- add this node
└── StaticBody3D          (or RigidBody3D for crates and barrels)
    ├── MeshInstance3D
    └── CollisionShape3D
```

1. Add a `BalaDestructible` node and put your normal object under it.
2. Set `Piece Count` and an `Interior Material`.
3. Press **Bake Fracture** in the inspector. The pieces are stored in `Fracture Data`. Save it as a `.tres` file if several objects use the same mesh (the example crates and barrels share one file each).

Hit it from code:

```gdscript
# amount, where it was hit, push
$Crate.apply_damage(40.0, hit_position, bullet_direction * 5.0)

# or break it right away
$Crate.break_apart()
```

### An explosion

Instance a `BalaExplosion` where it should go off. By default it explodes when it enters the tree and frees itself afterwards. Or from code:

```gdscript
BalaExplosion.spawn(self, position, 4.0, 25.0, 80.0)  # radius, force, damage
```

### Your own things take damage too

Any node hit by an explosion (or one of its parents, up to `damage_parent_depth`) that has this method gets called:

```gdscript
func apply_damage(amount: float, hit_position: Vector3, impulse: Vector3) -> void:
    health -= amount
```

Change the method name with `damage_method` on the explosion.

### Chain reactions

Make a small scene with a `BalaExplosion` (for example with `delay` 0.1) and set it as `Spawn On Break` on a barrel. When the barrel breaks, the explosion goes off where it stood and can break the next barrel.

### Code-only fracture

```gdscript
var data := BalaFracture.fracture(mesh, 12, 7, {"impact_point": hit_local, "impact_bias": 0.6})
ResourceSaver.save(data, "res://my_wall_pieces.tres")
```

## Tips for phones

- **Bake** everything you can. Runtime fracture of a simple box is a few milliseconds, but a high-poly mesh can take much longer.
- Lower the debris limit in an autoload: `BalaDebris.max_active_pieces = 60`.
- Put debris on its own physics layer and leave that layer out of `piece_collision_mask`, so pieces collide with the world but not with each other.
- Keep `piece_cast_shadows` off (the default), raise `skip_pieces_smaller_than` to drop tiny chips, and shorten `piece_lifetime`.
- Fracture a low-poly version of the mesh. Pieces only need the silhouette.

## Measured numbers

Desktop CPU, Godot 4.5.1, headless (no rendering):

| What | Time |
| --- | --- |
| Fracture a box into 12 pieces | about 6 ms |
| Fracture a 16-sided cylinder into 12 pieces | about 13 ms |
| Fracture the default sphere into 16 pieces | about 0.55 s (bake this one) |
| Runtime fracture and spawn of 9 pieces | about 4 ms |
| Break the baked wall (40 pieces) with a blast | about 4 ms |
| Whole physics frame with 94 pieces flying | median 3 ms, worst 16 ms |

Run `godot --headless --fixed-fps 60 --path . -s res://tools/perf.gd` to measure on your machine. Phones are several times slower than a desktop CPU, so test on your target device.

## Limitations

- Concave meshes (an L shape, a chair) fracture as their **convex hull**. Split such objects into convex parts, each with its own `BalaDestructible`.
- On curved surfaces the carried-over UVs are close, not exact.
- Pieces from runtime fracture are made when the object breaks, so give big runtime objects a small `piece_count` or bake them.
- The example scene files are saved with Godot 4.3, so the project needs 4.3 or newer.

## Tests

```
tests/run_tests.sh /path/to/godot
```

136 checks: piece volumes add up to the original, every piece is inside the mesh, UVs and face winding, bake, save and load, damage and breaking, pooling and limits, explosion falloff, a character that is its own damage receiver, cover, chain reactions and the example scene. They pass on Godot 4.3 and 4.5.1, and 1.0.1 was also run on Godot 4.7. The editor plugin (bake button, menu, undo) was also checked in the editor on both versions.

Not tested: speed on a real phone, the Mobile (Vulkan) renderer on a GPU (screenshots were made with the Compatibility renderer and software OpenGL, which is why the FPS counter in them is low), and how the sounds play.

## Folders

- `addons/bala_destruction/` the plugin. This is all you need to copy.
- `example/` demo scene, textures and sounds.
- `tests/` automated tests.
- `tools/build_example.gd` rebuilds the example scene, `tools/screenshot.gd` makes the screenshots, `tools/perf.gd` measures speed.

## Credits

All textures, sounds and icons were made for this project and are released with it (MIT, or CC0 if you prefer for the assets).

## Қазақша қысқаша

**Bala Destruction** — Godot 4.3+ үшін қирау және жарылыс жүйесі. Қабырға, жәшік, бөшке, бағана нағыз 3D бөлшектерге бөлінеді, жарылыс айналасындағының бәрін итеріп, зақым береді, ал сынықтар телефонда да жеңіл жұмыс істейді.

Орнату: `addons/bala_destruction` қалтасын жобаңыздың `addons` қалтасына көшіріп, **Project Settings > Plugins** ішінен **Bala Destruction** қосыңыз.

Қолдану:
1. `BalaDestructible` түйінін қосып, астына кәдімгі объектіңізді (StaticBody3D немесе RigidBody3D, MeshInstance3D, CollisionShape3D) салыңыз.
2. Инспектордағы **Bake Fracture** батырмасын басыңыз. Бөлшектер алдын ала есептеліп сақталады.
3. Жару үшін: `BalaExplosion.spawn(self, position, 4.0, 25.0, 80.0)` немесе сахнаға `BalaExplosion` түйінін қойыңыз.
4. Өз кейіпкеріңізге зақым алғызу үшін оған `apply_damage(amount, hit_position, impulse)` функциясын жазыңыз.

Телефонға кеңес: бөлшектерді алдын ала bake етіңіз, `BalaDebris.max_active_pieces` санын азайтыңыз, сынықтардың көлеңкесін өшірулі қалдырыңыз.

Лицензия: MIT, тегін, кез келген ойынға, коммерциялық ойынға да қолдануға болады.

## Changelog

**1.0.1 (2026-12-17)**

* Fix: an explosion now damages a body that is itself the damage receiver, such as a `CharacterBody3D` player with an `apply_damage` function. Before, such a body was skipped.

**1.0.0 (2026-12-16)**

* First release.
