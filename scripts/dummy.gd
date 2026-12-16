class_name LabDummy
extends CharacterBody3D
## Нысана манекен. Өз бетімен тұрады, сөйлеседі, патрульмен жүреді, зомби сияқты
## жақындайды немесе билейді. Жеңіл соққыдан шайқалады, күшті соққыдан, оқтан
## және жарылыстан құлайды (рэгдолл), сосын өзі тұрады.
## Target mannequin: idles, talks, patrols, shambles toward the player like a zombie
## or dances. Light hits make it flinch; heavy hits, shots and blasts knock it down
## (ragdoll), then it gets up by itself.

signal knocked_down
signal got_up

## idle, talk, patrol, zombie, dance
@export var mode: StringName = &"idle"
@export var tint := Color(0.9, 0.6, 0.4)
## Патрульдің екінші нүктесі (бастапқы орыннан ығысу). Second patrol point, as an offset.
@export var patrol_offset := Vector3.ZERO
@export var max_health := 100.0
@export var get_up_delay := 1.5
@export var gravity := 20.0

@onready var anim: AnimationPlayer = $AnimationPlayer
@onready var ragdoll: BalaRagdoll = $BalaRagdoll
@onready var tag: Label3D = $Tag

var health := 100.0
var _home := Vector3.ZERO
var _target := Vector3.ZERO
var _wait := 0.0
var _react := 0.0
var _down_timer := 0.0
var _getting_up := 0.0
var _idle_cycle := 0
var _idle_timer := 0.0
var hits_taken := 0

const WALK_SPEED := 0.96 # Walk_Loop табиғи жылдамдығы (natural speed of the walk clip)
const ZOMBIE_SPEED := 0.55
const NAMES := {&"idle": "Манекен", &"talk": "Сөйлесіп тұр", &"patrol": "Патруль", &"zombie": "Зомби", &"dance": "Биші"}


func _ready() -> void:
	add_to_group("hittable")
	health = max_health
	_home = global_position
	_target = _home + patrol_offset
	_apply_tint()
	ragdoll.recovery_started.connect(_on_recovery_started)
	ragdoll.recovered.connect(_on_recovered)
	ragdoll.ragdoll_started.connect(func() -> void: knocked_down.emit())
	_play_mode_anim(0.0)
	# Әр манекен анимацияны әр жерден бастайды (бірдей қозғалмасын).
	# Start each one at a different point of its clip so they do not move in sync.
	anim.seek(randf() * anim.current_animation_length * 0.9, true)
	_update_tag()


func _apply_tint() -> void:
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var base := mi.get_active_material(i)
			if base is BaseMaterial3D:
				var m := (base as BaseMaterial3D).duplicate() as BaseMaterial3D
				m.albedo_color = m.albedo_color * tint
				mi.set_surface_override_material(i, m)


func _update_tag() -> void:
	tag.text = "%s\n%d / %d" % [NAMES.get(mode, "Манекен"), ceili(health), ceili(max_health)]
	tag.modulate = Color(1, 1, 1, 0.9).lerp(Color(1, 0.35, 0.3, 0.95), 1.0 - health / max_health)


func is_down() -> bool:
	return ragdoll.is_ragdoll() or _getting_up > 0.0


# ------------------------------------------------------------------ hits

## Жұдырық не қылыш. power: 1 жеңіл, 2 орташа, 3+ күшті (құлатады).
## Melee hit. power 1 light, 2 medium, 3+ heavy (knocks down).
func take_hit(direction: Vector3, power: int, hit_point := Vector3.INF) -> void:
	hits_taken += 1
	var dir := direction.normalized()
	if hit_point == Vector3.INF:
		hit_point = global_position + Vector3.UP * 1.3
	if ragdoll.is_ragdoll():
		ragdoll.ragdoll(dir * 30.0 * power, hit_point)
		return
	health -= [0.0, 12.0, 25.0, 40.0, 60.0][clampi(power, 0, 4)]
	if power >= 3 or health <= 0.0:
		_knock_down(dir * (45.0 + 25.0 * power) + Vector3.UP * 8.0, hit_point)
	else:
		ragdoll.hit(dir * 18.0 * power, hit_point)
		_react = 0.45
		_face(-dir)
		anim.play(&"hit_head" if hit_point.y - global_position.y > 1.45 else &"hit_chest", 0.08)
	_update_tag()


## Оқ тиді: бірден құлайды. A bullet knocks it down at once.
func take_shot(direction: Vector3, hit_point: Vector3) -> void:
	hits_taken += 1
	health -= 50.0
	_knock_down(direction.normalized() * 70.0, hit_point)
	_update_tag()


