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
## Биіктен осыдан тез жүгіріп қонса, ауыр қонудың орнына домалайды (м/с).
## Landing hard while moving faster than this rolls instead (m/s).
@export var roll_min_speed := 2.5
## Домалау уақыты және басындағы/соңындағы жылдамдық. Roll time and speeds.
@export var roll_duration := 0.85
@export var roll_speed_start := 4.5
@export var roll_speed_end := 2.0
## Жеңіл қону (тізе сәл бүгіледі). Soft knee dip after small jumps.
@export var soft_land_duration := 0.25
## Жеңіл қонудың тереңдігі (0 - бүгілмейді, 1 - толық шоқиады). Soft landing depth.
@export_range(0.0, 1.0) var soft_land_depth := 0.4
## Жүгіріп секіргенде тізені көтеру үлесі (0 - таза адым-секіру). Knee tuck in a running jump.
@export_range(0.0, 1.0) var running_jump_tuck := 0.3
## Жерге қанша уақыт қалғанда аяқ қонуға дайындалады (с). Leg reach before contact.
@export var land_anticipation := 0.1
@export_group("Crouch and slide")
## Отырып жүру жылдамдығы (анимацияның табиғи жылдамдығы 0.56 м/с). Crouch walk speed.
@export var crouch_speed := 1.1
## Капсула биіктігі: тұрғанда, отырғанда, сырғығанда. Capsule heights.
@export var stand_height := 1.8
@export var crouch_height := 1.2
@export var slide_height := 0.8
## Осыдан тез жүгіріп келе жатып отыру батырмасын басса, сырғиды (м/с). Slide trigger speed.
@export var slide_min_speed := 4.0
## Сырғу кезіндегі үйкеліс (м/с²), тоқтау жылдамдығы, ең ұзақ уақыты және бұрылуы.
## Slide friction, end speed, max time and steering (rad/s).
@export var slide_friction := 4.5
@export var slide_end_speed := 2.2
@export var slide_max_time := 1.1
@export var slide_steer := 1.2
## Сырғудан тұру анимациясының уақыты. Get-up time after a slide.
@export var slide_exit_time := 0.45
@export_group("Attack")
## Соққы кезіндегі жүру жылдамдығы (қалыпты жылдамдықтың үлесі). Move speed while punching.
@export_range(0.0, 1.0) var attack_move_scale := 0.15
## Соққы аяқталуына осынша үлес қалғанда келесі басу комбоны жалғастырады.
## Press again in the last part of a hit (this fraction) to chain the next one.
@export_range(0.0, 1.0) var combo_window := 0.7
@export_group("Ragdoll")
## Құлап, денесі тынышталған соң осынша секундтан кейін өзі тұрады (0 = өзі тұрмайды).
## Get up by itself this long after the body comes to rest (0 = never by itself).
@export var auto_get_up_delay := 1.2
@export_group("Ledge")
## Асылғанда тізенің бүгілуі (0 - түзу, 1 - құлау позасы). Knee bend while hanging.
@export_range(0.0, 1.0) var hang_legs := 0.3
## Тартылғанда тізе көтеріледі. Knees come up during the pull-up.
@export_range(0.0, 1.0) var pull_legs := 0.8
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
@onready var ledge: LedgeHang = get_node_or_null("LedgeHang")
@onready var skeleton: Skeleton3D = $Visual/Character/Armature/Skeleton3D
@onready var body_shape: CollisionShape3D = $CollisionShape3D
@onready var ragdoll: BalaRagdoll = get_node_or_null("BalaRagdoll")

## Анимацияның табиғи ең жоғары жылдамдығы (sprint). Бұдан тез болса, цикл тездейді.
const SPRINT_NATURAL := 7.3
## Отырып жүрудің табиғи жылдамдығы. Natural speed of the crouch walk clip.
const CROUCH_NATURAL := 0.56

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
var _roll_timer := 0.0
var _crouched := false
var _sliding := false
var _slide_time := 0.0
var _slide_speed := 0.0
var _slide_dir := Vector3.FORWARD
var _slide_exit := 0.0
var _stance := 0.0
var _cam_h := 0.0
var _roll_dir := Vector3.FORWARD
var _windup := 0.0
var _jump_anim: StringName = &"Jump"
var _jumped := false
var _playback: AnimationNodeStateMachinePlayback
var _mouse_look := false
var _attack_step := 0 # 0 = соққы жоқ, 1..3 = комбоның қай соққысы (which hit of the combo)
var _attack_timer := 0.0
var _attack_len := 0.0
var _attack_queued := false

