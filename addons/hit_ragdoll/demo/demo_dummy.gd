extends CharacterBody3D
## Демо кейіпкері: тек ауырлық күші, өзі жүрмейді. Demo dummy: gravity only.

@export var gravity := 15.0

@onready var hr: HitRagdoll = $HitRagdoll


func _physics_process(delta: float) -> void:
	if hr.is_busy():
		velocity = Vector3.ZERO
		return
	if not is_on_floor():
		velocity.y -= gravity * delta
	# Жеңіл соққыдан кейінгі ығысуды баяулату. Damp the small knockback.
	velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
	move_and_slide()
