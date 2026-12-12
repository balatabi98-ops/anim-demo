class_name LedgeHang
extends Node
## Жиекке асылу, жиекпен оңға-солға жылжу, үстіне шығу және түсу.
## Қолдар жиекке TwoBoneIK3D арқылы дәл қойылады (Godot 4.6+).
## Ledge grab, hang, shimmy, climb up and drop for any CharacterBody3D, with the
## hands placed exactly on the edge by TwoBoneIK3D (Godot 4.6+).
##
## Қолдану / Usage:
##   1. Бұл түйінді CharacterBody3D-ның баласы етіп қосыңыз (or set [member character]).
##   2. Кейіпкер ауада болғанда әр physics кадрда [method try_grab] шақырыңыз.
##      true қайтарса, асылу басталды. (Call while airborne; true = hanging.)
##   3. [method is_active] true болғанда денені өзіңіз қозғамаңыз, тек әр кадрда
##      [method update_input] шақырыңыз. (While active, only feed input.)
##   4. Анимацияны сигналдардан қосыңыз. Қол IK үшін [member skeleton] беріңіз.
##      (Drive animation from the signals; set [member skeleton] for hand IK.)

## Асылу басталды. (Started hanging.)
signal hang_started(info: Dictionary)
## Үстіне шығу басталды: алдымен тартылу (pull), сосын жиектен асу (over).
## Climb began: first the pull-up, then the move over the edge.
signal climb_started(pull_duration: float, over_duration: float)
## Дене жиекке жетті, енді жиектен асады (шығу анимациясын осы жерде қосыңыз).
## The body reached the edge and now moves over it (start the climb clip here).
signal climb_over_started(duration: float)
## Асылу аяқталды. climbed = true: үстіне шықты, false: түсіп кетті.
## Finished. climbed = true: standing on top, false: let go.
signal hang_finished(climbed: bool)

const HANG := &"hang"
const PULL := &"pull"
const OVER := &"over"

@export var character: CharacterBody3D
@export_group("Shape")
## Кейіпкер капсуласы (бос орынды тексеру үшін). Character capsule for room checks.
@export var capsule_radius := 0.3
@export var capsule_height := 1.8
@export_flags_3d_physics var collision_mask := 1
@export_group("Detection")
## Жиек аяқтан осы аралықта болса, қол жетеді (метр). Ledge height above the feet
## that the hands can reach. Аласа жиектерге TraversalVault (mantle) қолданыңыз.
@export var grab_min_height := 1.5
@export var grab_max_height := 2.2
## Қабырғаны қаншалық алыстан іздейді (капсула шетінен). Wall search distance.
@export var reach_distance := 0.45
## Кейіпкер қабырғаға осы бұрыштан қиғаш қараса, ұстамайды. Max facing angle.
@export_range(0.0, 90.0) var max_facing_angle := 55.0
## Асылғанда аяқ жерден кемінде осынша жоғары болуы керек. Feet must hang this high.
@export var min_feet_clearance := 0.25
## Түсіп кеткен соң қайта ұстауға дейінгі уақыт. Delay before grabbing again.
@export var regrab_cooldown := 0.5
@export_group("Hang")
## Асылғанда дене (CharacterBody3D origin) жиектен қаншалық төмен. Body below the top.
@export var hang_depth := 1.84
## Асылғанда дене осі қабырғадан қаншалық алыс. Body distance from the wall face.
@export var hang_wall_distance := 0.2
## Жиекке тартылып жабысу уақыты. Time to settle onto the ledge.
@export var snap_time := 0.15
## Жиекпен жылжу жылдамдығы (м/с). Shimmy speed.
@export var shimmy_speed := 0.9
@export_group("Climb")
## Тартылу уақыты және соңында дене жиектен қаншалық төмен. Pull-up time and depth.
@export var pull_duration := 0.45
@export var pull_depth := 1.0
## Жиектен асу уақыты және дене жиекке жететін сәт (0..1). Over-the-edge timing.
@export var over_duration := 0.75
@export_range(0.1, 0.95) var over_edge_time := 0.65
## Шыққан соң жиектен қаншалық ішке тұрады. How far in from the edge it stands.
@export var stand_depth := 0.45
@export_group("Hand IK")
## Қол IK үшін қаңқа. Бос қалса, IK қосылмайды. Skeleton for hand IK (optional).
@export var skeleton: Skeleton3D
@export var use_hand_ik := true
## Иық, шынтақ, білек сүйектері. Upper arm, forearm and hand bones.
@export var left_arm := PackedStringArray(["upperarm_l", "lowerarm_l", "hand_l"])
@export var right_arm := PackedStringArray(["upperarm_r", "lowerarm_r", "hand_r"])
## Иықтың аяқтан биіктігі және иықтардың арасы (шынтақ бағыты үшін).
## Shoulder height above the feet and half the shoulder width (for elbow poles).
@export var shoulder_height := 1.4
@export var shoulder_half_width := 0.2
## Жиектегі қолдардың арасы. Distance between the hands on the ledge.
@export var hand_spacing := 0.42
## Білек жиектен қаншалық жоғары және сыртта. Wrist offset above / outside the edge.
@export var hand_up_offset := 0.03
@export var hand_out_offset := 0.04
## IK қосылу/өшу уақыты. IK blend in/out time.
@export var ik_blend_time := 0.12
## Жылжығанда қол адымы: уақыты және қай қашықтықта адым басады.
## Hand steps while shimmying: step time and the distance that triggers a step.
@export var hand_step_time := 0.16
@export var hand_step_distance := 0.14

