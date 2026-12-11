extends Node3D
## HitRagdoll демосы: манекенді соғу, доп лақтыру, биіктен тастау.
## HitRagdoll demo: hit the mannequin, throw a ball, drop it from a height.
## Тышқан/саусақпен денені басу = жеңіл соққы, Shift басып тұрса = күшті.
## Click/tap the body = light hit (hold Shift for a strong one).

@onready var dummy: CharacterBody3D = $Dummy
@onready var hr: HitRagdoll = $Dummy/HitRagdoll
@onready var anim: AnimationPlayer = $Dummy/AnimationPlayer
@onready var cam: Camera3D = $Camera3D
@onready var info: Label = $UI/Info

var _start_pos := Vector3.ZERO


func _ready() -> void:
	_start_pos = dummy.global_position
	anim.play(&"idle")
	hr.get_up_started.connect(_on_get_up)
	hr.recovered.connect(func() -> void: anim.play(&"idle", 0.3))
	hr.ragdoll_started.connect(func(_r: StringName) -> void: anim.play(&"fall", 0.1))
	var box: VBoxContainer = $UI/Buttons
	_add_button(box, "Жеңіл соққы / Light hit", func() -> void: _hit_from_camera(15.0))
	_add_button(box, "Күшті соққы / Strong hit", func() -> void: _hit_from_camera(90.0))
	_add_button(box, "Доп / Throw ball", _throw_ball)
	_add_button(box, "Биіктен / Drop 5 m", _drop)


func _add_button(box: Container, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(260, 56)
	b.add_theme_font_size_override("font_size", 20)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	box.add_child(b)


func _on_get_up(face_up: bool, duration: float) -> void:
	var clip := &"getup_back" if face_up else &"getup_front"
	anim.play(clip, 0.0, anim.get_animation(clip).length / duration)


func _process(_delta: float) -> void:
	var names := {&"normal": "тұр / standing", &"ragdoll": "құлады / ragdoll", &"getting_up": "тұрып жатыр / getting up"}
	info.text = "Күй / State: %s" % names[hr.get_state_name()]
	cam.look_at(hr.get_body_position() + Vector3.UP * 0.3, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	var pos := Vector2.ZERO
	var pressed := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
		pressed = true
	if not pressed:
		return
	var from := cam.project_ray_origin(pos)
	var dir := cam.project_ray_normal(pos)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 50.0, 1 | 2 | 4)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit and HitRagdoll.find_for(hit.collider) == hr:
		var strength := 90.0 if Input.is_key_pressed(KEY_SHIFT) else 15.0
		hr.apply_hit(hit.position, dir * strength)


func _hit_from_camera(strength: float) -> void:
	var chest := hr.get_body_position() + Vector3.UP * 0.35
	var dir := (chest - cam.global_position).normalized()
	hr.apply_hit(chest, dir * strength)


func _throw_ball() -> void:
	var ball := HitProjectile.new()
	ball.mass = 4.0
	ball.collision_layer = 8
	ball.collision_mask = 1 | 2 | 4 | 8
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.18
	cs.shape = sh
	ball.add_child(cs)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	mi.mesh = sm
	ball.add_child(mi)
	add_child(ball)
	var target := hr.get_body_position() + Vector3.UP * 0.35
	ball.global_position = cam.global_position + (target - cam.global_position) * 0.4
	ball.linear_velocity = (target - ball.global_position).normalized() * 15.0 + Vector3.UP * 1.0


func _drop() -> void:
	if hr.is_busy():
		return
	dummy.global_position = _start_pos + Vector3.UP * 5.0
	dummy.velocity = Vector3.ZERO
