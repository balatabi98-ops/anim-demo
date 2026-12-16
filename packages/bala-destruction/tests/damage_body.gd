extends CharacterBody3D
## Test helper: a body that is itself the damage receiver (like a player).
var hits: Array = []


func apply_damage(amount: float, hit_position: Vector3, impulse: Vector3) -> void:
	hits.append([amount, hit_position, impulse])
