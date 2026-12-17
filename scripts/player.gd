class_name LabPlayer
extends CharacterBody3D
## Зертхана кейіпкері: жүру, жүгіру, секіру, қону және кедергіден өту.
## Lab character: locomotion + jump/land + TraversalVault integration.

signal state_changed(state: StringName)
signal weapon_changed(weapon: StringName)
## Тапаншадан атылды; target - тиген нысан (не null). A pistol shot; target is what it hit.
signal shot_fired(target: Node)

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
## Жүгіріп келгенде аласа кедергіден өздігінен секіріп өту (осы жылдамдықтан бастап).
## Vault low obstacles automatically when running into them at this speed or faster.
@export var auto_vault := true
@export var auto_vault_speed := 3.0
@export var auto_vault_reach := 0.35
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
@export_range(0.0, 1.0) var combo_window := 0.9
@export_group("Weapons")
## Тапаншаның оқ сыйымдылығы және атыс аралығы. Pistol magazine and time between shots.
@export var magazine_size := 8
@export var fire_interval := 0.3
@export var gun_range := 60.0
## Жұдырық пен қылыштың жететін қашықтығы (м). Melee reach for fists and sword.
@export var fist_reach := 1.35
@export var sword_reach := 2.1
@export_group("Ragdoll")
## Құлап, денесі тынышталған соң осынша секундтан кейін өзі тұрады (0 = өзі тұрмайды).
## Get up by itself this long after the body comes to rest (0 = never by itself).
@export var auto_get_up_delay := 1.2
## Осыдан ұзақ жатса, дене толық тынышталмаса да тұрады. Get up after this long anyway.
@export var max_down_time := 3.5
@export_group("Ledge")
## Асылғанда тізенің бүгілуі (0 - түзу, 1 - құлау позасы). Knee bend while hanging.
@export_range(0.0, 1.0) var hang_legs := 0.3
## Тартылғанда тізе көтеріледі. Knees come up during the pull-up.
@export_range(0.0, 1.0) var pull_legs := 0.8
@export_group("Swim")
## Су осыдан тереңдесе (табаннан су бетіне дейін) жүземіз. Swim when the water above
## the feet is deeper than this.
@export var swim_depth := 1.25
## Жүзгенде табан су бетінен қаншалық төмен. Feet depth below the surface while swimming.
@export var float_depth := 1.08
## Орнында қалқығанда (тік тұрғанда) табанның тереңдігі. Feet depth while treading water.
@export var float_depth_idle := 1.35
## Тайыз жерде (баспалдақта) жүзу бітеді. Stop swimming on the floor when shallower.
@export var leave_depth := 1.05
@export var swim_speed := 2.0
@export var swim_fast_speed := 3.0
@export var swim_accel := 5.0
## Шомылу: отыру батырмасы басылып тұрса төмен кетеміз. Dive speed while crouch is held.
@export var dive_speed := 1.2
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
@onready var ladder: LadderClimb = get_node_or_null("LadderClimb")

## Қозғалыс араласуы: [араласу нүктесі м/с, анимацияның табиғи жылдамдығы м/с].
## Табиғи жылдамдық = жердегі аяқтың анимациядағы жылжу жылдамдығы (өлшенген).
## Ойнату қарқыны = жылдамдық / табиғи жылдамдық, сонда аяқ жерде сырғымайды.
## Locomotion blend: [blend point, measured natural speed of the clip]. Playback
## rate = speed / natural speed, so the planted foot does not slide.
const LOCO_POINTS := [[0.0, 0.0], [1.1, 1.09], [5.5, 5.9], [7.0, 8.9]]
const CROUCH_POINTS := [[0.0, 0.0], [1.1, 0.67]]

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
var _slide_left := false
const SLIDE_LEFT := &"slide_left"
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
var _hit_pending := false
var _hit_done_time := 0.0

const FISTS := &"fists"
const SWORD := &"sword"
const PISTOL := &"pistol"
const WEAPON_ORDER := [&"fists", &"sword", &"pistol"]
## Әр қарудың комбосы: [күй, анимация, соққы сәті (с), күші].
## Соққы сәті - анимациядағы қолдың ең жылдам қозғалған кезі (tools/_probe.gd өлшеді).
## Combo per weapon: [state, clip, strike time (s), power]. Strike time is where the
## hand moves fastest in the clip. Power: 1 light, 2 medium, 3+ knocks down.
const ATTACKS := {
	# [күй, клип, соққы сәті, күш, келесі соққы басталатын сәт (-1 = клип соңы)]
	# [state, clip, strike time, power, time a queued next hit may start (-1 = clip end)]
	&"fists": [[&"Attack1", &"punch_jab", 0.2, 1, -1.0], [&"Attack2", &"punch_cross", 0.2, 1, -1.0], [&"Attack3", &"hook_full", 0.24, 3, -1.0]],
	&"sword": [[&"Sword1", &"sword_1", 0.24, 2, 0.45], [&"Sword2", &"sword_2", 0.26, 2, 0.55], [&"Sword3", &"sword_c", 0.66, 4, -1.0]],
}