var _phase: StringName = &""
var _normal := Vector3.BACK
var _edge := Vector3.ZERO
var _top_y := 0.0
var _stand := Vector3.ZERO
var _can_climb := false
var _time := 0.0
var _snap_from := Vector3.ZERO
var _climb_from := Vector3.ZERO
var _climb_up := Vector3.ZERO
var _climb_over := Vector3.ZERO
var _cooldown := 0.0
var _move := Vector3.ZERO
var _climb_req := false
var _drop_req := false
var _shimmy := 0.0
var _last_info := {}

var _ik: TwoBoneIK3D
var _targets: Array[Marker3D] = []
var _poles: Array[Marker3D] = []
var _ik_weight := 0.0
var _anchors: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _step_hand := -1
var _step_from := Vector3.ZERO
var _step_to := Vector3.ZERO
var _step_t := 0.0


func _ready() -> void:
	if character == null and get_parent() is CharacterBody3D:
		character = get_parent()
	# Кейін қосамыз: skeleton-ды ата-ана өз _ready ішінде бере алады.
	# Deferred, so a parent may still assign the skeleton in its own _ready.
	_setup_ik.call_deferred()


# ------------------------------------------------------------------ API

## Асылып тұр ма немесе шығып жатыр ма. (Hanging or climbing?)
func is_active() -> bool:
	return _phase != &""


## Кезең: "hang", "pull", "over" немесе бос. (Current phase.)
func get_phase() -> StringName:
	return _phase


## Кейіпкер қарауы керек бағыт (қабырғаға қарай). Facing direction (into the wall).
func get_direction() -> Vector3:
	return -_normal


## Қабырға нормалі (кейіпкерге қарай). Wall normal, pointing at the character.
func get_wall_normal() -> Vector3:
	return _normal


## Жиекпен жылжу жылдамдығы: оң сан - оңға, теріс - солға. Signed shimmy speed.
func get_shimmy_speed() -> float:
	return _shimmy


## Қазіргі кезеңнің прогресі 0..1. (Progress of the current phase.)
func get_phase_progress() -> float:
	match _phase:
		HANG:
			return clampf(_time / snap_time, 0.0, 1.0)
		PULL:
			return clampf(_time / pull_duration, 0.0, 1.0)
		OVER:
			return clampf(_time / over_duration, 0.0, 1.0)
	return 0.0


## Үстіне шығуға бола ма (үстінде орын бар ма). Is there room to climb up?
func can_climb() -> bool:
	return _can_climb


