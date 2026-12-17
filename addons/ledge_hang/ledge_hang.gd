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
## Қабырғаға жүгіріп шығу басталды: жүгіру, табанмен қабырғаны басу, итеріліп
## жиекті ұстау (duration), сосын бірден үстіне шығады.
## Wall run-up began: run in, plant a foot on the wall, push up and catch the edge
## (duration), then it climbs straight over.
signal wall_run_started(duration: float)
## Асылу аяқталды. climbed = true: үстіне шықты, false: түсіп кетті.
## Finished. climbed = true: standing on top, false: let go.
signal hang_finished(climbed: bool)
## Сыртқы бұрыштан келесі бетке бұрыла бастады. Started turning round an outside corner.
signal corner_turned(new_normal: Vector3)

const HANG := &"hang"
const PULL := &"pull"
const OVER := &"over"
const WALL := &"wall"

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
## Сыртқы бұрышта жиекпен келесі қабырғаға бұрылу уақыты (0 - бұрылмайды).
## Time to swing around an outside corner onto the next wall face (0 turns it off).
@export var corner_turn_time := 0.55
@export_group("Climb")
## Тартылу уақыты және соңында дене жиектен қаншалық төмен. Pull-up time and depth.
@export var pull_duration := 0.45
@export var pull_depth := 1.0
## Жиектен асу уақыты. Over-the-edge time.
@export var over_duration := 0.75
## Шыққан соң жиектен қаншалық ішке тұрады. How far in from the edge it stands.
@export var stand_depth := 0.45
## Орын болса, шығу қадамы жиектен осынша ішке апарады (анимацияның өз жүрісі).
## When there is room, the climb carries the body this far in from the edge, as
## far as the climb clip itself travels, so the feet step onto the top instead of
## hopping in place.
@export var over_reach := 1.2
## Жиектен асқанда дененің көтерілуі: (уақыт 0..1, көтерілу үлесі 0..1) нүктелері.
## Әдепкі мәндер бірге келетін ClimbUp анимациясына сәйкес: бүгілген аяқтар жиектің
## үстіне тиіп тұрады, ауада қалқымайды. Өз анимацияңызға қарай өзгертіңіз.
## How the body rises over the edge: (time 0..1, share of the rise 0..1) points.
## The defaults match the bundled ClimbUp clip, so the tucked feet stay on the top
## instead of floating above it. Adjust them for your own clip.
@export var over_rise := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.26, 0.46), Vector2(0.44, 0.53), Vector2(0.62, 0.69), Vector2(0.79, 0.74), Vector2(0.88, 0.87), Vector2(1.0, 1.0)])
@export_group("Wall run-up")
## Жүгіріп келіп қабырғаны бір рет басып, қол жетпейтін жиекті ұстау.
## Run at a wall, plant one foot on it and push up to a ledge that a jump can't reach.
@export var wall_run_enabled := true
## Жиектің аяқтан биіктігі осы аралықта болса. Ledge height range above the feet.
@export var wall_run_min_height := 1.6
@export var wall_run_max_height := 3.8
## Қабырғаны қаншалық алыстан іздейді (капсула шетінен). Wall search distance.
@export var wall_run_reach := 2.8
## Ең аз жүгіру жылдамдығы (м/с). Minimum run speed.
@export var wall_run_min_speed := 2.0
## Табан қабырғаға аяқтан осынша жоғары тиеді (жиек биіктігінің үлесі, метрмен шектеулі).
## Foot plant height on the wall, as a share of the ledge height (clamped in metres).
@export var wall_step_share := 0.38
## Итерілуден жиекке жеткенше уақыт. Time from the foot plant to the hands on the edge.
@export var wall_push_time := 0.32
## Қабырғаны басатын аяқ. Leg that plants on the wall.
@export var wall_step_leg := PackedStringArray(["thigh_r", "calf_r", "foot_r"])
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
var _turn_t := -1.0
var _turn_p0 := Vector3.ZERO
var _turn_pc := Vector3.ZERO
var _turn_p1 := Vector3.ZERO
var _turn_n0 := Vector3.BACK
var _turn_n1 := Vector3.BACK
var _turn_a0: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _turn_info := {}
var _carry_dir := Vector3.ZERO
var _carry_side := 0.0