const ATTACK_ANIMS := [&"punch_jab", &"punch_cross", &"hook_full"]

var _down_timer := 0.0 # денесі тынышталған соң өткен уақыт (time since the body settled)
var _getup_timer := 0.0


func _ready() -> void:
	add_to_group("camera_look")
	_playback = anim_tree.get("parameters/playback")
	anim_tree.set("parameters/LandSoft/dip/blend_amount", soft_land_depth)
	anim_tree.set("parameters/Jump/tuck/blend_amount", running_jump_tuck)
	_cam_h = camera_height
	# Капсуланы өзгертеміз, сондықтан өз көшірмемізді аламыз. Own copy: we resize it.
	body_shape.shape = body_shape.shape.duplicate()
	cam_pivot.top_level = true
	cam_pivot.global_position = global_position + Vector3.UP * camera_height
	spring.add_excluded_object(get_rid())
	traversal.traversal_started.connect(_on_traversal_started)
	traversal.traversal_finished.connect(_on_traversal_finished)
	if ledge != null:
		ledge.skeleton = skeleton
		ledge.hang_started.connect(_on_hang_started)
		ledge.climb_over_started.connect(_on_climb_over_started)
		ledge.hang_finished.connect(_on_hang_finished)
	if ragdoll != null:
		ragdoll.recovery_started.connect(_on_recovery_started)
		ragdoll.ragdoll_started.connect(_on_ragdoll_started)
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

	if ragdoll != null and ragdoll.is_ragdoll():
		_update_ragdoll(delta)
		return
	if _getup_timer > 0.0:
		# Тұрып жатыр: қозғалмайды. Getting up: no movement until the clip ends.
		_getup_timer = maxf(_getup_timer - delta, 0.0)
		velocity = Vector3(0.0, -1.0, 0.0)
		move_and_slide()
		if _getup_timer <= 0.0:
			_set_state(&"Move")
		_update_camera(delta)
		return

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

	if ledge != null and ledge.is_active():
		# Асылып тұр: денені LedgeHang қозғайды. Hanging: LedgeHang moves the body.
		ledge.update_input(move_dir * amount, Input.is_action_just_pressed("jump"), Input.is_action_just_pressed("crouch"))
		_jump_buf = 0.0
		_face(ledge.get_direction(), delta * 2.0)
		_update_hang_animation(delta)
		_update_camera(delta)
		return

	var target_speed := _speed_for(amount)
	var hvel := Vector3(velocity.x, 0.0, velocity.z)
	var on_floor := is_on_floor()
	_update_crouch(on_floor, hvel, move_dir, amount, delta)
	_update_attack(on_floor, delta)
	if _attack_step > 0:
		target_speed *= attack_move_scale

	if on_floor and _sliding:
		# Сырғу: екпінмен алға, үйкеліс баяулатады, аздап бұруға болады.
		# Slide: momentum carries forward, friction slows it, a little steering.
		_slide_time += delta
		_slide_speed = maxf(_slide_speed - slide_friction * delta, 0.0)
		if amount > 0.1:
			var turn := clampf(_slide_dir.signed_angle_to(move_dir, Vector3.UP), -slide_steer * delta, slide_steer * delta)
			_slide_dir = _slide_dir.rotated(Vector3.UP, turn)
		if _slide_speed < slide_end_speed or _slide_time > slide_max_time:
			if _can_stand():
				_end_slide(true)
			else:
				# Кедергінің астында тоқтамаймыз, шыққанша сырғи береміз.
				# Still under something: keep sliding slowly until clear.
				_slide_speed = slide_end_speed
		hvel = _slide_dir * _slide_speed
	elif on_floor and _roll_timer > 0.0:
		# Домалау: бағыт бекітілген, жылдамдық біртіндеп азаяды. Rolling: fixed direction, slowing down.
		_roll_timer = maxf(_roll_timer - delta, 0.0)
		var k := 1.0 - _roll_timer / roll_duration
		hvel = _roll_dir * lerpf(roll_speed_start, roll_speed_end, k)
		_jump_buf = 0.0
	elif on_floor:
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

	# Ауада қол жететін жиек болса, асыламыз. Grab a reachable ledge while airborne.
	if not on_floor and ledge != null and _air_time > 0.05:
		if ledge.try_grab(_facing_dir(), move_dir * amount):
			return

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
	if _roll_timer > 0.0:
		_face(_roll_dir, delta)
	elif _sliding:
		_face(_slide_dir, delta)
	elif amount > 0.05:
		_face(move_dir, delta * (1.0 if on_floor else 0.4))
	else:
		_lean = lerpf(_lean, 0.0, 8.0 * delta)
		_apply_visual_rotation()
	_update_animation()
	_update_camera(delta)


