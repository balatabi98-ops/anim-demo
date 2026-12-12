class_name LabPlayer
extends CharacterBody3D
## Зертхана кейіпкері: жүру, жүгіру, секіру, қону және кедергіден өту.
## Lab character: locomotion + jump/land + TraversalVault integration.

signal state_changed(state: StringName)

@export_group("Movement")
## Жылдамдықтар анимациялардың табиғи жылдамдығына жақын таңдалған (аяқ сырғымайды).
## Speeds sit close to the clips' natural speeds (walk 0.96, run 5.8, sprint 7.3 m/s).
@export var walk_speed := 1.1
@export var run_speed := 5.5
@export var sprint_speed := 7.0
## Тез үдеу және тез тоқтау (сырғанап тоқтамайды). Quick start, quick stop.
@export var acceleration := 16.0
@export var deceleration := 30.0
@export var air_control := 2.5
## Бұрылу жылдамдығы (рад/с): 180° шамамен 0.17 с. Turn rate, 180° in ~0.17 s.
@export var turn_speed := 18.0
@export var max_lean_degrees := 12.0
@export_group("Jump")
## Секіру биіктігі ≈ v²/2g = 0.58 м, ауада ≈ 0.48 с (адамның шынайы секіруіне жақын).
## Apex ≈ 0.58 m, air time ≈ 0.48 s: closer to a real human jump.
@export var jump_velocity := 4.8
@export var gravity := 20.0
@export var coyote_time := 0.12
@export var jump_buffer := 0.15
## Тұрып секіргенде алдымен осынша уақыт шоқиып алады. Crouch before a standing jump.
@export var jump_windup := 0.1
## Осыдан баяу қозғалса, секіру "тұрып секіру" болып саналады. (m/s)
@export var standing_jump_speed := 1.5
## Жерге осыдан қатты соғылса, ауыр қону ойнайды (м/с, шамамен 2 м биіктік).
## Impact speed that triggers the heavy landing (about a 2 m drop).
@export var hard_land_speed := 9.0
@export var land_duration := 0.35
## Жеңіл қону (тізе сәл бүгіледі). Soft knee dip after small jumps.
@export var soft_land_duration := 0.25
## Жеңіл қонудың тереңдігі (0 - бүгілмейді, 1 - толық шоқиады). Soft landing depth.
@export_range(0.0, 1.0) var soft_land_depth := 0.4
## Жүгіріп секіргенде тізені көтеру үлесі (0 - таза адым-секіру). Knee tuck in a running jump.
@export_range(0.0, 1.0) var running_jump_tuck := 0.3
## Жерге қанша уақыт қалғанда аяқ қонуға дайындалады (с). Leg reach before contact.
@export var land_anticipation := 0.1
@export_group("Camera")
@export var look_sensitivity := 0.25
@export var touch_look_sensitivity := 0.35
@export var min_pitch := -60.0
@export var max_pitch := 35.0
@export var camera_height := 1.45
@export var camera_follow_speed := 12.0

@onready var visual: Node3D = $Visual
@onready var anim_tree: AnimationTree = $AnimationTree
@onready var cam_pivot: Node3D = $CameraPivot
@onready var spring: SpringArm3D = $CameraPivot/SpringArm3D
@onready var traversal: TraversalVault = $TraversalVault
@onready var anim_player: AnimationPlayer = $AnimationPlayer

## Анимацияның табиғи ең жоғары жылдамдығы (sprint). Бұдан тез болса, цикл тездейді.
const SPRINT_NATURAL := 7.3

var state: StringName = &"ground"
var _yaw := PI # модель +Z-ке қарайды, ал бастапқы бағыт -Z (start facing -Z)
var _lean := 0.0
var _cam_yaw := 0.0
var _cam_pitch := -15.0
var _coyote := 0.0
var _jump_buf := 0.0
var _air_time := 0.0
var _land_timer := 0.0
var _hard_land := false
var _windup := 0.0
var _jump_anim: StringName = &"Jump"
var _jumped := false
var _playback: AnimationNodeStateMachinePlayback
var _mouse_look := false


func _ready() -> void:
	add_to_group("camera_look")
	_playback = anim_tree.get("parameters/playback")
	anim_tree.set("parameters/LandSoft/dip/blend_amount", soft_land_depth)
	anim_tree.set("parameters/Jump/tuck/blend_amount", running_jump_tuck)
	cam_pivot.top_level = true
	cam_pivot.global_position = global_position + Vector3.UP * camera_height
	spring.add_excluded_object(get_rid())
	traversal.traversal_started.connect(_on_traversal_started)
	traversal.traversal_finished.connect(_on_traversal_finished)
	_apply_visual_rotation()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_mouse_look = event.pressed
	elif event is InputEventMouseMotion and _mouse_look:
		look_delta(event.relative, false)


## Камераны бұру. Touch басқаруы да осыны шақырады. (Called by touch controls too.)
func look_delta(relative: Vector2, from_touch: bool = true) -> void:
	var s := touch_look_sensitivity if from_touch else look_sensitivity
	_cam_yaw -= relative.x * s
	_cam_pitch = clampf(_cam_pitch - relative.y * s, min_pitch, max_pitch)