var _ik: TwoBoneIK3D
var _targets: Array[Marker3D] = []
var _poles: Array[Marker3D] = []
var _ik_weight := 0.0
var _anchors: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _step_hand := -1
var _step_from := Vector3.ZERO
var _step_to := Vector3.ZERO
var _step_t := 0.0
var _last_step_hand := -1
var _pull_time := 0.45
var _wall_from := Vector3.ZERO
var _wall_plant_body := Vector3.ZERO
var _wall_grab := Vector3.ZERO
var _wall_foot := Vector3.ZERO
var _wall_run_t := 0.2
var _wall_dur := 0.5
var _leg_ik: TwoBoneIK3D
var _foot_target: Marker3D
var _knee_pole: Marker3D
var _leg_weight := 0.0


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
			return clampf(_time / _pull_time, 0.0, 1.0)
		WALL:
			return clampf(_time / _wall_dur, 0.0, 1.0)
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
	return _analyze(direction, grab_min_height, grab_max_height, reach_distance, true)


## Жүгіріп келіп қабырғаны басып шығуға болатын жиекті іздейді.
## Look for a ledge to reach with a wall run-up, without starting. {} when none.
func analyze_wall_run(direction: Vector3) -> Dictionary:
	var info := _analyze(direction, wall_run_min_height, wall_run_max_height, wall_run_reach, false)
	if info.is_empty() or not info.can_climb:
		return {}
	return info


## Жерде жүгіріп келе жатқанда, секіру басылғанда шақырыңыз. true: қабырғаға
## жүгіріп шығу басталды (әдеттегі секіруді жасамаңыз).
## Call on the jump press while running on the ground. true = a wall run-up began
## (skip the normal jump).
## airborne: ерте секірсе де, ауада қабырғаға жақындағанда басып шығады.
## airborne: after an early jump, the run-up still starts once the body is near the wall.
func try_wall_run(facing: Vector3, speed: float, airborne := false) -> bool:
	if not wall_run_enabled or _phase != &"" or _cooldown > 0.0 or character == null:
		return false
	if speed < wall_run_min_speed or (not airborne and not character.is_on_floor()):
		return false
	var info := analyze_wall_run(facing)
	_last_info = info
	if info.is_empty():
		return false
	if airborne:
		var feet := character.global_position
		var e: Vector3 = info.edge
		if Vector2(e.x - feet.x, e.z - feet.z).length() > capsule_radius + 0.9:
			return false
	_begin_wall_run(info, speed)
	return true