## Отыру/тұру, сырғуды бастау және капсула биіктігі. Crouch toggle, slide start, capsule size.
func _update_crouch(on_floor: bool, hvel: Vector3, move_dir: Vector3, amount: float, delta: float) -> void:
	var crouch_pressed := Input.is_action_just_pressed("crouch")
	if _sliding:
		if not on_floor:
			_end_slide(false) # жиектен түсіп кетті (slid off a ledge)
		elif crouch_pressed:
			_end_slide(true)
		elif _jump_buf > 0.0:
			# Сырғудан секіру: тұруға орын болса. Jump out of a slide if there is headroom.
			if _can_stand():
				_end_slide(false)
			else:
				_jump_buf = 0.0
	elif on_floor and crouch_pressed and _roll_timer <= 0.0 and _windup <= 0.0:
		if hvel.length() > slide_min_speed:
			_start_slide(hvel)
		elif _crouched:
			if _can_stand():
				_crouched = false
		else:
			_crouched = true
	if _crouched and _jump_buf > 0.0:
		if _can_stand():
			_crouched = false # тұрып барып секіреді (stand up, then jump)
		else:
			_jump_buf = 0.0
	if _crouched and not on_floor and _can_stand():
		_crouched = false
	_slide_exit = maxf(_slide_exit - delta, 0.0)

	var h := slide_height if _sliding else (crouch_height if _crouched else stand_height)
	var cap := body_shape.shape as CapsuleShape3D
	if not is_equal_approx(cap.height, h):
		cap.height = h
		body_shape.position.y = h * 0.5
	var want := 1.0 if _crouched else 0.0
	_stance = move_toward(_stance, want, delta * 6.0)


func _start_slide(hvel: Vector3) -> void:
	_sliding = true
	_crouched = false
	_slide_time = 0.0
	_slide_speed = hvel.length()
	_slide_dir = hvel.normalized()
	_land_timer = 0.0


func _end_slide(get_up: bool) -> void:
	_sliding = false
	if _can_stand():
		_crouched = false
		if get_up and is_on_floor():
			_slide_exit = slide_exit_time
	else:
		_crouched = true # үстінде кедергі бар, отырып қалады (no headroom: stay crouched)
		_stance = 1.0


## Тұрып тұруға орын бар ма. Is there room to stand up here?
func _can_stand() -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.28
	shape.height = stand_height - 0.1
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = collision_mask
	q.exclude = [get_rid()]
	q.transform = Transform3D(Basis(), global_position + Vector3.UP * (stand_height * 0.5 + 0.05))
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Отырып тұр ма (touch батырмасын жарықтандыру үшін). For the touch button highlight.
func is_crouching() -> bool:
	return _crouched or _sliding