## BalaExplosion шақырады. Called by BalaExplosion (barrels) with damage and a push.
func apply_damage(amount: float, hit_position := Vector3.INF, impulse := Vector3.ZERO) -> void:
	hits_taken += 1
	health -= amount
	var origin := global_position - Vector3.UP * 0.2
	if impulse.length() > 0.01:
		origin = global_position - impulse.normalized() * 1.5
	elif hit_position.is_finite():
		origin = hit_position
	ragdoll.explode(origin, clampf(amount * 5.0, 150.0, 500.0), 6.0)
	_update_tag()


func _knock_down(impulse: Vector3, hit_point: Vector3) -> void:
	_down_timer = 0.0
	_getting_up = 0.0
	velocity = Vector3.ZERO
	ragdoll.ragdoll(impulse, hit_point)


func _on_recovery_started(face_up: bool) -> void:
	_getting_up = anim.get_animation(&"get_up").length if face_up else ragdoll.recover_blend_time
	if not face_up:
		anim.play(&"idle")
	# Жаттығу манекені: тұрғанда денсаулығы толады. A training dummy heals when it gets up.
	health = max_health
	_update_tag()


func _on_recovered() -> void:
	got_up.emit()


# ------------------------------------------------------------------ behaviour

func _physics_process(delta: float) -> void:
	if ragdoll.is_ragdoll():
		if ragdoll.state == BalaRagdoll.State.SETTLED:
			_down_timer += delta
			if _down_timer >= get_up_delay:
				ragdoll.recover()
		return
	if _getting_up > 0.0:
		_getting_up -= delta
		if _getting_up <= 0.0:
			_play_mode_anim(0.4)
		_fall(delta)
		return
	if _react > 0.0:
		_react -= delta
		if _react <= 0.0:
			_play_mode_anim(0.3)
		_fall(delta)
		return
	var move := Vector3.ZERO
	match mode:
		&"patrol":
			move = _patrol(delta)
		&"zombie":
			move = _zombie()
		&"idle":
			_idle_timer -= delta
			if _idle_timer <= 0.0:
				_idle_cycle += 1
				_play_mode_anim(0.4)
	velocity.x = move.x
	velocity.z = move.z
	_fall(delta)


func _fall(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = -0.5
	if _getting_up > 0.0 or _react > 0.0:
		velocity.x = 0.0
		velocity.z = 0.0
	move_and_slide()


func _patrol(delta: float) -> Vector3:
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			anim.play(&"walk", 0.3)
		return Vector3.ZERO
	var to := _target - global_position
	to.y = 0.0
	if to.length() < 0.3:
		_target = _home if _target.distance_to(_home) > 0.1 else _home + patrol_offset
		_wait = 2.0
		anim.play(&"idle_fold_arms", 0.35)
		return Vector3.ZERO
	var dir := to.normalized()
	_turn_toward(dir, delta)
	if anim.current_animation != &"walk":
		anim.play(&"walk", 0.3)
	return _forward() * WALK_SPEED


func _zombie() -> Vector3:
	var player := _nearest_player()
	if player == null:
		return Vector3.ZERO
	var to := player.global_position - global_position
	to.y = 0.0
	var d := to.length()
	if d > 12.0 or d < 1.4:
		if anim.current_animation != &"zombie_idle":
			anim.play(&"zombie_idle", 0.4)
		if d < 1.4:
			_turn_toward(to.normalized(), get_physics_process_delta_time())
		return Vector3.ZERO
	_turn_toward(to.normalized(), get_physics_process_delta_time())
	if anim.current_animation != &"zombie_walk":
		anim.play(&"zombie_walk", 0.4)
	return _forward() * ZOMBIE_SPEED


func _nearest_player() -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group("camera_look"):
		var p := n as Node3D
		if p == null or (p.has_method("is_down") and p.is_down()):
			continue
		var d := p.global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = p
	return best


func _play_mode_anim(blend: float) -> void:
	var a: StringName = &"idle"
	match mode:
		&"talk":
			a = &"idle_talking"
		&"dance":
			a = &"dance"
		&"zombie":
			a = &"zombie_idle"
		&"patrol":
			a = &"walk"
		&"idle":
			a = [&"idle", &"idle_fold_arms"][_idle_cycle % 2]
			_idle_timer = randf_range(4.0, 7.0)
	anim.play(a, blend)


## Үлгі +Z-ке қарайды. The model faces +Z.
func _forward() -> Vector3:
	return global_transform.basis.z.normalized()


func _face(dir: Vector3) -> void:
	dir.y = 0.0
	if dir.length() > 0.01:
		rotation.y = atan2(dir.x, dir.z)


func _turn_toward(dir: Vector3, delta: float) -> void:
	var target := atan2(dir.x, dir.z)
	rotation.y = rotate_toward(rotation.y, target, 4.0 * delta)
