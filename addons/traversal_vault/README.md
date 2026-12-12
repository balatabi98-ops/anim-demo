# Traversal Vault (Godot 4)

## Қазақша

**Не істейді:** `CharacterBody3D` кейіпкеріне екі қозғалыс қосады:
- **Vault** – жұқа аласа кедергіден (0.35–1.35 м) секіріп өту, жылдамдықты сақтап.
- **Mantle** – қалың кедергінің үстіне шығу (0.35–2.25 м).

Кедергінің биіктігі мен қалыңдығын өзі өлшейді (физикалық сәулелермен), қону орнының бос екенін тексереді, денені жолмен жылжытады. Анимацияға тәуелсіз: сигнал арқылы кез келген анимацияны қоса аласыз.

**Қосу жолы:**
1. `addons/traversal_vault` папкасын жобаңызға көшіріңіз.
2. `CharacterBody3D` ішіне жаңа `Node` қосып, оған `traversal_vault.gd` скриптін беріңіз (немесе түйін тізімінен `TraversalVault` таңдаңыз).
3. Секіру басылғанда:
   ```gdscript
   if not $TraversalVault.try_start(move_direction):
       velocity.y = jump_velocity
   ```
4. `$TraversalVault.is_active()` true болғанда өз қозғалысыңызды тоқтатыңыз.
5. `traversal_started(kind, duration, info)` сигналынан анимацияны қосыңыз.

**Демо:** `addons/traversal_vault/demo/vault_demo.tscn` ашып, F6 басыңыз.

**Негізгі баптаулар:** `max_vault_height`, `max_vault_depth`, `max_mantle_height`, `reach_distance`, `vault_duration`, `collision_mask`, `debug_draw`.

**Жолды анимацияға сәйкестендіру (Path shape):** дене жүретін жолдың уақытын анимацияңызға қарай баптаңыз (мәндер – өту уақытының үлесі, 0..1):
- `vault_apex_time` – дене кедергінің дәл үстінде болатын сәт.
- `vault_land_time` – аяқ жерге тиетін сәт (қалған уақытта қону анимациясы ойнайды).
- `vault_clearance` – ең биік нүктеде дене кедергіден қаншалықты жоғары. Тізені көтеріп секіретін анимацияға теріс мән қойыңыз (мысалы `-0.5`).
- `mantle_reach_time`, `mantle_over_time` – қол жиекке жететін және дене жиектен асатын сәттер.
Әдепкі мәндер бұрынғы әрекетті сақтайды. Зертханадағы мысал: `0.33 / 0.58 / -0.5 / 0.25 / 0.72`.

## English

**What it does:** adds two traversal moves to any `CharacterBody3D`:
- **Vault** – hop over thin, low obstacles (0.35–1.35 m) keeping momentum.
- **Mantle** – climb onto deeper obstacles (0.35–2.25 m).

It measures obstacle height and depth with physics ray casts, checks that the landing spot is free with a capsule query, then moves the body along a keyed path. It is animation-agnostic: hook any animation to the signals.

**Setup:**
1. Copy `addons/traversal_vault` into your project.
2. Add a `Node` under your `CharacterBody3D` with `traversal_vault.gd` (or pick `TraversalVault` in the Add Node dialog).
3. On jump:
   ```gdscript
   if not $TraversalVault.try_start(move_direction):
       velocity.y = jump_velocity
   ```
4. Skip your own movement while `$TraversalVault.is_active()` is true.
5. Play your animation from `traversal_started(kind, duration, info)`; `traversal_finished(kind)` fires at the end.

**Demo:** open `addons/traversal_vault/demo/vault_demo.tscn` and press F6.

**Path shape (match the motion to your clips):** fractions of the traversal time:
- `vault_apex_time` – when the body is over the obstacle.
- `vault_land_time` – when the feet touch down; the body then holds still while your landing plays.
- `vault_clearance` – body origin height above the top at the apex; use a negative value (e.g. `-0.5`) for tuck-jump clips with the knees pulled up.
- `mantle_reach_time`, `mantle_over_time` – when the hands reach the ledge and when the body passes the edge.
Defaults keep the original behaviour. The lab uses `0.33 / 0.58 / -0.5 / 0.25 / 0.72`.

**API:** `try_start(dir) -> bool`, `analyze(dir) -> Dictionary`, `is_active()`, `get_kind()`, `get_progress()`, `get_direction()`, `cancel()`.

Requires Godot 4.7+. Works with Forward+, Mobile and Compatibility renderers.
