# Water Swim (Godot 4)

**KZ.** Су көлемі. `WaterVolume` – өлшемін қойсаң, мөлдір су қорабын салады, `water` тобына кіреді. `WaterVolume.depth_at(tree, point)` нүктенің су бетінен қаншалықты терең екенін береді (су жоқ болса -1). Жүзу логикасының мысалы `scripts/player.gd` ішінде (`_update_swim`): су бетінде қалқу, жүзу, ▼ – сүңгу, жиекке қарап ▲ – судан шығу.

**EN.** A water volume. `WaterVolume` builds a translucent box of the given `size` and joins group `water`. `WaterVolume.depth_at(tree, point)` returns how deep a point is below the surface (-1 when not in water). See `_update_swim` in `scripts/player.gd` of the test game for a swim controller: float at the surface, swim, dive, climb out at an edge.

MIT.
