# Adding animations

The library grows by **sets**. A set is one skeleton plus all its clips. New humans go in `humans/`, animals in `animals/` (one set per kind of skeleton: `animals/horse/`, `animals/sheep/`, `animals/wolf/` ...).

## Rules

1. **License:** only CC0 or your own work (which you release as CC0). No "free for personal use", no store licenses that forbid redistribution (for example Epic/Fab samples, Mixamo). Write the source, author and link in `spec.json` and in `/CREDITS.md`.
2. **One rest pose per set:** every source file in a set must have the same rest pose as the base skeleton. The builder checks this and stops if not. A rig with other bone names is fine: give a `bone_map`. A rig with a different rest pose must be retargeted in Blender first.
3. **Names:** keep the original clip name when a clip is copied as it is. Name your own edits `BK_<Action>` (CamelCase, English). End a looping clip with `_Loop`, a clip with root motion with `_RM`.
4. **30 fps, metres, Y up** (glTF default). Edited clips are resampled at 30 fps, every part is a whole number of frames.
5. **Don't edit generated files by hand** (`*.glb`, `*.fbx`, `bvh/`, `clips.json`, `CLIPS.md`). Change `spec.json` and rebuild.

## Steps

1. Put the source files (GLB from Blender: File > Export > glTF 2.0, "Animation" on) in a folder of the repository, with their license text next to them. Use `third_party/` for files you only need for the build.
2. Make `library/<category>/<set>/spec.json`. Copy `humans/ual_mannequin/spec.json` and change it:

   ```json
   {
     "name": "BalaKod_Horse",
     "title": "Horse",
     "category": "animals",
     "fps": 30,
     "base": "third_party/horse/horse.glb",
     "sources": {
       "main": { "file": "third_party/horse/horse.glb", "author": "...", "license": "CC0-1.0", "url": "...", "bone_map": null }
     },
     "import_all": ["main"],
     "clips": {
       "BK_Gallop_InPlace": { "source": "main", "anim": "Gallop_RM", "in_place": true, "loop": true, "note": "..." }
     },
     "composites": {
       "BK_JumpFence": { "parts": [["Jump_Start", 0.0, 0.5], ["Jump_Land", 0.0, 0.6]], "note": "..." }
     }
   }
   ```

   - `base`: the file whose model and skeleton go into the set.
   - `import_all`: sources whose clips are all copied as they are (the first source wins when two have the same clip name).
   - `clips`: edited copies. `trim: [from, to]` in seconds, `in_place: true` holds the `root` bone still, `reverse: true` plays the clip backwards (a forward walk becomes a backward walk).
   - `composites`: new clips glued from pieces of other clips: `[clip, from, to]`, or `[clip, from, to, seconds]` to stretch a piece (`from == to` holds a pose).
3. Build, export FBX, check (from `library/tools/`, with Node 18+ and Python with the `bpy` package from PyPI, tested with bpy 5.3; inside a Blender install use `blender -b -P script.py -- args`):

   ```sh
   cd library/tools
   npm install
   node build.mjs ../animals/horse/spec.json
   python3 blender_fbx.py ../animals/horse/BalaKod_Horse.glb
   ```
4. <a id="check"></a>Check, all must pass:

   ```sh
   node validate.mjs ../animals/horse/BalaKod_Horse.glb                       # glTF validator: 0 errors
   python3 verify.py ../animals/horse                                          # Blender: GLB vs BVH vs FBX vs sources, under 5 mm
   node test_threejs.mjs ../animals/horse/BalaKod_Horse.glb ../animals/horse/clips.json   # web: every clip plays
   ```
5. Add the set to the table in `library/README.md` and send a pull request with the source files, `spec.json` and the generated files.

## Қазақша қысқаша

Жаңа анимация қосу үшін: дереккөз файлын (CC0 немесе өз жұмысыңыз) репоға салыңыз, `spec.json` жазыңыз, сосын `build.mjs`, `blender_fbx.py` іске қосып, үш тексеруден өткізіңіз. Жануарлар `animals/<жануар>/` папкасына түседі. Өзіңіз өзгерткен анимацияның аты `BK_` деп басталады, қайталанатыны `_Loop` деп бітеді.