## Қол нысанасының орны (0 - сол, 1 - оң). IK-сыз демоларға ыңғайлы.
## World position of a hand target (0 left, 1 right); handy without a skeleton.
func get_hand_target(index: int) -> Vector3:
	return _hand_world(index)


## IK салмағы 0..1. (Current hand IK weight.)
func get_ik_weight() -> float:
	return _ik_weight


## Соңғы тексерудің нәтижесі. (Result of the last check, for debug HUDs.)
func get_last_info() -> Dictionary:
	return _last_info


## Ауада әр кадр шақырыңыз. facing: кейіпкер қарап тұрған бағыт, move_dir: джойстик.
## Call every airborne physics frame. Returns true when a hang began.
func try_grab(facing: Vector3, move_dir := Vector3.ZERO) -> bool:
	if _phase != &"" or _cooldown > 0.0 or character == null or character.is_on_floor():
		return false
	var info := analyze(facing)
	_last_info = info
	if info.is_empty():
		return false
	if move_dir.length() > 0.1 and move_dir.dot(info.normal) > 0.3:
		return false # қабырғадан кері тартып тұр (pulling away)
	_begin_hang(info)
	return true


## Асылып тұрғанда әр кадр шақырыңыз. move_dir: әлемдегі бағыт (камераға қатысты),
## climb: шығу батырмасы басылды, drop: түсу батырмасы басылды.
## Feed input every physics frame while active. Pulling the stick away from the
## wall also lets go.
func update_input(move_dir: Vector3, climb: bool, drop: bool) -> void:
	_move = Vector3(move_dir.x, 0.0, move_dir.z)
	_climb_req = _climb_req or climb
	_drop_req = _drop_req or drop


## Жиекті бірден жіберу. (Let go immediately.)
func release() -> void:
	if _phase != &"":
		_finish(false)


## Берілген бағытта ұстауға болатын жиекті іздейді, асылуды бастамайды.
## Look for a grabbable ledge without starting. Returns {} when none.
func analyze(direction: Vector3) -> Dictionary:
	if character == null:
		return {}
	var dir := Vector3(direction.x, 0.0, direction.z)
	if dir.length_squared() < 0.0001:
		return {}
	dir = dir.normalized()
	var space := character.get_world_3d().direct_space_state
	var feet := character.global_position

	# 1) Алдыңғы қабырға (кеуде биіктігінде). Wall face at chest height.
	var probe_y := feet.y + grab_min_height - 0.1
	var from := Vector3(feet.x, probe_y, feet.z)
	var wall := _ray(space, from, from + dir * (capsule_radius + reach_distance))
	if wall.is_empty():
		return {}
	var n := Vector3((wall.normal as Vector3).x, 0.0, (wall.normal as Vector3).z)
	if absf((wall.normal as Vector3).y) > 0.3 or n.length_squared() < 0.01:
		return {}
	n = n.normalized()
	if dir.dot(-n) < cos(deg_to_rad(max_facing_angle)):
		return {}
	var hit: Vector3 = wall.position

	# 2) Үстіңгі бет қол жететін биіктікте ме. Is the top within reach?
	var probe := hit - n * 0.12
	var top := _ray(space, Vector3(probe.x, feet.y + grab_max_height + 0.05, probe.z), Vector3(probe.x, feet.y + grab_min_height - 0.12, probe.z))
	if top.is_empty() or (top.normal as Vector3).y < 0.7:
		return {}
	var top_y: float = (top.position as Vector3).y
	var height := top_y - feet.y
	if height < grab_min_height or height > grab_max_height:
		return {}
	var edge := Vector3(hit.x, top_y, hit.z)
	if not _edge_clear(space, edge, n):
		return {}

	# 3) Асылатын орын: аяқ жерге тимеуі, денеге орын болуы керек.
	# Hang spot: feet off the ground and room for the body.
	var hang := edge + n * hang_wall_distance
	hang.y = top_y - hang_depth
	if not _ray(space, hang + Vector3.UP * 0.05, hang + Vector3.DOWN * min_feet_clearance).is_empty():
		return {} # тым аласа: mantle қолданыңыз (too low, use a mantle)
	if not _capsule_free(space, hang + n * 0.08, capsule_radius * 0.6, capsule_height * 0.9):
		return {}

	var info := {
		"edge": edge,
		"normal": n,
		"top_y": top_y,
		"height": height,
		"hang": hang,
	}
	_add_climb_info(space, info)
	return info


