extends CharacterBody3D
## LedgeHang-тың ең қарапайым демосы: анимациясыз капсула, қолдың орнын екі шар көрсетеді.
## Minimal LedgeHang demo: a capsule; two spheres show where the hands go.
## Көрсеткілер: жүру / жиекпен жылжу. Space/Enter (ui_accept): секіру, үстіне шығу.
## Төмен көрсеткі (қабырғадан кері): жиекті жіберу.
## Arrows: move / shimmy. Space/Enter: jump, climb up. Down arrow (away from the wall): let go.

@export var speed := 4.0
@export var jump_velocity := 5.0
@export var gravity := 15.0

@onready var ledge: LedgeHang = $LedgeHang
@onready var hands: Array[Node3D] = [$HandL, $HandR]
@onready var cam: Camera3D = $"../Camera3D"

var _facing := Vector3.FORWARD


func _ready() -> void:
	ledge.hang_started.connect(func(info: Dictionary) -> void:
		print("Hang: ledge %.2f m above the feet" % info.height))
	ledge.hang_finished.connect(func(climbed: bool) -> void:
		print("Climbed up" if climbed else "Let go"))
	for h in hands:
		h.top_level = true
		h.visible = false


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var dir := Vector3(input.x, 0.0, input.y)
	if ledge.is_active():
		# Асылып тұрғанда денені LedgeHang қозғайды. LedgeHang moves the body.
		ledge.update_input(dir, Input.is_action_just_pressed("ui_accept"), false)
		look_at(global_position + ledge.get_direction(), Vector3.UP)
		_show_hands()
		_follow_camera(delta)
		return
	if dir.length() > 0.1:
		_facing = dir.normalized()
		look_at(global_position + _facing, Vector3.UP)
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if is_on_floor():
		if Input.is_action_just_pressed("ui_accept"):
			velocity.y = jump_velocity
	else:
		if ledge.try_grab(_facing, dir):
			_show_hands()
			return
		velocity.y -= gravity * delta
	move_and_slide()
	_show_hands()
	_follow_camera(delta)


func _show_hands() -> void:
	for i in 2:
		hands[i].visible = ledge.get_ik_weight() > 0.01
		hands[i].global_position = ledge.get_hand_target(i)


func _follow_camera(delta: float) -> void:
	var target := global_position + Vector3(0, 4, 7)
	cam.global_position = cam.global_position.lerp(target, clampf(6.0 * delta, 0.0, 1.0))
	cam.look_at(global_position + Vector3.UP * 1.2, Vector3.UP)