func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("jump"):
		_jump_buf = jump_buffer
	else:
		_jump_buf = maxf(_jump_buf - delta, 0.0)

	if traversal.is_active():
		_face(traversal.get_direction(), delta)
		_update_camera(delta)
		return

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var cam_basis := spring.global_transform.basis
	var forward := Vector3(-cam_basis.z.x, 0.0, -cam_basis.z.z).normalized()
	var right := Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
	var move_dir := right * input.x - forward * input.y
	var amount := clampf(move_dir.length(), 0.0, 1.0)
	if amount > 0.001:
		move_dir = move_dir / move_dir.length()

	var target_speed := _speed_for(amount)
	var hvel := Vector3(velocity.x, 0.0, velocity.z)
	var on_floor := is_on_floor()

	if on_floor:
		_coyote = coyote_time
		var rate := acceleration if target_speed > hvel.length() else deceleration
		if _land_timer > 0.0 and _hard_land:
			target_speed *= 0.4
		if _windup > 0.0:
			target_speed *= 0.3
		hvel = hvel.move_toward(move_dir * target_speed, rate * delta)
	else:
		_coyote = maxf(_coyote - delta, 0.0)
		hvel = hvel.move_toward(move_dir * maxf(target_speed, hvel.length()), air_control * delta)

	# Секіру: алдымен кедергіден өтуге тырысамыз. Jump: try traversal first.
	if _jump_buf > 0.0 and (_coyote > 0.0 or on_floor) and _windup <= 0.0:
		var probe := move_dir if amount > 0.1 else _facing_dir()
		if traversal.try_start(probe):
			_jump_buf = 0.0
			return
		_jump_buf = 0.0
		_coyote = 0.0
		if on_floor and jump_windup > 0.0 and hvel.length() < standing_jump_speed:
			# Тұрып секіру: алдымен шоқиямыз, итеру кейін. Standing: crouch first.
			_windup = jump_windup
			_jump_anim = &"JumpStand"
		else:
			# Жүгіріп секіру: адым өзі итереді, бірден ұшамыз. Running: launch now.
			_launch(&"Jump")
			on_floor = false

	if _windup > 0.0:
		if not on_floor:
			_windup = 0.0 # жиектен түсіп кетті (walked off a ledge)
		else:
			_windup -= delta
			if _windup <= 0.0:
				_windup = 0.0
				_launch(&"JumpStand")
				on_floor = false

	if not on_floor:
		velocity.y -= gravity * delta
		_air_time += delta
	velocity.x = hvel.x
	velocity.z = hvel.z

	var was_on_floor := is_on_floor()
	var impact_speed := -velocity.y
	move_and_slide()
	if is_on_floor() and not was_on_floor:
		_on_landed(impact_speed, hvel.length())
	elif is_on_floor():
		_air_time = 0.0
	_land_timer = maxf(_land_timer - delta, 0.0)

	# Кейіпкер джойстик бағытына қарайды: қабырғаға тіреліп тұрса да оған қарап тұрады.
	# Ауада баяу бұрылады. Face the stick direction even when a wall blocks the
	# movement (so it can face and run at a wall); turning is slower in the air.
	if amount > 0.05:
		_face(move_dir, delta * (1.0 if on_floor else 0.4))
	else:
		_lean = lerpf(_lean, 0.0, 8.0 * delta)
		_apply_visual_rotation()
	_update_animation()
	_update_camera(delta)


func _launch(anim_state: StringName) -> void:
	velocity.y = jump_velocity
	_jump_anim = anim_state
	_jumped = true
	_land_timer = 0.0


func _on_landed(impact_speed: float, horizontal_speed: float) -> void:
	match _landing_state(impact_speed, horizontal_speed):
		&"Land":
			_land_timer = land_duration
			_hard_land = true
		&"LandSoft":
			_land_timer = soft_land_duration
			_hard_land = false
	_air_time = 0.0
	_jumped = false


## Қону түрі соққы жылдамдығына қарай. Жүгіріп келе жатса, жүгіру циклі бірден
## жалғасады (аяқ сырғымасын), баспалдақтағы кішкене секірулер де солай.
## Landing type from the impact: heavy, a soft knee dip, or straight back to Move
## (running keeps its cycle so feet do not slide; tiny stair hops do too).
func _landing_state(impact_speed: float, horizontal_speed: float) -> StringName:
	if impact_speed > hard_land_speed:
		return &"Land"
	if impact_speed > 3.0 and horizontal_speed < 2.0:
		return &"LandSoft"
	return &"Move"


## Жерге дейінгі уақыт (с), астында жер болмаса INF. Time until touchdown (INF if none).
func _time_to_ground() -> float:
	var from := global_position + Vector3.UP * 0.05
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 12.0, collision_mask, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return INF
	var d := maxf(global_position.y - (hit.position as Vector3).y, 0.0)
	var down_speed := -velocity.y
	return (-down_speed + sqrt(down_speed * down_speed + 2.0 * gravity * d)) / gravity


