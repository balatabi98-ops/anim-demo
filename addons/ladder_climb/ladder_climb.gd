class_name LadderClimb
extends Node
## Баспалдаққа өрмелеу CharacterBody3D үшін. Ата-анасы - кейіпкер. Қолдар мен
## аяқтарды басқыштарға IK қояды: сол қол мен оң аяқ бірге, сосын оң қол мен сол аяқ.
## Үстіне жеткенде жиектен асып шығады, түбіне жеткенде жерге түседі.
## Ladder climbing for a CharacterBody3D (the parent). IK puts hands and feet on the
## rungs in a diagonal gait (left hand with right foot, then right hand with left foot).
## Climbs off over the top, steps off at the bottom.

## Басталды. (Started climbing.)
signal ladder_started
## Үстіне шығу басталды. (Climbing off at the top, duration in seconds.)
signal exit_started(duration: float)
## Бітті. on_top: үстіне шықты ма. (Finished; on_top = climbed off at the top.)
signal ladder_finished(on_top: bool)

const CLIMB := &"climb"
const EXIT := &"exit"

@export var character: CharacterBody3D
@export var skeleton: Skeleton3D
## Өрмелеу жылдамдығы м/с. Climb speed.
@export var climb_speed := 1.1
## Дене баспалдақтан қаншалық алыс. Body distance from the ladder plane.
@export var body_offset := 0.36
## Баспалдаққа жабысу арақашықтығы. How close the body must be to grab on.
## Баспалдақтың бүйірінен қаншалықты алыс тұрып та ұстай алады (м).
## How far beside the ladder's rails the character can still grab it (m).
@export var side_reach := 0.55
@export var grab_distance := 0.9
## Үстіне шығатын биіктік (жоғарыдан қанша төмен). Climb off this far below the top.
@export var exit_below_top := 1.0
@export var exit_duration := 0.85
## Үстінде жиектен әрі қанша ішке тұрамыз. Where to stand on top, past the edge.
@export var stand_depth := 0.55
@export var attach_time := 0.25
## Қолдың басқышы (дене биіктігіне қатысты басқыш саны). Hand and foot rung offsets.
@export var hand_rungs := 7
@export var foot_rungs := 2
@export var hand_spacing := 0.36
@export var foot_spacing := 0.24
@export var use_ik := true
@export var left_arm := PackedStringArray(["upperarm_l", "lowerarm_l", "hand_l"])
@export var right_arm := PackedStringArray(["upperarm_r", "lowerarm_r", "hand_r"])
@export var left_leg := PackedStringArray(["thigh_l", "calf_l", "foot_l"])
@export var right_leg := PackedStringArray(["thigh_r", "calf_r", "foot_r"])
@export var shoulder_height := 1.4
@export var hip_height := 0.95

var _phase: StringName = &""
var _ladder: Ladder
var _u := 0.0          # дене биіктігі баспалдақ түбінен (body height above the foot)
var _vel := 0.0
var _move := Vector3.ZERO
var _jump_req := false
var _time := 0.0
var _from := Vector3.ZERO
var _exit_to := Vector3.ZERO
var _ik: TwoBoneIK3D
var _targets: Array[Marker3D] = []
var _poles: Array[Marker3D] = []
var _ik_weight := 0.0
var _limb_pos: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]


func _ready() -> void:
	if character == null and get_parent() is CharacterBody3D:
		character = get_parent()
	_setup_ik.call_deferred()


# ------------------------------------------------------------------ API

func is_active() -> bool:
	return _phase != &""


func get_phase() -> StringName:
	return _phase


## Кейіпкер қарайтын бағыт (баспалдаққа). Direction the body faces (into the ladder).
func get_direction() -> Vector3:
	return -_ladder.get_normal() if _ladder != null else Vector3.FORWARD


func get_ladder() -> Ladder:
	return _ladder


## Баспалдақ бойымен көтерілу (м). Height climbed so far.
func get_height() -> float:
	return _u


func get_ik_weight() -> float:
	return _ik_weight


## Аяқ-қол нысанасы: 0 сол қол, 1 оң қол, 2 сол аяқ, 3 оң аяқ.
## Limb target: 0 left hand, 1 right hand, 2 left foot, 3 right foot.
func get_limb_target(index: int) -> Vector3:
	return _limb_pos[index]