func _analyze(direction: Vector3, min_h: float, max_h: float, reach: float, need_hang: bool) -> Dictionary:
	if character == null:
		return {}
	var dir := Vector3(direction.x, 0.0, direction.z)
	if dir.length_squared() < 0.0001:
		return {}
	dir = dir.normalized()
	var space := character.get_world_3d().direct_space_state
	var feet := character.global_position

	# 1) Алдыңғы қабырға (кеуде биіктігінде). Wall face at chest height.
	var probe_y := feet.y + min_h - 0.1
	var from := Vector3(feet.x, probe_y, feet.z)
	var wall := _ray(space, from, from + dir * (capsule_radius + reach))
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
	var top := _ray(space, Vector3(probe.x, feet.y + max_h + 0.05, probe.z), Vector3(probe.x, feet.y + min_h - 0.12, probe.z))
	if top.is_empty() or (top.normal as Vector3).y < 0.7:
		return {}
	var top_y: float = (top.position as Vector3).y
	var height := top_y - feet.y
	if height < min_h or height > max_h:
		return {}
	var edge := Vector3(hit.x, top_y, hit.z)
	if not _edge_clear(space, edge, n):
		return {}

	# 3) Асылатын орын: аяқ жерге тимеуі, денеге орын болуы керек.
	# Hang spot: feet off the ground and room for the body.
	var hang := edge + n * hang_wall_distance
	hang.y = top_y - hang_depth
	if need_hang:
		if not _ray(space, hang + Vector3.UP * 0.05, hang + Vector3.DOWN * min_feet_clearance).is_empty():
			return {} # тым аласа: mantle қолданыңыз (too low, use a mantle)
		if not _capsule_free(space, hang + n * 0.08, capsule_radius * 0.6, capsule_height * 0.9):
			return {}
	else:
		# Қабырғаға дейінгі жол бос па (кеуде биіктігінде). Is the run to the wall clear?
		var mid := feet + Vector3.UP * 0.9
		var at_wall := Vector3(hang.x, mid.y, hang.z)
		if not _ray(space, mid, at_wall - dir * 0.05).is_empty():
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
	_turn_t = -1.0
	_carry_dir = Vector3.ZERO
	_climb_req = false
	_drop_req = false
	character.velocity = Vector3.ZERO
	_anchors[0] = _hand_ideal(0)
	_anchors[1] = _hand_ideal(1)
	_step_hand = -1
	_last_step_hand = -1
	hang_started.emit(info)


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if _phase != &"":
		_time += delta
		if _phase == HANG:
			_process_hang(delta)
		elif _phase == WALL:
			_process_wall_run()
		else:
			# Тартылғанда басталған адым аяқталады. A step in progress still lands.
			_advance_step(delta)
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
	if _turn_t >= 0.0:
		_process_turn(delta)
		return
	var right := _right()
	var side := _move.dot(right)
	var away := _move.dot(_normal)
	# Бұрыштан бұрылғаннан кейін джойстикті сол күйі ұстаса, жылжу жалғасады
	# (әйтпесе жаңа қабырғадан "кері тарту" болып, түсіп қалар еді).
	# After turning a corner, holding the stick the same way keeps shimmying on
	# (on the new face that push would otherwise read as pulling away and drop).
	if _carry_dir != Vector3.ZERO:
		if _move.length() > 0.3 and _move.normalized().dot(_carry_dir) > 0.7:
			side = _carry_side
			away = 0.0
		else:
			_carry_dir = Vector3.ZERO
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
			# Сыртқы бұрыш болса, келесі қабырғаға бұрыламыз. Outside corner: turn onto the next face.
			if corner_turn_time > 0.0 and absf(want) > 0.0 and _try_corner(lead):
				return
			_shimmy = 0.0 # жиектің шеті немесе кедергі (end of the ledge or blocked)
		else:
			_edge = next.edge
			_normal = next.normal
			_top_y = next.top_y
			_stand = next.stand
			_can_climb = next.can_climb
	character.global_position = _hang_position()
	_update_hand_steps(delta)