func _speed_for(amount: float) -> float:
	if amount <= 0.001:
		return 0.0
	if Input.is_action_pressed("walk"):
		return walk_speed * amount
	if Input.is_action_pressed("sprint") and amount > 0.9:
		return sprint_speed
	# Джойстик аз қисылса - жүру, толық қисылса - жүгіру.
	# Small tilt walks, full tilt runs.
	if amount < 0.55:
		return walk_speed * (amount / 0.55)
	return lerpf(walk_speed, run_speed, (amount - 0.55) / 0.45)


func _facing_dir() -> Vector3:
	return Vector3(sin(_yaw), 0.0, cos(_yaw))


func _face(dir: Vector3, delta: float) -> void:
	if dir.length_squared() < 0.0001:
		return
	var target := atan2(dir.x, dir.z)
	var diff := wrapf(target - _yaw, -PI, PI)
	var step := clampf(diff, -turn_speed * delta, turn_speed * delta)
	_yaw = wrapf(_yaw + step, -PI, PI)
	# Бұрылғанда денені ішке қарай еңкейту. Lean into turns.
	var speed_factor := clampf(Vector2(velocity.x, velocity.z).length() / run_speed, 0.0, 1.0)
	var target_lean := -clampf(diff * 1.5, -1.0, 1.0) * deg_to_rad(max_lean_degrees) * speed_factor
	_lean = lerpf(_lean, target_lean, 6.0 * delta)
	_apply_visual_rotation()


func _apply_visual_rotation() -> void:
	visual.rotation = Vector3(0.0, _yaw, _lean)


func _update_animation() -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	anim_tree.set("parameters/Move/locomotion/blend_position", speed)
	anim_tree.set("parameters/Move/pace/scale", maxf(1.0, speed / SPRINT_NATURAL))
	var new_state: StringName
	if _windup > 0.0:
		new_state = &"JumpStand"
	elif is_on_floor():
		if _land_timer > 0.0:
			new_state = &"Land" if _hard_land else &"LandSoft"
		else:
			new_state = &"Move"
	else:
		new_state = _air_state(speed)
	_set_state(new_state)


## Ауадағы күй. Жерге қанша уақыт қалғанын болжаймыз: аз қалса, аяқ алдын ала
## қонуға дайындалады; жақын болса, Fall-ға ауыспаймыз (ауысу кешікпесін).
## Air state. Uses the predicted time to touchdown: legs prepare just before contact,
## and short hops never enter Fall, so no fade is still running when we land.
func _air_state(speed: float) -> StringName:
	var current := _playback.get_current_node()
	var ttg := _time_to_ground()
	if velocity.y <= 0.0 and ttg < land_anticipation:
		var landing := _landing_state(-velocity.y + gravity * ttg, speed)
		if landing != &"Land": # ауыр қону жерге тигенде басталады (heavy one starts on contact)
			return landing
	if current == &"Fall":
		return &"Fall"
	if _jumped and velocity.y > 0.0:
		return _jump_anim
	if ttg > 0.35 and (_jumped or _air_time > 0.1):
		return &"Fall"
	if _jumped:
		return _jump_anim
	if current in [&"Land", &"LandSoft"]:
		return current
	return &"Move" # баспалдақтан қысқа түсу (tiny drops stay in Move)


func _set_state(s: StringName) -> void:
	if _playback.get_current_node() != s:
		# Алдыңғы ауысу аяқталмаса travel күтіп қалады. Шұғыл күйлерге бірден өтеміз.
		# travel() waits for a running cross-fade; urgent states cut in at once.
		var urgent := s in [&"Jump", &"JumpStand", &"Vault", &"Mantle"]
		if urgent and (_playback.get_fading_from_node() != &"" or not _playback.get_travel_path().is_empty()):
			_playback.start(s)
		else:
			_playback.travel(s)
	var label := s.to_lower()
	if label != state:
		state = label
		state_changed.emit(state)


func _update_camera(delta: float) -> void:
	var target := global_position + Vector3.UP * camera_height
	cam_pivot.global_position = cam_pivot.global_position.lerp(target, clampf(camera_follow_speed * delta, 0.0, 1.0))
	cam_pivot.rotation_degrees = Vector3(_cam_pitch, _cam_yaw, 0.0)


func _on_traversal_started(kind: StringName, duration: float, _info: Dictionary) -> void:
	var anim_name := "Vault" if kind == TraversalVault.VAULT else "Mantle"
	# Анимацияны өту уақытына созамыз/қысамыз. Stretch the clip to the traversal time.
	var anim_len := anim_player.get_animation(anim_name.to_lower()).length
	anim_tree.set("parameters/%s/speed/scale" % anim_name, anim_len / duration)
	_land_timer = 0.0
	_windup = 0.0
	_jumped = false
	_set_state(StringName(anim_name))


func _on_traversal_finished(_kind: StringName) -> void:
	_air_time = 0.0
	_set_state(&"Move")


## HUD үшін жылдамдық. (Horizontal speed for the HUD.)
func get_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()