## Жұдырық комбосы: бір басу - бір соққы, соққының соңында тағы бассаңыз келесісі.
## Punch combo: each press is one hit; pressing again near the end chains the next.
func _update_attack(on_floor: bool, delta: float) -> void:
	var pressed := Input.is_action_just_pressed("attack")
	var busy := not on_floor or _sliding or _roll_timer > 0.0 or _windup > 0.0 or _slide_exit > 0.0 \
		or (_land_timer > 0.0 and _hard_land)
	if _attack_step > 0:
		if busy:
			_attack_step = 0
			_attack_timer = 0.0
			_attack_queued = false
			return
		_attack_timer -= delta
		if pressed and _attack_step < ATTACK_ANIMS.size() and _attack_timer < _attack_len * combo_window:
			_attack_queued = true
		if _attack_timer <= 0.0:
			if _attack_queued:
				_start_attack(_attack_step + 1)
			else:
				_attack_step = 0
		return
	if pressed and not busy:
		if _crouched and _can_stand():
			_crouched = false
		if not _crouched:
			_start_attack(1)


func _start_attack(step: int) -> void:
	_attack_step = step
	_attack_queued = false
	_attack_len = anim_player.get_animation(ATTACK_ANIMS[step - 1]).length
	_attack_timer = _attack_len
	var s := StringName("Attack%d" % step)
	if _playback.get_current_node() == s:
		_playback.start(s) # сол соққыны басынан қайталау (restart the same hit)


## Құлап жатыр: денесі тынышталса, біраздан соң өзі тұрады, не секіру батырмасымен тұрады.
## Down: once the body is still, get up after a moment, or at once on jump.
func _update_ragdoll(delta: float) -> void:
	if ragdoll.state == BalaRagdoll.State.SETTLED:
		_down_timer += delta
		if Input.is_action_just_pressed("jump") or (auto_get_up_delay > 0.0 and _down_timer >= auto_get_up_delay):
			ragdoll.recover()
	_update_camera(delta)


## Оқ тиіп құлау. Knocked down by a shot: impulse in N*s at the hit point.
func shot(direction: Vector3, impulse := 60.0, hit_point := Vector3.INF) -> void:
	if ragdoll == null:
		return
	if hit_point == Vector3.INF:
		hit_point = global_position + Vector3.UP * 1.3
	ragdoll.ragdoll(direction.normalized() * impulse, hit_point)


## Жеңіл соққы: тек тиген жер шайқалады, кейіпкер құламайды. Light hit: a flinch only.
func flinch(direction: Vector3, impulse := 25.0, hit_point := Vector3.INF) -> void:
	if ragdoll == null:
		return
	if hit_point == Vector3.INF:
		hit_point = global_position + Vector3.UP * 1.4
	ragdoll.hit(direction.normalized() * impulse, hit_point)


## Жарылыс: дене жарылыс орнынан ұшады. Explosion at a point.
func blast(origin: Vector3, impulse := 350.0, radius := 5.0) -> void:
	if ragdoll != null:
		ragdoll.explode(origin, impulse, radius)


func is_down() -> bool:
	return ragdoll != null and (ragdoll.is_ragdoll() or _getup_timer > 0.0)


func _on_ragdoll_started() -> void:
	_down_timer = 0.0
	_getup_timer = 0.0
	_attack_step = 0
	_sliding = false
	_roll_timer = 0.0
	_windup = 0.0
	_land_timer = 0.0
	_jumped = false
	velocity = Vector3.ZERO
	if state != &"ragdoll":
		state = &"ragdoll"
		state_changed.emit(state)


## Рэгдолл денені денеге қарай бұрады (CharacterBody3D-ны). Бұрылысты Visual-ға
## аударып, денені тік қалдырамыз, сонда жүру бағыты бұзылмайды.
## The ragdoll turns the CharacterBody3D to face along the body; move that turn
## onto the visual yaw instead so steering stays correct. Then play the get-up clip.
func _on_recovery_started(face_up: bool) -> void:
	var root_yaw := global_transform.basis.get_euler().y
	_yaw = wrapf(_yaw + root_yaw, -PI, PI)
	global_transform.basis = Basis()
	_lean = 0.0
	_apply_visual_rotation()
	_crouched = false
	if face_up:
		_getup_timer = anim_player.get_animation(&"get_up").length
		_playback.start(&"GetUp")
		state = &"getup"
	else:
		_getup_timer = ragdoll.recover_blend_time
		_playback.start(&"Move")
		state = &"getup"
	state_changed.emit(state)


func is_attacking() -> bool:
	return _attack_step > 0