## Сыртқы бұрышты іздейді: жиек осы жақта бітсе, ал қабырға бұрылып, келесі
## бетінде де сол биіктікте жиек болса, сол бетке бұрылуды бастайды.
## Looks for an outside corner: the face ends this way, the wall turns away and the
## next face has the same ledge. Starts swinging round onto it.
func _try_corner(lead: Vector3) -> bool:
	var space := character.get_world_3d().direct_space_state
	var y := _top_y - 0.1
	# Бұрыштың арғы жағынан блокқа қарай сәуле. A ray from beyond the corner back at the block.
	var start := Vector3(_edge.x, y, _edge.z) + lead * 0.7 - _normal * 0.3
	var hit := _ray(space, start, start - lead * 0.9)
	if hit.is_empty():
		return false
	var n1 := Vector3((hit.normal as Vector3).x, 0.0, (hit.normal as Vector3).z)
	if n1.length_squared() < 0.01:
		return false
	n1 = n1.normalized()
	if n1.dot(lead) < 0.85:
		return false
	var plane_d := ((hit.position as Vector3) - _edge).dot(lead)
	if plane_d < -0.05 or plane_d > 0.6:
		return false
	var corner := _edge + lead * plane_d
	corner.y = _top_y
	var new_edge := corner - _normal * (hand_spacing * 0.5 + 0.12)
	var c := _ledge_at(space, new_edge, n1)
	if c.is_empty():
		return false
	if _ledge_at(space, (c.edge as Vector3) - _normal * (hand_spacing * 0.5 + 0.1), n1).is_empty():
		return false
	var p1 := (c.edge as Vector3) + n1 * hang_wall_distance + Vector3.DOWN * hang_depth
	var outward := (_normal + n1).normalized()
	var pc := corner + outward * (hang_wall_distance + 0.35) + Vector3.DOWN * hang_depth
	# Дененің жолы бос болуы керек. The swing path must be clear.
	var mid_body := Vector3.UP * (capsule_height * 0.5)
	if not _ray(space, character.global_position + mid_body, pc + mid_body).is_empty():
		return false
	if not _ray(space, pc + mid_body, p1 + mid_body).is_empty():
		return false
	if not _ray(space, p1 + Vector3.UP * 0.05, p1 + Vector3.DOWN * min_feet_clearance).is_empty():
		return false
	_add_climb_info(space, c)
	_turn_info = c
	_turn_p0 = character.global_position
	_turn_pc = pc
	_turn_p1 = p1
	_turn_n0 = _normal
	_turn_n1 = n1
	_turn_a0[0] = _anchors[0]
	_turn_a0[1] = _anchors[1]
	_turn_t = 0.0
	_step_hand = -1
	_carry_dir = _move.normalized() if _move.length() > 0.3 else Vector3.ZERO
	# Жаңа бетте де сол бағытпен (бұрыштан әрі) жылжимыз. Keep going away from the corner.
	var new_right := (-n1).cross(Vector3.UP).normalized()
	_carry_side = signf(new_right.dot(-_turn_n0))
	corner_turned.emit(n1)
	return true


func _process_turn(delta: float) -> void:
	_turn_t += delta
	var t := clampf(_turn_t / corner_turn_time, 0.0, 1.0)
	var k := smoothstep(0.0, 1.0, t)
	var u := 1.0 - k
	character.global_position = u * u * _turn_p0 + 2.0 * u * k * _turn_pc + k * k * _turn_p1
	var a0 := atan2(_turn_n0.x, _turn_n0.z)
	var a1 := atan2(_turn_n1.x, _turn_n1.z)
	var a := lerp_angle(a0, a1, k)
	_normal = Vector3(sin(a), 0.0, cos(a))
	# Алдыңғы қол бірінші, артқысы кейін жаңа бетке ауысады. Lead hand first, then the other.
	var e1: Vector3 = _turn_info.edge
	var r1 := (-_turn_n1).cross(Vector3.UP).normalized()
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var goal := e1 + r1 * side * hand_spacing * 0.5
		var leading := signf(side) == signf(_carry_side) if _carry_side != 0.0 else i == 1
		var hk := smoothstep(0.0, 0.6, t) if leading else smoothstep(0.4, 1.0, t)
		var p := _turn_a0[i].lerp(goal, hk)
		p += Vector3.UP * sin(hk * PI) * 0.05
		_anchors[i] = p
	if t >= 1.0:
		_turn_t = -1.0
		_normal = _turn_n1
		_edge = _turn_info.edge
		_top_y = _turn_info.top_y
		_stand = _turn_info.stand
		_can_climb = _turn_info.can_climb
		_shimmy = 0.0
		_anchors[0] = _hand_ideal(0)
		_anchors[1] = _hand_ideal(1)
		character.global_position = _hang_position()


