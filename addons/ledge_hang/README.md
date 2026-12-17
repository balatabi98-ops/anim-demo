# Ledge Hang (Godot 4.6+)

## Қазақша

Кез келген `CharacterBody3D` үшін жиекке асылу жүйесі. Кейіпкер ауада болғанда қолы жететін жиекті ұстайды, асылып тұрады, жиекпен оңға-солға жылжиды, үстіне шығады немесе жиекті жібереді. Қолдар жиекке `TwoBoneIK3D` арқылы дәл қойылады (Godot 4.6 және жаңасы).

### Не істейді
- **Ұстау.** Ауада жиек аяқтан 1.5–2.2 м биік болса және кейіпкер қабырғаға қарап тұрса, жиекті ұстайды. Аласа жиектерге (аяқ жерге тиіп қалатын) асылмайды, оларға `TraversalVault` (mantle) қолданылады.
- **Асылу.** Дене жиектен `hang_depth` төмен, қабырғадан `hang_wall_distance` қашықтықта тұрады.
- **Жылжу.** Джойстикті жиекке параллель қиса, кейіпкер жиекпен жылжиды. Жиектің шетіне жеткенде немесе кедергі кездессе, тоқтайды. Қолдар кезекпен адым басады: алдымен жылжу жағындағы қол.
- **Үстіне шығу.** Алдымен тартылады (қол жиекте қалып, шынтақ бүгіледі), сосын жиектен асып, үстіне тұрады. Үстінде орын болмаса, шықпайды.
- **Жіберу.** Джойстикті қабырғадан кері тартса немесе `drop` батырмасын басса, жиекті жібереді. Қайта ұстауға дейін `regrab_cooldown` уақыт өтеді.

### Қосу
1. `LedgeHang` түйінін `CharacterBody3D`-ның баласы етіп қосыңыз.
2. Кейіпкер ауада болғанда әр physics кадрда шақырыңыз:
   ```gdscript
   if not is_on_floor() and $LedgeHang.try_grab(facing_dir, move_dir):
       return # асылу басталды
   ```
3. Асылып тұрғанда денені өзіңіз қозғамаңыз, тек кіріс беріңіз:
   ```gdscript
   if $LedgeHang.is_active():
       $LedgeHang.update_input(move_dir, Input.is_action_just_pressed("jump"), Input.is_action_just_pressed("crouch"))
       return
   ```
4. Анимацияны сигналдардан қосыңыз:
   - `hang_started(info)`: асылу позасы;
   - `climb_started(pull, over)`: тартылу басталды;
   - `climb_over_started(duration)`: жиектен асу клипі;
   - `hang_finished(climbed)`: climbed true болса үстінде тұр, false болса құлап барады.
5. Қол IK керек болса, `skeleton` қасиетіне кейіпкердің `Skeleton3D` түйінін беріңіз. Сүйек аттары `left_arm` / `right_arm` ішінде беріледі (әдепкісі: UE/Quaternius аттары `upperarm_l`, `lowerarm_l`, `hand_l`).

### Негізгі баптаулар
| Баптау | Мағынасы |
|---|---|
| `grab_min_height`, `grab_max_height` | Жиек аяқтан осы аралықта болса, қол жетеді |
| `hang_depth`, `hang_wall_distance` | Асылғандағы дененің орны |
| `shimmy_speed` | Жиекпен жылжу жылдамдығы |
| `pull_duration`, `over_duration`, `over_reach` | Үстіне шығу уақыттары және жиектен қаншалық ішке шығатыны |
| `hand_spacing`, `hand_up_offset`, `hand_out_offset` | Қолдың жиектегі орны |
| `hand_step_time`, `hand_step_distance` | Жылжығандағы қол адымы |

### Демо
`addons/ledge_hang/demo/ledge_demo.tscn` ашыңыз. Мұнда анимациясыз капсула бар, ал қолдардың орнын екі шар көрсетеді. Басқару: көрсеткілер – жүру және жиекпен жылжу, Space/Enter – секіру және үстіне шығу, төмен көрсеткі – жиекті жіберу.

### Шектеулер
- Бұрыштан айналып жылжымайды, жиек бұрышқа жеткенде тоқтайды.
- Асылу позасы мен жылжу қимылы IK арқылы жасалады, оларға арнайы анимация клипі қажет емес. Сондықтан көрінісі нақты адамнан жазылған (mocap) анимациядай емес. Өз асылу клиптеріңіз болса, `hang_started` сигналынан қосыңыз.
- Қабырға тік болуы керек (еңіс бетке асылмайды).

---

## English

A ledge hang system for any `CharacterBody3D`. While airborne the character grabs a ledge within reach, hangs, shimmies left and right, climbs up or lets go. The hands are placed exactly on the edge with `TwoBoneIK3D` (Godot 4.6+).

### Features
- **Grab:** a ledge 1.5–2.2 m above the feet, while facing the wall. Low ledges (feet would touch the ground) are left to `TraversalVault` (mantle).
- **Hang:** the body sits `hang_depth` below the top and `hang_wall_distance` from the wall.
- **Shimmy:** stick along the ledge moves the character; it stops at the end of the ledge or at an obstacle. The hands step in turn, leading hand first.
- **Climb up:** a pull-up with the hands pinned on the edge, then over the edge onto the top. Only when there is room to stand.
- **Let go:** pull the stick away from the wall or press `drop`. `regrab_cooldown` prevents an instant re-grab.

### Setup
1. Add a `LedgeHang` node as a child of your `CharacterBody3D`.
2. Every airborne physics frame:
   ```gdscript
   if not is_on_floor() and $LedgeHang.try_grab(facing_dir, move_dir):
       return # now hanging
   ```
3. While active, do not move the body; just feed input:
   ```gdscript
   if $LedgeHang.is_active():
       $LedgeHang.update_input(move_dir, Input.is_action_just_pressed("jump"), Input.is_action_just_pressed("crouch"))
       return
   ```
4. Drive animation from the signals:
   - `hang_started(info)`: switch to the hang pose;
   - `climb_started(pull, over)`: the pull-up has begun;
   - `climb_over_started(duration)`: start the over-the-edge clip;
   - `hang_finished(climbed)`: climbed true means standing on top, false means falling.
5. For hand IK set `skeleton` to your character's `Skeleton3D`. Bone names live in `left_arm` / `right_arm` (defaults are the UE / Quaternius names `upperarm_l`, `lowerarm_l`, `hand_l`).

### Main settings
| Setting | Meaning |
|---|---|
| `grab_min_height`, `grab_max_height` | Ledge height above the feet that the hands can reach |
| `hang_depth`, `hang_wall_distance` | Body placement while hanging |
| `shimmy_speed` | Shimmy speed |
| `pull_duration`, `over_duration`, `over_reach` | Climb timing and how far in from the edge the climb ends |
| `hand_spacing`, `hand_up_offset`, `hand_out_offset` | Hand placement on the edge |
| `hand_step_time`, `hand_step_distance` | Hand steps while shimmying |

### Demo
Open `addons/ledge_hang/demo/ledge_demo.tscn`: a capsule without animation, with two spheres showing the hand targets. Arrows move and shimmy, Space/Enter jumps and climbs up, Down lets go.

### Limitations
- No shimmying around corners; it stops at a corner.
- The hang pose and the shimmy are made with IK and need no dedicated clips, so they do not look like motion capture. If you have hang clips, start them from `hang_started`.
- Walls must be vertical (no hanging from slopes).
