# Hit Ragdoll (Godot 4.7)

## Қазақша

**Не істейді:** қаңқасы (`Skeleton3D`) бар `CharacterBody3D` кейіпкеріне соққыға жауап қосады:
- **Жеңіл соққы** – кейіпкер құламайды, тек денесі мен қолдары соққы бағытына қарай серпіліп, орнына қайтады (серіппе есебі, физикалық денесіз, телефонға жеңіл).
- **Күшті соққы** – толық ragdoll: дене физикамен құлайды, соққы тиген жерге қосымша итеру беріледі.
- **Биіктен құлау** – кейіпкер тым жылдам құласа (әдепкі 8.5 м/с, шамамен 2.4 м еркін құлау), ауада ragdoll-ге ауысады.
- **Орнынан тұру** – дене тоқтаған соң шалқасынан не етпетінен жатқанын өзі анықтайды, кейіпкерді жатқан жерге туралап, ragdoll қалпынан тұру анимациясына біртіндеп ауысады.

`PhysicalBone3D` денелерін қаңқаның тыныштық қалпынан өзі жасайды (аяқ-қол капсула, тұлға қорап, бас шар; тізе мен шынтақ – hinge, қалғаны – cone буын). Сүйек аттары әртүрлі болса, `ragdoll_bones` пен `flinch_bones` тізімін өзіңізге қарай беріңіз. Қаңқада дайын `PhysicalBoneSimulator3D` болса, соны пайдаланады.

**Қосу жолы:**
1. `addons/hit_ragdoll` папкасын жобаңызға көшіріп, Project Settings → Plugins ішінде қосыңыз.
2. Кейіпкердің `CharacterBody3D` ішіне `Node` қосып, `hit_ragdoll.gd` скриптін беріңіз (немесе тізімнен `HitRagdoll`).
3. `visual_root` – кейіпкерді бұратын түйін (модельдің ата-анасы). `get_up_back_animation` мен `get_up_front_animation` – тұру анимациялары.
4. Өз контроллеріңізде:
   ```gdscript
   func _physics_process(delta):
       if $HitRagdoll.is_busy():
           return  # құлап жатыр немесе тұрып жатыр
       ...

   $HitRagdoll.get_up_started.connect(func(face_up, duration):
       $AnimationPlayer.play("getup_back" if face_up else "getup_front"))
   ```
5. Соққы беру: `$HitRagdoll.apply_hit(әлемдегі_нүкте, импульс_векторы)`. Доп сияқты заттар үшін `HitProjectile` (`RigidBody3D`) дайын: тиген кезде импульсті өзі береді.

**Демо:** `addons/hit_ragdoll/demo/ragdoll_demo.tscn` ашып, F6 басыңыз. Батырмалар: жеңіл соққы, күшті соққы, доп, 5 м биіктен тастау. Денені тышқанмен басу да соққы береді.

**Негізгі баптаулар:** `strong_hit_impulse` (ragdoll шегі), `fall_ragdoll_speed`, `knockback_scale`, `flinch_bones`, `bone_radius`, `total_mass`, `min_lie_time`, `blend_time`, `ragdoll_layer` / `ragdoll_mask`.

**Қабаттар (әдепкі):** 1 – әлем, 2 – кейіпкер, 3 – ragdoll денелері, 4 – лақтырылатын заттар.

**Шектеулер:** тепе-теңдік сақтайтын «тірі» ragdoll (active ragdoll) жоқ. Тұру анимациясының соңғы кадры жай тұрған қалыпқа ұқсас болуы керек. Godot 4.7, Jolt Physics ұсынылады.

## English

**What it does:** adds hit reactions to any skeletal `CharacterBody3D`:
- **Light hit** – the character stays on its feet; the upper body and arms recoil along the hit and spring back (spring-damper offsets, no rigid bodies, cheap on mobile).
- **Strong hit** – full ragdoll via `PhysicalBoneSimulator3D`, with the impulse applied to the body part that was hit.
- **Hard fall** – falling faster than `fall_ragdoll_speed` (8.5 m/s by default, about a 2.4 m drop) switches to ragdoll mid-air.
- **Get up** – once the body settles it detects back or front, aligns the character root to where the body lies, and blends from the ragdoll pose into the matching get-up animation.

Physical bones are generated from the skeleton's rest pose (capsules for limbs, boxes for the torso, a sphere for the head; hinge joints for knees and elbows, cone-twist elsewhere). For other naming schemes set `ragdoll_bones` and `flinch_bones`. An existing `PhysicalBoneSimulator3D` under the skeleton is used as is.

**Setup:**
1. Copy `addons/hit_ragdoll` into your project and enable it under Project Settings → Plugins.
2. Add a `Node` with `hit_ragdoll.gd` (or pick `HitRagdoll`) under your `CharacterBody3D`.
3. Set `visual_root` (the node you rotate for facing) and the two get-up animations.
4. In your controller, skip movement while `is_busy()` and play the get-up clip from `get_up_started(face_up, duration)`; resume on `recovered`.
5. Call `apply_hit(world_point, impulse)` from your weapons, or use `HitProjectile` (a `RigidBody3D`) that does it on contact.

**Demo:** open `addons/hit_ragdoll/demo/ragdoll_demo.tscn` and press F6.

**Limits:** no active (self-balancing) ragdoll. The last frame of each get-up clip should match your idle pose. Built and tested on Godot 4.7.2 with Jolt Physics.