## Жиектің берілген нүктеде бар-жоғы (асылып тұрған жиекпен бірдей биіктікте).
## Is the same ledge present at this point?
func _ledge_at(space: PhysicsDirectSpaceState3D, point: Vector3, face := Vector3.ZERO) -> Dictionary:
	var fn := _normal if face == Vector3.ZERO else face
	var y := _top_y - 0.1
	var at := Vector3(point.x, y, point.z)
	var wall := _ray(space, at + fn * 0.4, at - fn * 0.3)
	if wall.is_empty():
		return {}
	var n := Vector3((wall.normal as Vector3).x, 0.0, (wall.normal as Vector3).z)
	if n.length_squared() < 0.01:
		return {}
	n = n.normalized()
	if n.dot(fn) < 0.85:
		return {} # басқа бет (another face)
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


# ------------------------------------------------------------------ wall run-up

func _begin_wall_run(info: Dictionary, speed: float) -> void:
	_phase = WALL
	_time = 0.0
	_normal = info.normal
	_edge = info.edge
	_top_y = info.top_y
	_stand = info.stand
	_can_climb = info.can_climb
	_shimmy = 0.0
	_climb_req = false
	_drop_req = false
	_step_hand = -1
	_last_step_hand = -1
	var feet := character.global_position
	_wall_from = feet
	var height := _top_y - feet.y
	# Табан тиетін нүкте: қабырға бетінде. Foot plant on the wall face.
	var step_h := clampf(height * wall_step_share, 0.55, 1.15)
	var face := _edge + _normal * 0.02
	face.y = feet.y + step_h
	_wall_foot = face
	# Табан тигенде дене қабырғадан сәл алыс, аяқ бүгілген. Body at the plant: leg bent.
	_wall_plant_body = _edge + _normal * (capsule_radius + 0.22)
	_wall_plant_body.y = feet.y + step_h - 0.55
	# Қол жиекке жеткендегі орын (кейін бірден тартылады). Body when the hands reach the edge.
	_wall_grab = _hang_position()
	_wall_grab.y = maxf(_wall_grab.y, feet.y + 0.35)
	var run_dist := Vector2(_wall_plant_body.x - feet.x, _wall_plant_body.z - feet.z).length()
	_wall_run_t = clampf(run_dist / maxf(speed, 0.1), 0.12, 0.4)
	_wall_dur = _wall_run_t + wall_push_time
	_anchors[0] = _hand_ideal(0)
	_anchors[1] = _hand_ideal(1)
	character.velocity = Vector3.ZERO
	wall_run_started.emit(_wall_dur)


func _process_wall_run() -> void:
	if _time < _wall_run_t:
		# Қабырғаға жүгіру және көтерілу. Run in and step up.
		var u := _time / _wall_run_t
		var p := _wall_from.lerp(_wall_plant_body, u)
		p.y = lerpf(_wall_from.y, _wall_plant_body.y, u * u)
		character.global_position = p
		return
	var v := clampf((_time - _wall_run_t) / wall_push_time, 0.0, 1.0)
	# Итерілу: тез көтеріліп, жиекке жақындағанда баяулайды. Push: fast, easing at the top.
	var e := 1.0 - pow(1.0 - v, 2.0)
	var q := _wall_plant_body.lerp(_wall_grab, e)
	character.global_position = q
	if v >= 1.0:
		# Жиекті ұстады. Алға басып тұрса (не секіру басылса) бірден шығады,
		# әйтпесе асылып қалады. Caught the edge: climb straight on while the stick
		# still points at the wall (or jump was pressed), otherwise hang there.
		if _climb_req or _move.dot(-_normal) > 0.3:
			_climb_req = false
			_begin_climb()
		else:
			_phase = HANG
			_time = 0.0
			_snap_from = character.global_position
			_drop_req = false
			hang_started.emit({"edge": _edge, "normal": _normal, "top_y": _top_y, "stand": _stand, "can_climb": _can_climb, "from_wall_run": true})


