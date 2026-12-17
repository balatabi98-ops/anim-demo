# Ladder Climb (Godot 4)

**KZ.** Баспалдақ (саты) және оған өрмелеу.
- `Ladder` (Node3D) – биіктігі мен енін қойсаң, бағандары мен басқыштарын өзі салады, `ladder` тобына кіреді.
- `LadderClimb` (Node, кейіпкердің ішіне) – баспалдаққа қарай жүрсең ұстайды, жоғары/төмен өрмелейді, үстіне жеткенде жиектен асып шығады, ▲ – секіріп түсу. Қол мен аяқ басқыштарға `TwoBoneIK3D` арқылы қойылады (диагональ қадам: сол қол + оң аяқ, сосын керісінше).
- Сигналдар: `ladder_started`, `exit_started(duration)`, `ladder_finished(on_top)`.

**EN.** A ladder node that builds its own rails and rungs, and a climb controller.
- `Ladder` (Node3D): set `height`, `width`, `rung_spacing`; joins group `ladder`.
- `LadderClimb` (Node, child of the character): `try_attach(move_dir)` from your controller, then `update_input(move, jump)` each frame while `is_active()`. Hands and feet are placed on rungs with `TwoBoneIK3D` in a diagonal gait; at the top it climbs over and stands up.
- Signals: `ladder_started`, `exit_started(duration)`, `ladder_finished(on_top)`.

MIT.