# ------------------------------------------------------------------ hang

func _begin_hang(info: Dictionary) -> void:
	_phase = HANG
	_time = 0.0
	_normal = info.normal
	_edge = info.edge
	_top_y = info.top_y
	_stand = info.stand
	_can_climb = info.can_climb
	_snap_from = character.global_position
	_shimmy = 0.0
	_climb_req = false
	_drop_req = false
	character.velocity = Vector3.ZERO
	_anchors[0] = _hand_ideal(0)
	_anchors[1] = _hand_ideal(1)
	_step_hand = -1
	hang_started.emit(info)


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if _phase != &"":
		_time += delta
		if _phase == HANG:
			_process_hang(delta)
		else:
			_process_climb()
	_climb_req = false
	_drop_req = false
	_update_ik(delta)


func _hang_position() -> Vector3:
	return _edge + _normal * hang_wall_distance + Vector3.DOWN * hang_depth


func _right() -> Vector3:
	return (-_normal).cross(Vector3.UP).normalized()


func _process_hang(delta: float) -> void:
	var target := _hang_position()
	if _time < snap_time:
		character.global_position = _snap_from.lerp(target, smoothstep(0.0, 1.0, _time / snap_time))
		return
	var right := _right()
	var side := _move.dot(right)
	var away := _move.dot(_normal)
	if _drop_req or (away > 0.6 and absf(side) < 0.5):
		_finish(false)
		return
	if _climb_req and _can_climb:
		_begin_climb()
		return

	# Жиекпен жылжу. Shimmy along the ledge.
	var want := 0.0
	if absf(side) > 0.35:
		want = signf(side) * shimmy_speed * clampf(0.4 + (absf(side) - 0.35) / 0.45, 0.0, 1.0)
	_shimmy = move_toward(_shimmy, want, shimmy_speed * 6.0 * delta)
	if absf(_shimmy) > 0.001:
		var lead := right * signf(_shimmy)
		var next := _probe_ledge(_edge + right * _shimmy * delta, lead)
		if next.is_empty():
			_shimmy = 0.0 # жиектің шеті немесе кедергі (end of the ledge or blocked)
		else:
			_edge = next.edge
			_normal = next.normal
			_top_y = next.top_y
			_stand = next.stand
			_can_climb = next.can_climb
	character.global_position = _hang_position()
	_update_hand_steps(delta)


## Жиектің берілген нүктеде бар-жоғы (асылып тұрған жиекпен бірдей биіктікте).
## Is the same ledge present at this point?
func _ledge_at(space: PhysicsDirectSpaceState3D, point: Vector3) -> Dictionary:
	var y := _top_y - 0.1
	var at := Vector3(point.x, y, point.z)
	var wall := _ray(space, at + _normal * 0.4, at - _normal * 0.3)
	if wall.is_empty():
		return {}
	var n := Vector3((wall.normal as Vector3).x, 0.0, (wall.normal as Vector3).z)
	if n.length_squared() < 0.01:
		return {}
	n = n.normalized()
	if n.dot(_normal) < 0.85:
		return {} # бұрыштан бұрылмаймыз (no corners)
	var hit: Vector3 = wall.position
	var probe := hit - n * 0.1
	var top := _ray(space, Vector3(probe.x, _top_y + 0.25, probe.z), Vector3(probe.x, _top_y - 0.2, probe.z))
	if top.is_empty() or (top.normal as Vector3).y < 0.7:
		return {}
	var ty: float = (top.position as Vector3).y
	if absf(ty - _top_y) > 0.12:
		return {}
	var edge := Vector3(hit.x, ty, hit.z)
	if not _edge_clear(space, edge, n):
		return {}
	return {"edge": edge, "normal": n, "top_y": ty}