## Табанды қабырғаға қою салмағы (0..1). Foot plant IK weight over the run-up.
func _wall_leg_want() -> float:
	if _phase != WALL:
		return 0.0
	var plant := _wall_run_t
	var rise := smoothstep(plant * 0.45, plant, _time)
	var fall := 1.0 - smoothstep(plant + wall_push_time * 0.25, plant + wall_push_time * 0.7, _time)
	return minf(rise, fall)


# ------------------------------------------------------------------ climb

func _begin_climb() -> void:
	_pull_time = pull_duration * (0.55 if _phase == WALL else 1.0)
	_phase = PULL
	_time = 0.0
	_shimmy = 0.0
	_climb_from = character.global_position
	_climb_up = _edge + _normal * hang_wall_distance
	_climb_up.y = _top_y - pull_depth
	# Жиектен асу: дене бір қалыпты жылдамдықпен жоғары және ішке жылжиды
	# (ClimbUp анимациясының өз root motion-ы сияқты), соңында баяулайды.
	# Over the edge: the body moves up and in at a steady rate, like the climb
	# clip's own root motion, easing out at the end.
	_climb_over = _stand
	climb_started.emit(_pull_time, over_duration)


func _process_climb() -> void:
	if _phase == PULL:
		var u := clampf(_time / _pull_time, 0.0, 1.0)
		character.global_position = _climb_from.lerp(_climb_up, smoothstep(0.0, 1.0, u))
		if u >= 1.0:
			_phase = OVER
			_time = 0.0
			climb_over_started.emit(over_duration)
		return
	var v := clampf(_time / over_duration, 0.0, 1.0)
	# Тұрақты жылдамдық, соңғы 20% баяулау. Steady pace, easing over the last 20%.
	var w := v / 0.9 if v < 0.8 else 1.0 - pow(1.0 - v, 2.0) / 0.36
	var p := _climb_up.lerp(_climb_over, clampf(w, 0.0, 1.0))
	p.y = lerpf(_climb_up.y, _climb_over.y, _rise_at(v))
	character.global_position = p
	if v >= 1.0:
		_finish(true)


## over_rise нүктелері арасындағы мән. Piecewise-linear lookup in over_rise.
func _rise_at(v: float) -> float:
	if over_rise.size() < 2:
		return smoothstep(0.0, 1.0, v)
	for i in range(1, over_rise.size()):
		var a := over_rise[i - 1]
		var b := over_rise[i]
		if v <= b.x:
			return lerpf(a.y, b.y, clampf((v - a.x) / maxf(b.x - a.x, 0.0001), 0.0, 1.0))
	return over_rise[over_rise.size() - 1].y


func _finish(climbed: bool) -> void:
	_phase = &""
	_shimmy = 0.0
	_turn_t = -1.0
	_carry_dir = Vector3.ZERO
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
	if info.can_climb and over_reach > stand_depth:
		# Орын болса, әрі қарай ішке шығады. Step further in when there is room.
		var far := edge - n * over_reach
		far.y = stand.y
		var far_support := _ray(space, far + Vector3.UP * 0.3, far + Vector3.DOWN * 0.25)
		var mid := stand + Vector3.UP * (capsule_height * 0.5)
		if not far_support.is_empty() and _capsule_free(space, far, capsule_radius * 0.95, capsule_height * 0.95) \
				and _ray(space, mid, far + Vector3.UP * (capsule_height * 0.5)).is_empty():
			info.stand = far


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
	if wall_run_enabled and wall_step_leg.size() == 3 and skeleton.find_bone(wall_step_leg[0]) >= 0:
		_leg_ik = TwoBoneIK3D.new()
		_leg_ik.name = "WallStepIK"
		skeleton.add_child(_leg_ik)
		_leg_ik.setting_count = 1
		_leg_ik.set_root_bone_name(0, wall_step_leg[0])
		_leg_ik.set_middle_bone_name(0, wall_step_leg[1])
		_leg_ik.set_end_bone_name(0, wall_step_leg[2])
		_foot_target = Marker3D.new()
		_foot_target.name = "WallFootTarget"
		add_child(_foot_target)
		_knee_pole = Marker3D.new()
		_knee_pole.name = "WallKneePole"
		add_child(_knee_pole)
		_leg_ik.set_target_node(0, _leg_ik.get_path_to(_foot_target))
		_leg_ik.set_pole_node(0, _leg_ik.get_path_to(_knee_pole))
		_leg_ik.influence = 0.0
		_leg_ik.active = false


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