## Жерде жүргенде шақырыңыз. move_dir: джойстик. true - баспалдаққа жабысты.
## Call while walking on the floor; true when the body grabbed a ladder.
func try_attach(move_dir: Vector3, min_dot := 0.3) -> bool:
	if _phase != &"" or character == null or move_dir.length() < 0.3:
		return false
	var ladder := find_ladder(character.global_position)
	if ladder == null:
		return false
	# Қиғаш келсе де ұстайды (телефонда джойстик дәл тура болмайды).
	# Approaching at an angle still grabs: a phone stick is rarely straight.
	if move_dir.normalized().dot(-ladder.get_normal()) < min_dot:
		return false
	_ladder = ladder
	_phase = CLIMB
	_time = 0.0
	_from = character.global_position
	_u = clampf(character.global_position.y - ladder.global_position.y, 0.0, ladder.height - exit_below_top)
	_vel = 0.0
	_jump_req = false
	# Алдыңғы өрмелеуден қалған джойстик бағыты бірден түсіріп жібермесін.
	# Start from this push, not a stale one left from the last climb.
	_move = move_dir
	character.velocity = Vector3.ZERO
	ladder_started.emit()
	return true


## Түбіне жақын баспалдақты іздейді. A ladder whose foot is within reach, or null.
func find_ladder(feet: Vector3) -> Ladder:
	for node in character.get_tree().get_nodes_in_group(&"ladder"):
		var l := node as Ladder
		if l == null:
			continue
		var local := l.to_local(feet)
		if absf(local.x) < l.width * 0.5 + side_reach and local.z > -0.05 and local.z < grab_distance and local.y > -0.3 and local.y < 0.6:
			return l
	return null


## Әр кадр шақырыңыз. move_dir: баспалдаққа қарай - жоғары, кері - төмен.
## Call every frame while active. Pushing toward the ladder climbs up, away climbs down.
func update_input(move_dir: Vector3, jump: bool) -> void:
	_move = move_dir
	_jump_req = _jump_req or jump


## Бірден босату. (Let go now.)
func release() -> void:
	if _phase != &"":
		_finish(false)


# ------------------------------------------------------------------ physics

func _physics_process(delta: float) -> void:
	if _phase == &"" or character == null:
		_update_ik(delta)
		return
	_time += delta
	if _phase == CLIMB:
		_process_climb(delta)
	elif _phase == EXIT:
		_process_exit()
	_update_ik(delta)


func _process_climb(delta: float) -> void:
	var n := _ladder.get_normal()
	if _jump_req:
		# Секіріп артқа түсу. Jump off backwards.
		_jump_req = false
		_finish(false)
		character.velocity = n * 2.5 + Vector3.UP * 3.0
		return
	var want := clampf(_move.dot(-n) / 0.5, -1.0, 1.0) if _move.length() > 0.2 else 0.0
	_vel = move_toward(_vel, want * climb_speed, 6.0 * delta)
	_u += _vel * delta
	var top := _ladder.height - exit_below_top
	if _u >= top and want > 0.1:
		_u = top
		_begin_exit()
		return
	_u = minf(_u, top)
	if _u <= 0.0:
		_u = 0.0
		if want < -0.1:
			_finish(false)
			return
	var p := _ladder.global_position + n * body_offset + Vector3.UP * _u
	if _time < attach_time:
		p = _from.lerp(p, smoothstep(0.0, attach_time, _time))
	character.global_position = p
	character.velocity = Vector3.ZERO


func _begin_exit() -> void:
	_phase = EXIT
	_time = 0.0
	_from = character.global_position
	var n := _ladder.get_normal()
	_exit_to = _ladder.global_position + Vector3.UP * _ladder.height - n * stand_depth
	exit_started.emit(exit_duration)


func _process_exit() -> void:
	var v := clampf(_time / exit_duration, 0.0, 1.0)
	# Алдымен жоғары, сосын ішке. Up first, then in over the edge.
	var up := 1.0 - pow(1.0 - minf(v / 0.65, 1.0), 2.0)
	var fwd := smoothstep(0.35, 1.0, v)
	var p := _from.lerp(_exit_to, fwd)
	p.y = lerpf(_from.y, _exit_to.y, up)
	character.global_position = p
	character.velocity = Vector3.ZERO
	if v >= 1.0:
		_finish(true)