func _launch(anim_state: StringName) -> void:
	velocity.y = jump_velocity
	_jump_anim = anim_state
	_jumped = true
	_land_timer = 0.0


func _on_landed(impact_speed: float, horizontal_speed: float) -> void:
	match _landing_state(impact_speed, horizontal_speed):
		&"Roll":
			_roll_timer = roll_duration
			var h := Vector3(velocity.x, 0.0, velocity.z)
			_roll_dir = h.normalized() if h.length() > 0.1 else _facing_dir()
			var roll_len := anim_player.get_animation(&"roll_land").length
			anim_tree.set("parameters/Roll/speed/scale", roll_len / roll_duration)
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
		return &"Roll" if horizontal_speed > roll_min_speed else &"Land"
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
	if _crouched:
		return crouch_speed * amount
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
	anim_tree.set("parameters/Move/crouch/blend_position", speed)
	anim_tree.set("parameters/Move/stance/blend_amount", _stance)
	var pace := lerpf(maxf(1.0, speed / SPRINT_NATURAL), maxf(1.0, speed / CROUCH_NATURAL), _stance)
	anim_tree.set("parameters/Move/pace/scale", pace)
	var new_state: StringName
	if _sliding and is_on_floor():
		new_state = &"Slide"
	elif _slide_exit > 0.0 and is_on_floor():
		new_state = &"SlideExit"
	elif _windup > 0.0:
		new_state = &"JumpStand"
	elif is_on_floor() and _roll_timer > 0.0:
		new_state = &"Roll"
	elif is_on_floor() and _attack_step > 0:
		new_state = StringName("Attack%d" % _attack_step)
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
		if landing not in [&"Land", &"Roll"]: # ауыр қону мен домалау жерге тигенде басталады
			return landing
	if current in [&"Fall", &"Hang"]:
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
	if label == "move" and _crouched:
		label = "crouch"
	if label != state:
		state = label
		state_changed.emit(state)


func _update_camera(delta: float) -> void:
	# Отырғанда және сырғығанда камера төмендейді. Lower the camera when crouched or sliding.
	var want_h := camera_height
	if _sliding:
		want_h = camera_height * 0.55
	elif _crouched:
		want_h = camera_height * 0.75
	_cam_h = lerpf(_cam_h, want_h, clampf(8.0 * delta, 0.0, 1.0))
	var target := global_position + Vector3.UP * _cam_h
	if ragdoll != null and ragdoll.is_ragdoll():
		# Құлап жатқанда камера денеге қарайды. While down the camera follows the body.
		target = ragdoll.get_ragdoll_position() + Vector3.UP * 0.6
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


func _on_hang_started(_info: Dictionary) -> void:
	velocity = Vector3.ZERO
	_jumped = false
	_air_time = 0.0
	_land_timer = 0.0
	_windup = 0.0
	anim_tree.set("parameters/Hang/legs/blend_amount", hang_legs)
	_set_state(&"Hang")


func _on_climb_over_started(duration: float) -> void:
	var anim_len := anim_player.get_animation(&"ledge_climb").length
	anim_tree.set("parameters/LedgeClimb/speed/scale", anim_len / duration)
	_set_state(&"LedgeClimb")


func _on_hang_finished(climbed: bool) -> void:
	_jumped = false
	if climbed:
		_air_time = 0.0
		_set_state(&"Move")
	else:
		_air_time = 0.2 # құлау күйіне бірден өтеді (go straight to Fall)


func _update_hang_animation(delta: float) -> void:
	var legs := hang_legs
	if ledge.get_phase() == LedgeHang.PULL:
		legs = lerpf(hang_legs, pull_legs, ledge.get_phase_progress())
	anim_tree.set("parameters/Hang/legs/blend_amount", legs)
	_set_state(&"LedgeClimb" if ledge.get_phase() == LedgeHang.OVER else &"Hang")
	# Жылжығанда дене сәл тербеледі. A slight sway while shimmying.
	_lean = lerpf(_lean, -ledge.get_shimmy_speed() * 0.12, 6.0 * delta)
	_apply_visual_rotation()


## HUD үшін жылдамдық. (Horizontal speed for the HUD.)
func get_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()
