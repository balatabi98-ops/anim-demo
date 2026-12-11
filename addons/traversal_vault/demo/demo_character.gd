extends CharacterBody3D
## TraversalVault-тың ең қарапайым демосы (анимациясыз капсула).
## Minimal demo for TraversalVault: a capsule, built-in ui_* actions only.
## Көрсеткілер: жүру, Enter/Space (ui_accept): секіру немесе кедергіден өту.

@export var speed := 4.0
@export var jump_velocity := 5.0
@export var gravity := 15.0

@onready var vault: TraversalVault = $TraversalVault
@onready var body_mesh: Node3D = $Body
@onready var cam: Camera3D = $"../Camera3D"

var _facing := Vector3.FORWARD


func _ready() -> void:
	vault.traversal_started.connect(func(kind: StringName, duration: float, info: Dictionary) -> void:
		print("Traversal: %s, %.2f s, height %.2f m" % [kind, duration, info.height]))


func _physics_process(delta: float) -> void:
	if vault.is_active():
		# Анимация орнына денені еңкейтіп көрсетеміз. Tilt instead of animation.
		var p := vault.get_progress()
		body_mesh.rotation.x = sin(p * PI) * (0.9 if vault.get_kind() == TraversalVault.VAULT else -0.5)
		look_at(global_position + vault.get_direction(), Vector3.UP)
		_follow_camera(delta)
		return
	body_mesh.rotation.x = 0.0
	var input := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var dir := Vector3(input.x, 0.0, input.y)
	if dir.length() > 0.1:
		_facing = dir.normalized()
		look_at(global_position + _facing, Vector3.UP)
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if is_on_floor():
		if Input.is_action_just_pressed("ui_accept"):
			if not vault.try_start(_facing):
				velocity.y = jump_velocity
	else:
		velocity.y -= gravity * delta
	move_and_slide()
	_follow_camera(delta)


func _follow_camera(delta: float) -> void:
	var target := global_position + Vector3(0, 5, 7)
	cam.global_position = cam.global_position.lerp(target, clampf(6.0 * delta, 0.0, 1.0))
	cam.look_at(global_position + Vector3.UP, Vector3.UP)
