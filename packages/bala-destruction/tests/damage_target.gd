extends Node3D
## Test helper: records explosion damage calls.
var hits: Array = []


func apply_damage(amount: float, hit_position: Vector3, impulse: Vector3) -> void:
	hits.append([amount, hit_position, impulse])