func _probe_ledge(edge_guess: Vector3, lead: Vector3) -> Dictionary:
	var space := character.get_world_3d().direct_space_state
	var c := _ledge_at(space, edge_guess)
	if c.is_empty():
		return {}
	# Алдыңғы қол да жиекті ұстай алуы керек. The leading hand needs ledge too.
	if _ledge_at(space, (c.edge as Vector3) + lead * (hand_spacing * 0.5 + 0.1)).is_empty():
		return {}
	var body_now := character.global_position + Vector3.UP * (capsule_height * 0.5)
	var body_next := (c.edge as Vector3) + (c.normal as Vector3) * hang_wall_distance + Vector3.DOWN * (hang_depth - capsule_height * 0.5)
	if not _ray(space, body_now, body_next + lead * capsule_radius).is_empty():
		return {}
	var feet := body_next + Vector3.DOWN * (capsule_height * 0.5)
	if not _ray(space, feet + Vector3.UP * 0.05, feet + Vector3.DOWN * min_feet_clearance).is_empty():
		return {}
	_add_climb_info(space, c)
	return c


# ------------------------------------------------------------------ climb

func _begin_climb() -> void:
	_phase = PULL
	_time = 0.0
	_shimmy = 0.0
	_climb_from = character.global_position
	_climb_up = _edge + _normal * hang_wall_distance
	_climb_up.y = _top_y - pull_depth
	_climb_over = _edge - _normal * 0.1
	_climb_over.y = _top_y - 0.2
	climb_started.emit(pull_duration, over_duration)


func _process_climb() -> void:
	if _phase == PULL:
		var u := clampf(_time / pull_duration, 0.0, 1.0)
		character.global_position = _climb_from.lerp(_climb_up, smoothstep(0.0, 1.0, u))
		if u >= 1.0:
			_phase = OVER
			_time = 0.0
			climb_over_started.emit(over_duration)
		return
	var v := clampf(_time / over_duration, 0.0, 1.0)
	if v < over_edge_time:
		character.global_position = _climb_up.lerp(_climb_over, smoothstep(0.0, 1.0, v / over_edge_time))
	else:
		character.global_position = _climb_over.lerp(_stand, smoothstep(0.0, 1.0, (v - over_edge_time) / (1.0 - over_edge_time)))
	if v >= 1.0:
		_finish(true)


func _finish(climbed: bool) -> void:
	_phase = &""
	_shimmy = 0.0
	_step_hand = -1
	if climbed:
		character.velocity = Vector3.ZERO
	else:
		character.velocity = _normal * 1.2
		_cooldown = regrab_cooldown
	hang_finished.emit(climbed)


func _add_climb_info(space: PhysicsDirectSpaceState3D, info: Dictionary) -> void:
	var edge: Vector3 = info.edge
	var n: Vector3 = info.normal
	var stand := edge - n * stand_depth
	stand.y = (info.top_y as float) + 0.02
	var support := _ray(space, stand + Vector3.UP * 0.3, stand + Vector3.DOWN * 0.25)
	info.stand = stand
	info.can_climb = not support.is_empty() and _capsule_free(space, stand, capsule_radius * 0.95, capsule_height * 0.95)


# ------------------------------------------------------------------ hand IK

func _setup_ik() -> void:
	if not use_hand_ik or skeleton == null or _ik != null:
		return
	_ik = TwoBoneIK3D.new()
	_ik.name = "LedgeHandIK"
	skeleton.add_child(_ik)
	_ik.setting_count = 2
	for i in 2:
		var bones := left_arm if i == 0 else right_arm
		_ik.set_root_bone_name(i, bones[0])
		_ik.set_middle_bone_name(i, bones[1])
		_ik.set_end_bone_name(i, bones[2])
		var t := Marker3D.new()
		t.name = "HandTarget%d" % i
		add_child(t)
		var p := Marker3D.new()
		p.name = "ElbowPole%d" % i
		add_child(p)
		_targets.append(t)
		_poles.append(p)
		_ik.set_target_node(i, _ik.get_path_to(t))
		_ik.set_pole_node(i, _ik.get_path_to(p))
	_ik.influence = 0.0
	_ik.active = false