var weapon: StringName = FISTS
## Анимацияның түбір қозғалысы (кадр сайын жиналады, физикада капсулаға беріледі).
## Root motion gathered every rendered frame, handed to the capsule in physics.
var _rm_accum := Vector3.ZERO
var _rm_vel := Vector3.ZERO
var _owned := {&"fists": true}
var ammo := 0
var _fire_cd := 0.0
var _reload_timer := 0.0
var _gun_blend := 0.0
var _emote: StringName = &""
var _emote_timer := 0.0
var _emote_stuck := 0.0
var _wall_ahead := 9.0
var _wall_push := Vector3.ZERO
var _front_wall := 9.0
var _push_bones: PackedInt32Array = []
var shots_fired := 0
var melee_hits := 0

var _sword_model: Node3D
var _pistol_model: Node3D

var _down_timer := 0.0 # денесі тынышталған соң өткен уақыт (time since the body settled)
var _down_total := 0.0 # құлағаннан бергі уақыт (time since knocked down)
var _getup_timer := 0.0
var _swimming := false
var _swim_blend := 0.0


func _ready() -> void:
	add_to_group("camera_look")
	_attach_weapons()
	_playback = anim_tree.get("parameters/playback")
	_make_slide_mirror()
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
		ledge.wall_run_started.connect(_on_wall_run_started)
		ledge.hang_finished.connect(_on_hang_finished)
	if ladder != null:
		ladder.skeleton = skeleton
		ladder.ladder_started.connect(_on_ladder_started)
		ladder.exit_started.connect(_on_ladder_exit_started)
		ladder.ladder_finished.connect(_on_ladder_finished)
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


func _process(_delta: float) -> void:
	_rm_accum += anim_tree.get_root_motion_position()


## Соңғы физика кадрынан бергі түбір қозғалысы, әлемдегі көлденең жылдамдық ретінде.
## Root motion since the last physics step, as a horizontal world velocity.
func _take_root_motion(delta: float) -> Vector3:
	var d := skeleton.global_basis * _rm_accum
	_rm_accum = Vector3.ZERO
	d.y = 0.0
	if delta <= 0.0 or ragdoll != null and ragdoll.is_ragdoll():
		return Vector3.ZERO
	return d / delta


func _physics_process(delta: float) -> void:
	var rm_vel := _take_root_motion(delta)
	var rm_prev := _rm_vel
	_rm_vel = Vector3.ZERO
	if Input.is_action_just_pressed("jump"):
		_jump_buf = jump_buffer
	else:
		_jump_buf = maxf(_jump_buf - delta, 0.0)

	if Input.is_action_just_pressed("drop_weapon"):
		drop_weapon()
	if Input.is_action_just_pressed("weapon_next") and not is_down():
		next_weapon()
	if _wall_push != Vector3.ZERO and (traversal.is_active() or _emote != &"" or _swimming \
			or (ledge != null and ledge.is_active()) or (ladder != null and ladder.is_active())):
		_wall_push = Vector3.ZERO
		visual.position.x = 0.0
		visual.position.z = 0.0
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

	_update_gun_layers(delta)
	if _emote != &"":
		_update_emote(delta, rm_vel)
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

	if ladder != null and ladder.is_active():
		# Баспалдақта: денені LadderClimb қозғайды. On a ladder: LadderClimb moves the body.
		ladder.update_input(move_dir * amount, Input.is_action_just_pressed("jump"))
		_jump_buf = 0.0
		_face(ladder.get_direction(), delta * 2.0)
		_update_camera(delta)
		return

	if _update_swim(move_dir, amount, delta):
		return

	var target_speed := _speed_for(amount)
	# Өткен кадрдағы түбір қозғалысын алып тастаймыз, ол жиналып қалмасын.
	# Remove last frame's root motion so it does not pile up in the velocity.
	var hvel := Vector3(velocity.x - rm_prev.x, 0.0, velocity.z - rm_prev.z)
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

	# Баспалдаққа қарай жүрсек, өрмелей бастаймыз. Walking into a ladder starts climbing.
	if on_floor and ladder != null and not _sliding and _attack_step == 0 and ladder.try_attach(move_dir * amount):
		return
	# Баспалдақ жанында ▲ басса да ұстайды. Jump next to a ladder also grabs it.
	if on_floor and ladder != null and _jump_buf > 0.0 and not _sliding and _attack_step == 0 \
			and ladder.try_attach(move_dir if amount > 0.1 else _facing_dir(), 0.0):
		_jump_buf = 0.0
		return

	# Секіру: алдымен кедергіден өтуге тырысамыз. Jump: try traversal first.
	if _jump_buf > 0.0 and (_coyote > 0.0 or on_floor) and _windup <= 0.0:
		var probe := move_dir if amount > 0.1 else _facing_dir()
		# Жүгіріп келе жатып биік қабырғаға: табанмен басып шығамыз. Running at a
		# wall that is too high to jump to: wall run-up and climb over.
		if on_floor and ledge != null and not _crouched and ledge.try_wall_run(probe, hvel.length()):
			_jump_buf = 0.0
			return
		if traversal.try_start(probe, hvel.length()):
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

	# Жүгіріп келгенде аласа кедергіден өздігінен секіріп өтеміз, ал ерте секірсек,
	# ауада кедергіге жеткенде vault-қа ауысамыз. Running into a low obstacle vaults it
	# by itself; jumping too early turns into a vault when the body reaches it.
	if auto_vault and _try_auto_vault(on_floor, hvel, move_dir, amount):
		return

	# Ерте секіріп, биік қабырғаға ауада жетсек те, табанмен басып шығамыз.
	# Jumped early at a tall wall: start the run-up once the body is close to it.
	if not on_floor and ledge != null and _jumped and _air_time > 0.05 and _air_time < 0.9 and amount > 0.3 \
			and hvel.dot(move_dir) > 1.5 and ledge.try_wall_run(move_dir, hvel.length(), true):
		return

	# Ауада қол жететін жиек болса, асыламыз. Grab a reachable ledge while airborne.
	if not on_floor and ledge != null and _air_time > 0.05:
		if ledge.try_grab(_facing_dir(), move_dir * amount):
			return

	if not on_floor:
		velocity.y -= gravity * delta
		_air_time += delta
	velocity.x = hvel.x
	velocity.z = hvel.z
	if on_floor and _attack_step > 0:
		# Соққыда алға қадам: анимацияның өз жылжуы. Attack step-in from the clip itself.
		_rm_vel = rm_vel
		velocity += rm_vel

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
func _update_crouch(on_floor: bool, hvel: Vector3, move_dir: Vector3, _amount: float, delta: float) -> void:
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
			_start_slide(hvel, move_dir)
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