## Жылжығанда қолдар кезекпен адым басады: артта қалған қол, екеуі де артта
## болса, алдыңғы адымды баспаған қол. Адым дене баратын жерге қарай алға түседі.
## While shimmying the hands step in turn: the hand that fell behind, or, when both
## did, the one that did not step last. Each step lands ahead of where the body is going.
func _update_hand_steps(delta: float) -> void:
	if _advance_step(delta):
		return
	var need: Array[int] = []
	for i in 2:
		if _anchors[i].distance_to(_hand_ideal(i)) > hand_step_distance:
			need.append(i)
	if need.is_empty():
		return
	var hand := need[0]
	if need.size() == 2:
		if _last_step_hand >= 0:
			hand = 1 - _last_step_hand
		else:
			hand = 1 if _shimmy > 0.0 else 0
	# Адым кезінде және келесі қолдың адымы кезінде дене жылжиды. Lead for both steps.
	var to := _hand_ideal(hand) + _right() * _shimmy * hand_step_time * 1.5
	var space := character.get_world_3d().direct_space_state
	var c := _ledge_at(space, to)
	if c.is_empty():
		to = _hand_ideal(hand) # жиектің шеті (end of the ledge)
	else:
		to = c.edge
	_step_hand = hand
	_step_t = 0.0
	_step_from = _anchors[hand]
	_step_to = to


## Басталған адымды жалғастырады. true: адым әлі жүріп жатыр.
## Moves an ongoing hand step on. Returns true while a step is running.
func _advance_step(delta: float) -> bool:
	if _step_hand < 0:
		return false
	_step_t += delta / hand_step_time
	if _step_t >= 1.0:
		_anchors[_step_hand] = _step_to
		_last_step_hand = _step_hand
		_step_hand = -1
		return false
	return true


func _update_ik(delta: float) -> void:
	_update_leg_ik(delta)
	var want := 0.0
	match _phase:
		HANG, PULL:
			want = 1.0
		WALL:
			# Қолдар итерілу кезінде жиекке созылады. Hands reach for the edge during the push.
			want = smoothstep(_wall_run_t + wall_push_time * 0.35, _wall_dur, _time)
		OVER:
			# Дене жиекке көтерілгенде қолдар жиектен босайды. Hands let go over the edge.
			want = 1.0 - smoothstep(0.1, 0.45, get_phase_progress())
	if _phase == WALL:
		_ik_weight = want
	else:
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


## Қабырғаны басатын табан. Places the stepping foot on the wall during the run-up.
func _update_leg_ik(_delta: float) -> void:
	_leg_weight = _wall_leg_want()
	if _leg_ik == null:
		return
	_leg_ik.influence = _leg_weight
	_leg_ik.active = _leg_weight > 0.0
	if _leg_weight <= 0.0:
		return
	_foot_target.global_position = _wall_foot
	var right := _right()
	var hip := character.global_position + Vector3.UP * 0.95 + right * 0.1
	_knee_pole.global_position = hip - _normal * 0.8 + Vector3.UP * 0.5


## Табан IK салмағы (тесттер үшін). Foot plant IK weight, for tests and HUDs.
func get_wall_step_weight() -> float:
	return _leg_weight


## Табан қабырғаға тиетін нүкте. Where the stepping foot meets the wall.
func get_wall_step_point() -> Vector3:
	return _wall_foot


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