func _hand_ideal(index: int) -> Vector3:
	var side := -1.0 if index == 0 else 1.0
	return _edge + _right() * side * hand_spacing * 0.5


func _hand_world(index: int) -> Vector3:
	var p := _anchors[index]
	if index == _step_hand:
		var t := smoothstep(0.0, 1.0, _step_t)
		p = _step_from.lerp(_step_to, t)
		var lift := sin(t * PI)
		p += Vector3.UP * lift * 0.05 + _normal * lift * 0.05
	return p + Vector3.UP * hand_up_offset + _normal * hand_out_offset


## Жылжығанда қолдар кезекпен адым басады: алдымен жылжу жағындағы қол.
## While shimmying the hands step in turn, the leading hand first.
func _update_hand_steps(delta: float) -> void:
	if _step_hand >= 0:
		_step_t += delta / hand_step_time
		if _step_t >= 1.0:
			_anchors[_step_hand] = _step_to
			_step_hand = -1
		return
	var dir := signf(_shimmy)
	var order := [1, 0] if dir > 0.0 else [0, 1]
	for i: int in order:
		var ideal := _hand_ideal(i) + _right() * dir * 0.06
		if _anchors[i].distance_to(ideal) > hand_step_distance:
			_step_hand = i
			_step_t = 0.0
			_step_from = _anchors[i]
			_step_to = ideal
			return


func _update_ik(delta: float) -> void:
	var want := 0.0
	match _phase:
		HANG, PULL:
			want = 1.0
		OVER:
			# Дене жиекке көтерілгенде қолдар жиектен босайды. Hands let go over the edge.
			want = 1.0 - smoothstep(0.1, 0.45, get_phase_progress())
	_ik_weight = move_toward(_ik_weight, want, delta / maxf(ik_blend_time, 0.001))
	if _ik == null:
		return
	_ik.influence = _ik_weight
	_ik.active = _ik_weight > 0.0
	if _ik_weight <= 0.0:
		return
	var right := _right()
	var pull := 0.0
	if _phase == PULL:
		pull = get_phase_progress()
	elif _phase == OVER:
		pull = 1.0
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_targets[i].global_position = _hand_world(i)
		var shoulder := character.global_position + Vector3.UP * shoulder_height + right * side * shoulder_half_width
		# Асылғанда шынтақ жанға, тартылғанда артқа қарайды. Elbows out when hanging, back when pulling.
		var hang_pole := shoulder + right * side * 0.5 - _normal * 0.15 - Vector3.UP * 0.1
		var pull_pole := shoulder + right * side * 0.25 + _normal * 0.5 - Vector3.UP * 0.2
		_poles[i].global_position = hang_pole.lerp(pull_pole, pull)


# ------------------------------------------------------------------ helpers

func _edge_clear(space: PhysicsDirectSpaceState3D, edge: Vector3, n: Vector3) -> bool:
	# Жиектің үсті бос болуы керек (қол сыяды). Room above the edge for the hands.
	var y := edge.y + 0.12
	return _ray(space, Vector3(edge.x, y, edge.z) + n * 0.1, Vector3(edge.x, y, edge.z) - n * 0.25).is_empty()


func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, collision_mask, [character.get_rid()])
	return space.intersect_ray(q)


func _capsule_free(space: PhysicsDirectSpaceState3D, feet: Vector3, radius: float, height: float) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = maxf(height, radius * 2.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = collision_mask
	q.exclude = [character.get_rid()]
	q.transform = Transform3D(Basis(), feet + Vector3.UP * (shape.height * 0.5 + 0.06))
	return space.intersect_shape(q, 1).is_empty()