## Сырғу сол жаққа бұрылса, айналған анимация ойнайды. Slide toward the turn side.
func _make_slide_mirror() -> void:
	var lib := anim_player.get_animation_library(&"")
	if lib == null or not lib.has_animation(&"slide") or lib.has_animation(SLIDE_LEFT):
		return
	lib.add_animation(SLIDE_LEFT, AnimMirror.mirror(lib.get_animation(&"slide"), skeleton, "Armature/Skeleton3D"))


## Сырғу қай жаққа еңкейеді: джойстик жылдамдықтан солға бұрылса, сол жаққа.
## Which side the slide leans to: left when the stick turns left of the run direction.
static func slide_side_left(hvel: Vector3, move_dir: Vector3, prefer_left: bool) -> bool:
	if move_dir.length() < 0.2 or hvel.length() < 0.1:
		return prefer_left
	var a := Vector3(hvel.x, 0, hvel.z).signed_angle_to(Vector3(move_dir.x, 0, move_dir.z), Vector3.UP)
	if absf(a) < 0.05:
		return prefer_left
	return a > 0.0


func _start_slide(hvel: Vector3, move_dir := Vector3.ZERO) -> void:
	_slide_left = slide_side_left(hvel, move_dir, _slide_left)
	var node := (anim_tree.tree_root as AnimationNodeStateMachine).get_node(&"Slide") as AnimationNodeAnimation
	if node != null and anim_player.has_animation(SLIDE_LEFT):
		node.animation = SLIDE_LEFT if _slide_left else &"slide"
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
	# Манекенге соғылып сәл көтерілсе (секірмей), соққы үзілмейді.
	# A small bump off the floor (not a jump, e.g. pushed up by a flinching dummy)
	# does not cancel the combo.
	var grounded := on_floor or (not _jumped and _air_time < 0.25)
	var busy := not grounded or _sliding or _roll_timer > 0.0 or _windup > 0.0 or _slide_exit > 0.0 \
		or (_land_timer > 0.0 and _hard_land)
	if weapon == PISTOL:
		_update_pistol(pressed, busy, delta)
		return
	var combo: Array = ATTACKS[weapon]
	if _attack_step > 0:
		if busy:
			_attack_step = 0
			_attack_timer = 0.0
			_attack_queued = false
			return
		_attack_timer -= delta
		if _hit_pending and _attack_len - _attack_timer >= _hit_done_time:
			_hit_pending = false
			_melee_strike(combo[_attack_step - 1][3])
		if pressed and _attack_step < combo.size() and _attack_timer < _attack_len * combo_window:
			_attack_queued = true
		var chain_at: float = combo[_attack_step - 1][4]
		if _attack_queued and not _hit_pending and chain_at >= 0.0 and _attack_len - _attack_timer >= chain_at:
			_start_attack(_attack_step + 1) # қылыш: қалпына келу бөлігін кесіп келесі шабу (cut the recovery)
			return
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
	var item: Array = ATTACKS[weapon][step - 1]
	_attack_step = step
	_attack_queued = false
	_attack_len = anim_player.get_animation(item[1]).length
	_attack_timer = _attack_len
	_hit_pending = true
	_hit_done_time = item[2]
	var s: StringName = item[0]
	if _playback.get_current_node() == s:
		_playback.start(s) # сол соққыны басынан қайталау (restart the same hit)


