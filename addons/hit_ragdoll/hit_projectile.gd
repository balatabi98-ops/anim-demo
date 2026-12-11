class_name HitProjectile
extends RigidBody3D
## Соғатын зат (доп, тас т.б.): HitRagdoll бар кейіпкерге тисе, импульсін береді.
## A thrown object: when it touches a character that has a HitRagdoll, it passes its impulse.
## Импульс = масса × соқтығысқа дейінгі жылдамдық. Impulse = mass × velocity before contact.

## Импульсті күшейту. Multiplier for the delivered impulse.
@export var impulse_scale := 1.0
## Бұл уақыттан кейін жойылады (0 = мәңгі). Seconds before it frees itself (0 = never).
@export var lifetime := 10.0
## Бір кейіпкерге екі соққының ара уақыты. Minimum time between two hits.
@export var hit_cooldown := 0.25
## Осыдан баяу болса, соққы саналмайды (м/с). Slower contacts are ignored.
@export var min_speed := 2.0

var _last_velocity := Vector3.ZERO
var _cooldown := 0.0
var _age := 0.0


func _ready() -> void:
	contact_monitor = true
	max_contacts_reported = 4
	continuous_cd = true
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_last_velocity = linear_velocity
	_cooldown = maxf(_cooldown - delta, 0.0)
	_age += delta
	if lifetime > 0.0 and _age > lifetime:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if _cooldown > 0.0 or _last_velocity.length() < min_speed:
		return
	var hr := HitRagdoll.find_for(body)
	if hr == null:
		return
	_cooldown = hit_cooldown
	hr.apply_hit(global_position, _last_velocity * mass * impulse_scale)
