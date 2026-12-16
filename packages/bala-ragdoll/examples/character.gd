extends CharacterBody3D
## Tiny demo character: plays Idle or walks forward (+Z, the model's front),
## falls with gravity, and stops all control while it is a ragdoll.

@export var walk := false
@export var walk_speed := 1.4
@export var turn_speed := 0.0

@onready var ragdoll: BalaRagdoll = $BalaRagdoll
@onready var anim: AnimationPlayer = $Mannequin/AnimationPlayer


func _ready() -> void:
	for a in ["Idle", "Walk"]:
		if anim.has_animation(a):
			anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	anim.play("Walk" if walk else "Idle")
	ragdoll.idle_animation = &"Walk" if walk else &"Idle"


func _physics_process(delta: float) -> void:
	if ragdoll.state != BalaRagdoll.State.ANIMATED and ragdoll.state != BalaRagdoll.State.HIT_REACTION:
		return
	if not is_on_floor():
		velocity += get_gravity() * delta
	else:
		velocity.y = 0.0
	if walk:
		rotate_y(turn_speed * delta)
		var fwd := global_transform.basis.z.normalized()
		velocity.x = fwd.x * walk_speed
		velocity.z = fwd.z * walk_speed
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	move_and_slide()