## Соққы сәті: алдыңғы доғадағы (қылыштың айналмалы соққысы - айнала) нысандарға тиеді.
## Strike: hits targets in front (all around for the sword's spinning cut).
func _melee_strike(power: int) -> void:
	var reach := sword_reach if weapon == SWORD else fist_reach
	var fwd := _facing_dir()
	var min_dot := -1.0 if power >= 4 else 0.35
	var origin := global_position
	for n in get_tree().get_nodes_in_group("hittable"):
		var t := n as Node3D
		if t == null or t == self:
			continue
		var to := t.global_position - origin
		var dy := to.y
		to.y = 0.0
		var d := to.length()
		if d > reach + 0.3 or absf(dy) > 1.2:
			continue
		var dir := to / d if d > 0.01 else fwd
		if dir.dot(fwd) < min_dot:
			continue
		melee_hits += 1
		var point := t.global_position + Vector3.UP * (1.5 if weapon == FISTS and power < 3 else 1.2) - dir * 0.2
		t.take_hit(dir, power, point)
	for n in get_tree().get_nodes_in_group("breakable"):
		var b := n as Node3D
		if b == null or not b.has_method("apply_damage") or b.get("is_broken"):
			continue
		var p: Vector3 = b.get_closest_point(origin + Vector3.UP) if b.has_method("get_closest_point") else b.global_position
		var to2 := p - origin
		to2.y = 0.0
		if to2.length() > reach or (to2.length() > 0.05 and to2.normalized().dot(fwd) < min_dot):
			continue
		melee_hits += 1
		b.apply_damage(10.0 * power, p, fwd * 3.0 * power)


# ------------------------------------------------------------------ weapons

## Қаруды алды (жерден). Picked up a weapon: it is equipped at once.
## Бір қолда бір қару: жаңасын алса, ескісі жерге түседі. One weapon at a time:
## picking up a new one drops the one already carried.
func give_weapon(w: StringName) -> void:
	for other: StringName in [SWORD, PISTOL]:
		if other != w and _owned.has(other):
			_drop(other)
	_owned[w] = true
	if w == PISTOL:
		ammo = magazine_size
	equip(w)


## Қолдағы қаруды жерге тастау (X пернесі, «Тастау» батырмасы), сосын жұдырықпен ұрады.
## Drop the carried weapon (X key, «Тастау» button); then it fights with fists.
func drop_weapon() -> void:
	if weapon == FISTS or is_down():
		return
	_drop(weapon)
	equip(FISTS)


func _drop(w: StringName) -> void:
	_owned.erase(w)
	if weapon == w:
		_cancel_reload()
		_attack_step = 0
		_attack_queued = false
		weapon = FISTS
		if _sword_model:
			_sword_model.visible = false
		if _pistol_model:
			_pistol_model.visible = false
		weapon_changed.emit(weapon)
	var level := get_parent()
	if level == null:
		return
	var pick := Area3D.new()
	pick.set_script(load("res://scripts/weapon_pickup.gd"))
	pick.set("weapon", w)
	pick.set("pickup_delay", 1.2)
	pick.name = "Dropped_" + String(w)
	level.add_child(pick)
	var fwd := visual.global_basis.z
	fwd.y = 0.0
	pick.global_position = global_position + fwd.normalized() * 1.5 + Vector3.UP * 0.05


func has_weapon(w: StringName) -> bool:
	return _owned.has(w)


## Қарулардың үлгілерін оң қолдың сүйегіне іледі (жасырын тұрады).
## Hangs the weapon models on the right hand bone (hidden until equipped).
func _attach_weapons() -> void:
	var hand := BoneAttachment3D.new()
	hand.name = "RightHand"
	skeleton.add_child(hand)
	hand.bone_name = "hand_r"
	var mount := Node3D.new()
	mount.name = "WeaponMount"
	mount.transform = WeaponModels.grip_transform()
	hand.add_child(mount)
	_sword_model = WeaponModels.make_sword()
	_pistol_model = WeaponModels.make_pistol()
	for w in [_sword_model, _pistol_model]:
		w.visible = false
		mount.add_child(w)


## Қолдағы қаруды ауыстыру. Equip one of the owned weapons.
func equip(w: StringName) -> void:
	if not _owned.has(w):
		return
	if w != weapon:
		_cancel_reload()
		_attack_step = 0
		_attack_queued = false
	weapon = w
	if _sword_model:
		_sword_model.visible = w == SWORD
	if _pistol_model:
		_pistol_model.visible = w == PISTOL
	weapon_changed.emit(weapon)