func _finish(on_top: bool) -> void:
	_phase = &""
	_move = Vector3.ZERO
	_time = 0.0
	_vel = 0.0
	if on_top:
		character.velocity = Vector3.ZERO
	ladder_finished.emit(on_top)


# ------------------------------------------------------------------ gait

## Аяқ-қолдың басқыш нөмірі (бөлшек - ауысып жатыр). Rung index of a limb (fraction = moving).
func _limb_rung(limb: int) -> float:
	var hand := limb < 2
	# Диагональ жұптар: сол қол + оң аяқ (0), оң қол + сол аяқ (1). Diagonal pairs.
	var pair := 0 if limb == 0 or limb == 3 else 1
	var c := hand_rungs if hand else foot_rungs
	var u := _u / _ladder.rung_spacing
	var t := (u - pair) / 2.0
	var k := floorf(t)
	var f := t - k
	var hold := 2.0 * k + pair + c
	var r := hold
	if f < 0.5:
		r = lerpf(hold - 2.0, hold, smoothstep(0.0, 1.0, f * 2.0))
	return clampf(r, 0.0, float(_ladder.rung_count()))


func _limb_world(limb: int) -> Vector3:
	var n := _ladder.get_normal()
	var right := (-n).cross(Vector3.UP).normalized()
	var hand := limb < 2
	var side := -1.0 if limb % 2 == 0 else 1.0
	var r := _limb_rung(limb)
	var lift := sin(PI * (r - floorf(r))) if r != floorf(r) else 0.0
	var p := _ladder.rung_point(r)
	if hand:
		p += right * side * hand_spacing * 0.5 + n * 0.07 - Vector3.UP * 0.03
	else:
		p += right * side * foot_spacing * 0.5 + n * 0.11 + Vector3.UP * 0.08
		if r <= 0.0:
			# Жердегі табан. A foot still on the ground.
			p = character.global_position + right * side * 0.12
	return p + n * lift * 0.1


# ------------------------------------------------------------------ IK

func _setup_ik() -> void:
	if not use_ik or skeleton == null or _ik != null:
		return
	_ik = TwoBoneIK3D.new()
	_ik.name = "LadderIK"
	skeleton.add_child(_ik)
	_ik.setting_count = 4
	var chains := [left_arm, right_arm, left_leg, right_leg]
	for i in 4:
		var bones: PackedStringArray = chains[i]
		_ik.set_root_bone_name(i, bones[0])
		_ik.set_middle_bone_name(i, bones[1])
		_ik.set_end_bone_name(i, bones[2])
		var t := Marker3D.new()
		t.name = "LadderTarget%d" % i
		add_child(t)
		var p := Marker3D.new()
		p.name = "LadderPole%d" % i
		add_child(p)
		_targets.append(t)
		_poles.append(p)
		_ik.set_target_node(i, _ik.get_path_to(t))
		_ik.set_pole_node(i, _ik.get_path_to(p))
	_ik.influence = 0.0
	_ik.active = false


func _update_ik(delta: float) -> void:
	var want := 0.0
	if _phase == CLIMB:
		want = 1.0
	elif _phase == EXIT:
		want = 1.0 - smoothstep(0.05, 0.4, _time / exit_duration)
	if _phase == EXIT:
		_ik_weight = minf(_ik_weight, want)
	else:
		_ik_weight = move_toward(_ik_weight, want, delta / 0.2)
	if _ladder == null:
		return
	if _phase == CLIMB:
		for i in 4:
			_limb_pos[i] = _limb_world(i)
	if _ik == null:
		return
	_ik.influence = _ik_weight
	_ik.active = _ik_weight > 0.0
	if _ik_weight <= 0.0:
		return
	var n := _ladder.get_normal()
	var right := (-n).cross(Vector3.UP).normalized()
	var base := character.global_position
	for i in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		_targets[i].global_position = _limb_pos[i]
		if i < 2:
			var shoulder := base + Vector3.UP * shoulder_height + right * side * 0.2
			_poles[i].global_position = shoulder + right * side * 0.4 - Vector3.UP * 0.4 + n * 0.25
		else:
			var hip := base + Vector3.UP * hip_height + right * side * 0.1
			_poles[i].global_position = hip - n * 0.8 + right * side * 0.15 + Vector3.UP * 0.2