## Келесі қару (Q пернесі, «Қару» батырмасы). Cycle to the next owned weapon.
func next_weapon() -> void:
	var i := WEAPON_ORDER.find(weapon)
	for k in range(1, WEAPON_ORDER.size() + 1):
		var w: StringName = WEAPON_ORDER[(i + k) % WEAPON_ORDER.size()]
		if _owned.has(w):
			equip(w)
			return


func is_reloading() -> bool:
	return _reload_timer > 0.0


## Тапаншаны оқтау. Reload the pistol (R key or the button).
func reload() -> void:
	if weapon != PISTOL or _reload_timer > 0.0 or ammo >= magazine_size or is_down():
		return
	_reload_timer = anim_player.get_animation(&"pistol_reload").length
	anim_tree.set("parameters/Move/gun_reload/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func _cancel_reload() -> void:
	if _reload_timer > 0.0:
		_reload_timer = 0.0
		anim_tree.set("parameters/Move/gun_reload/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)


## Тапанша: ату, оқ біткенде өзі оқтайды. Pistol: shoot, auto-reload when empty.
func _update_pistol(pressed: bool, busy: bool, delta: float) -> void:
	_attack_step = 0
	_fire_cd = maxf(_fire_cd - delta, 0.0)
	if _reload_timer > 0.0:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_reload_timer = 0.0
			ammo = magazine_size
		return
	if Input.is_action_just_pressed("reload"):
		reload()
		return
	if not pressed or busy or _fire_cd > 0.0:
		return
	if ammo <= 0:
		reload()
		return
	fire()


## Бір рет ату: оқ экранның ортасына (камера қарап тұрған жерге) ұшады.
## Fire once, at the point under the screen centre (where the camera looks).
func fire() -> Node:
	if weapon != PISTOL or ammo <= 0 or _reload_timer > 0.0:
		return null
	ammo -= 1
	shots_fired += 1
	_fire_cd = fire_interval
	if _crouched and _can_stand():
		_crouched = false
	var cam := get_viewport().get_camera_3d()
	var from := global_position + Vector3.UP * 1.4
	var dir := _facing_dir()
	if cam != null:
		var center := get_viewport().get_visible_rect().size * 0.5
		from = cam.project_ray_origin(center)
		dir = cam.project_ray_normal(center)
	# Кейіпкер атқан жаққа бұрылады. Turn to the shot direction.
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length() > 0.01:
		_yaw = atan2(flat.x, flat.z)
		_apply_visual_rotation()
	anim_tree.set("parameters/Move/gun_shot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	var exclude: Array[RID] = [get_rid()]
	if ragdoll != null:
		for pb in ragdoll.get_physical_bones():
			exclude.append(pb.get_rid())
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * gun_range, 1 | 4, exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var muzzle := _pistol_model.get_node("Muzzle") as Node3D if _pistol_model else null
	var muzzle_pos := muzzle.global_position if muzzle else global_position + Vector3.UP * 1.4
	var end := from + dir * gun_range
	var target: Node = null
	if not hit.is_empty():
		end = hit.position
		target = _resolve_target(hit.collider)
		if target != null and target.has_method("take_shot"):
			target.take_shot(dir, end)
		elif target != null and target.has_method("apply_damage"):
			target.apply_damage(35.0, end, dir * 6.0)
		elif hit.collider is RigidBody3D:
			(hit.collider as RigidBody3D).apply_impulse(dir * 8.0, end - (hit.collider as Node3D).global_position)
	GunFx.spawn(get_parent(), muzzle_pos, end, not hit.is_empty())
	shot_fired.emit(target)
	return target


## Тиген коллайдерден иесін табу (манекен, сынатын зат). Find the owner of a collider.
func _resolve_target(collider: Object) -> Node:
	var n := collider as Node
	for i in 6:
		if n == null:
			return null
		if n.is_in_group("hittable") or n.is_in_group("breakable"):
			return n
		n = n.get_parent()
	return null


## Тапанша ұстағанда жоғарғы дене тапанша позасында. Upper body holds the pistol.
func _update_gun_layers(delta: float) -> void:
	var want := 1.0 if weapon == PISTOL else 0.0
	# Қабырғаға тығыз тұрса, тапаншаны түсіріп ұстайды (қол қабырғаға кірмейді).
	# Right against a wall the pistol is lowered so the arms stay out of it.
	var rate := 5.0
	if _front_wall < 0.45 + Vector2(velocity.x, velocity.z).length() * 0.15:
		want = 0.0
		rate = 10.0
	_gun_blend = move_toward(_gun_blend, want, delta * rate)
	anim_tree.set("parameters/Move/gun_hold/blend_amount", _gun_blend)


## Бочка жарылысы шақырады (BalaExplosion). Barrel explosions call this.
func apply_damage(amount: float, hit_position := Vector3.INF, impulse := Vector3.ZERO) -> void:
	if amount < 15.0 or ragdoll == null:
		return
	var origin := global_position
	if impulse.length() > 0.01:
		origin = global_position - impulse.normalized() * 1.5
	elif hit_position.is_finite():
		origin = hit_position
	blast(origin, clampf(amount * 5.0, 150.0, 450.0), 6.0)


# ------------------------------------------------------------------ emotes

## Кітапханадағы 101 анимацияның кез келгенін кейіпкерге ойнату.
## Play any of the 101 library clips on the player. Move, jump or attack to stop.
func play_emote(clip: StringName) -> bool:
	if is_down() or not is_on_floor() or _swimming or traversal.is_active() \
			or (ledge != null and ledge.is_active()) or (ladder != null and ladder.is_active()):
		return false
	_sliding = false
	_roll_timer = 0.0
	_windup = 0.0
	_land_timer = 0.0
	if not anim_player.has_animation_library(&"lib"):
		var lib := LibraryClips.get_library()
		if lib == null:
			return false
		anim_player.add_animation_library(&"lib", lib)
	var full := StringName("lib/" + clip)
	if not anim_player.has_animation(full):
		return false
	var node := (anim_tree.tree_root as AnimationNodeStateMachine).get_node(&"Emote") as AnimationNodeAnimation
	node.animation = full
	var a := anim_player.get_animation(full)
	_emote = full
	_emote_stuck = 0.0
	_emote_timer = INF if a.loop_mode != Animation.LOOP_NONE else a.length
	_attack_step = 0
	_cancel_reload()
	_crouched = false
	velocity = Vector3.ZERO
	_playback.start(&"Emote")
	state = &"emote"
	state_changed.emit(state)
	return true


func stop_emote() -> void:
	if _emote == &"":
		return
	_emote = &""
	_set_state(&"Move")


func get_emote() -> StringName:
	return _emote


func _update_emote(delta: float, rm_vel := Vector3.ZERO) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	_emote_timer -= delta
	# Анимация басқа күйге ауысып кетсе (не ойнамай қалса), тоқтатамыз: кейіпкер қатып қалмасын.
	# If the tree left the Emote state, stop too, so the character never stays locked.
	if _playback.get_current_node() != &"Emote" and _playback.get_travel_path().is_empty():
		_emote_stuck += delta
	else:
		_emote_stuck = 0.0
	if input.length() > 0.2 or _emote_stuck > 0.3 or is_down() or ragdoll != null and ragdoll.is_ragdoll() or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("attack") \
			or Input.is_action_just_pressed("crouch") or _emote_timer <= 0.0:
		_jump_buf = 0.0
		stop_emote()
		return
	# Анимация алға жылжыса (домалау, шабу), капсула да жылжиды, қабырғадан өтпейді.
	# If the clip travels (roll, dash), the capsule moves with it and stops at walls.
	velocity = Vector3(rm_vel.x, velocity.y if not is_on_floor() else -1.0, rm_vel.z)
	if not is_on_floor():
		velocity.y -= gravity * delta
	move_and_slide()


## Құлап жатыр: денесі тынышталса, біраздан соң өзі тұрады, не секіру батырмасымен тұрады.
## Down: once the body is still, get up after a moment, or at once on jump.
func _update_ragdoll(delta: float) -> void:
	_down_total += delta
	if ragdoll.state == BalaRagdoll.State.SETTLED:
		_down_timer += delta
	# Тұру: дене тынышталса, не ▲ басылса, не дене әлі де сәл дірілдеп тұрса да біраздан соң
	# (телефонда физика толық тынышталмауы мүмкін), кейіпкер міндетті түрде тұрады.
	# Get up once the body is still, on jump, or anyway after a while: on phones the
	# physics may keep twitching and never fully settle, so never stay down for good.
	var slow := _ragdoll_speed() < 1.0
	var want := (ragdoll.state == BalaRagdoll.State.SETTLED and auto_get_up_delay > 0.0 and _down_timer >= auto_get_up_delay) \
		or (Input.is_action_just_pressed("jump") and _down_total > 0.6 and (slow or ragdoll.state == BalaRagdoll.State.SETTLED)) \
		or (_down_total > max_down_time and slow) or _down_total > max_down_time + 3.0
	if want:
		ragdoll.recover()
	_update_camera(delta)


## Рэгдолл сүйектерінің орташа жылдамдығы. Average speed of the ragdoll bodies.
func _ragdoll_speed() -> float:
	var bones := ragdoll.get_physical_bones()
	if bones.is_empty():
		return 0.0
	var v := 0.0
	for pb in bones:
		v += pb.linear_velocity.length()
	return v / bones.size()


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
	_down_total = 0.0
	_getup_timer = 0.0
	_attack_step = 0
	_emote = &""
	_cancel_reload()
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


## Аяқ сырғымайтын ойнату қарқыны. Playback rate that keeps the planted foot still.
static func loco_pace(speed: float, points: Array) -> float:
	if speed < 0.05:
		return 1.0
	var natural: float = points[points.size() - 1][1]
	for i in points.size() - 1:
		var a: Array = points[i]
		var b: Array = points[i + 1]
		if speed <= b[0]:
			natural = lerpf(a[1], b[1], (speed - a[0]) / (b[0] - a[0]))
			break
	return clampf(speed / natural, 0.5, 2.5) if natural > 0.01 else 1.0


func _apply_visual_rotation() -> void:
	visual.rotation = Vector3(0.0, _yaw, _lean)


## Алдағы биік қабырғаға дейінгі арақашықтық (капсула шетінен). Жүгірген адымда
## аяқ капсуладан 0.3 м алға шығады, сондықтан қабырғаға жақындағанда адымды
## қысқартамыз, аяқ қабырғаға кірмейді. Distance from the capsule front to a tall
## wall ahead. A running stride reaches about 0.3 m past the capsule, so near a
## wall the stride is shortened and the feet never go into it.
func _measure_wall_ahead() -> void:
	_wall_ahead = 9.0
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	if hv.length() < 0.5 or not is_on_floor():
		return
	var dir := hv.normalized()
	var space := get_world_3d().direct_space_state
	for h: float in [0.15, 0.6]:
		var from: Vector3 = global_position + Vector3.UP * h
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 1.2, collision_mask, [get_rid()])
		var hit := space.intersect_ray(q)
		if hit.is_empty() or (hit.normal as Vector3).y > 0.5:
			continue
		var d: float = from.distance_to(hit.position) - 0.3
		_wall_ahead = minf(_wall_ahead, d)


## Қабырғаға тіреліп тұрғанда аяқ ұшы, қол не бас қабырғаға кірсе, модельді сәл
## кейін жылжытамыз (капсула орнында қалады). When a toe, hand or the head pokes
## into a wall the character is pressed against, the model is nudged back a little
## (the capsule stays where it is).
func _update_wall_push(delta: float) -> void:
	var want := Vector3.ZERO
	_front_wall = 9.0
	if skeleton != null and is_on_floor() and _emote == &"" and _roll_timer <= 0.0 and not _sliding:
		if _push_bones.is_empty():
			for b in skeleton.get_bone_count():
				var bn := skeleton.get_bone_name(b)
				if bn != "root" and not bn.begins_with("ik_"):
					_push_bones.append(b)
		var fwd := _facing_dir()
		var from := global_position + Vector3.UP * 0.15
		var q := PhysicsRayQueryParameters3D.create(from, from + fwd * 0.9, collision_mask, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and (hit.normal as Vector3).y < 0.5:
			var n := Vector3((hit.normal as Vector3).x, 0.0, (hit.normal as Vector3).z).normalized()
			var hp: Vector3 = hit.position
			_front_wall = from.distance_to(hp) - 0.3
			var deepest := 0.0
			for b in _push_bones:
				var p := skeleton.global_transform * skeleton.get_bone_global_pose(b).origin - _wall_push
				deepest = maxf(deepest, (hp - p).dot(n))
			if deepest > 0.0:
				want = n * minf(deepest + 0.06, 0.35)
	_wall_push = _wall_push.lerp(want, clampf(20.0 * delta, 0.0, 1.0))
	visual.position.x = _wall_push.x
	visual.position.z = _wall_push.z


func _update_animation() -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	_measure_wall_ahead()
	_update_wall_push(get_physics_process_delta_time())
	var window := 0.35 + speed * 0.12
	if _wall_ahead < window:
		# Қабырға алдында адым қысқарады (жылдам болса, ертерек). Short steps right in
		# front of a wall, starting earlier the faster we go.
		speed = minf(speed, lerpf(walk_speed, speed, clampf((_wall_ahead - 0.1) / (window - 0.1), 0.0, 1.0)))
	anim_tree.set("parameters/Move/locomotion/blend_position", speed)
	anim_tree.set("parameters/Move/crouch/blend_position", speed)
	anim_tree.set("parameters/Move/stance/blend_amount", _stance)
	var pace := lerpf(loco_pace(speed, LOCO_POINTS), loco_pace(speed, CROUCH_POINTS), _stance)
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
	elif _attack_step > 0 and ATTACKS.has(weapon) and (is_on_floor() or not _jumped):
		new_state = ATTACKS[weapon][_attack_step - 1][0]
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
		var urgent := s in [&"Jump", &"JumpStand", &"Vault", &"Mantle", &"WallRun"]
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


## Жүгіріп келгенде немесе ерте секіргенде аласа кедергіден өту.
## Automatic vault when running into a low obstacle, or after jumping too early.
func _try_auto_vault(on_floor: bool, hvel: Vector3, move_dir: Vector3, amount: float) -> bool:
	var speed := hvel.length()
	if speed < auto_vault_speed or amount < 0.5 or _sliding or _crouched or _attack_step > 0 or _roll_timer > 0.0:
		return false
	if move_dir.dot(hvel / speed) < 0.7:
		return false
	if on_floor:
		return traversal.try_start(move_dir, speed, auto_vault_reach, false, true)
	if _air_time > 0.03 and velocity.y > -6.0:
		return traversal.try_start(hvel / speed, speed, auto_vault_reach + 0.1, true, true)
	return false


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


func _on_wall_run_started(duration: float) -> void:
	velocity = Vector3.ZERO
	_jumped = false
	_air_time = 0.0
	_land_timer = 0.0
	_windup = 0.0
	var anim_len := anim_player.get_animation(&"jump_run").length
	anim_tree.set("parameters/WallRun/speed/scale", anim_len / duration)
	_set_state(&"WallRun")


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
	match ledge.get_phase():
		LedgeHang.OVER:
			_set_state(&"LedgeClimb")
		LedgeHang.WALL:
			_set_state(&"WallRun")
		_:
			_set_state(&"Hang")
	# Жылжығанда дене сәл тербеледі. A slight sway while shimmying.
	_lean = lerpf(_lean, -ledge.get_shimmy_speed() * 0.12, 6.0 * delta)
	_apply_visual_rotation()


## HUD үшін жылдамдық. (Horizontal speed for the HUD.)
func get_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


# ------------------------------------------------------------------ swim

## Су ішінде жүзу. true: бұл кадрды жүзу басқарды. Swimming; true when it handled the frame.
func _update_swim(move_dir: Vector3, amount: float, delta: float) -> bool:
	var depth := WaterVolume.depth_at(get_tree(), global_position)
	if not _swimming:
		if depth <= swim_depth:
			return false
		_start_swim()
	elif depth < 0.0 or (depth < leave_depth and is_on_floor()):
		_stop_swim()
		return false
	# Жиекке қарап секірсек, судан шығамыз (жиекке көтерілу). Jump at the edge to climb out.
	if Input.is_action_just_pressed("jump") and amount > 0.1 and traversal.try_start(move_dir, 0.0):
		_stop_swim()
		return true
	var target := (swim_fast_speed if Input.is_action_pressed("sprint") else swim_speed) * amount
	var hvel := Vector3(velocity.x, 0.0, velocity.z).move_toward(move_dir * target, swim_accel * delta)
	var vy := velocity.y
	if Input.is_action_pressed("crouch"):
		vy = move_toward(vy, -dive_speed, 6.0 * delta)
	else:
		# Қалқу: табанды float_depth тереңдікте ұстаймыз. Buoyancy holds the feet at float_depth.
		var fd := lerpf(float_depth_idle, float_depth, _swim_blend)
		vy = move_toward(vy, clampf((depth - fd) * 3.0, -2.0, 1.5), 8.0 * delta)
	velocity = Vector3(hvel.x, vy, hvel.z)
	move_and_slide()
	if amount > 0.05:
		_face(move_dir, delta * 0.6)
	else:
		_lean = lerpf(_lean, 0.0, 8.0 * delta)
		_apply_visual_rotation()
	_swim_blend = move_toward(_swim_blend, clampf(hvel.length() / swim_speed, 0.0, 1.0), 4.0 * delta)
	anim_tree.set("parameters/Swim/blend/blend_amount", _swim_blend)
	_set_state(&"Swim")
	_update_camera(delta)
	return true


func _start_swim() -> void:
	_swimming = true
	if _sliding:
		_sliding = false
	_crouched = false
	var cap := body_shape.shape as CapsuleShape3D
	if cap != null:
		cap.height = stand_height
		body_shape.position.y = stand_height * 0.5
	_attack_step = 0
	_roll_timer = 0.0
	_land_timer = 0.0
	_windup = 0.0
	_air_time = 0.0
	_jumped = false
	# Суға түскенде құлау тез басылады. Water stops a fall quickly.
	velocity.y *= 0.35


func _stop_swim() -> void:
	_swimming = false
	_swim_blend = 0.0


## Жүзіп жүр ме. (Swimming now?)
func is_swimming() -> bool:
	return _swimming


# ------------------------------------------------------------------ ladder

func _on_ladder_started() -> void:
	velocity = Vector3.ZERO
	_jumped = false
	_air_time = 0.0
	_set_state(&"Ladder")


func _on_ladder_exit_started(duration: float) -> void:
	var anim_len := anim_player.get_animation(&"ledge_climb").length
	anim_tree.set("parameters/LedgeClimb/speed/scale", anim_len / duration)
	_set_state(&"LedgeClimb")


func _on_ladder_finished(on_top: bool) -> void:
	_jumped = false
	if on_top:
		_air_time = 0.0
		_set_state(&"Move")
	else:
		_air_time = 0.2
		_set_state(&"Move" if is_on_floor() else &"Fall")
