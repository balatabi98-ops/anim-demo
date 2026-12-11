class_name HitRagdoll
extends Node
## Соққыға жауап беру жүйесі: жеңіл соққыдан серпілу, күшті соққыдан немесе биіктен
## құлағанда толық ragdoll, біраз жатқан соң жатқан қалпынан тегіс орнынан тұру.
## Hit reactions for a skeletal CharacterBody3D: light hits flinch the upper body,
## strong hits or hard falls switch to a full ragdoll, then the character gets up
## from the pose it landed in.
##
## Қолдану / Usage:
##   1. Бұл түйінді CharacterBody3D ішіне қосыңыз, [member skeleton] мен [member visual_root] беріңіз.
##   2. Соққыда [method apply_hit] шақырыңыз (нүкте мен импульс, әлем координатасында).
##   3. [method is_busy] true болғанда кейіпкерді өзіңіз жүргізбеңіз.
##   4. [signal get_up_started] келгенде тұру анимациясын қосыңыз, [signal recovered]
##      келгенде қалыпты басқаруға оралыңыз.

## Кез келген соққы. strong = ragdoll-ге ауысты ма. Any hit; strong = it started a ragdoll.
signal hit_received(point: Vector3, impulse: Vector3, strong: bool)
## Толық ragdoll басталды. reason: "hit" немесе "fall".
signal ragdoll_started(reason: StringName)
## Тұру басталды. face_up = шалқасынан жатыр. Play your get-up animation here.
signal get_up_started(face_up: bool, duration: float)
## Кейіпкер толық тұрды. Character is back on its feet.
signal recovered

enum State { NORMAL, RAGDOLL, GETTING_UP }

@export var character: CharacterBody3D
## Анимацияланатын қаңқа. The animated skeleton.
@export var skeleton: Skeleton3D
## Кейіпкердің бағытын беретін түйін (тек Y бойынша бұрылады). Node you rotate for facing.
@export var visual_root: Node3D
@export var hips_bone := &"Hips"

@export_group("Hits")
## Осыдан күшті импульс ragdoll бастайды (Н·с). Impulse that triggers a full ragdoll.
@export var strong_hit_impulse := 40.0
## Жеңіл соққыда кейіпкер қанша ығысады. Character velocity added per unit of impulse.
@export var knockback_scale := 0.04
## Серпілу таралатын радиус (метр). Flinch falloff radius from the hit point.
@export var flinch_radius := 0.9
## Серпілетін сүйектер: аты -> салмақ. Bones that flinch: name -> weight.
@export var flinch_bones := {
	"Spine": 0.35, "Chest": 0.45, "Neck": 0.3, "Head": 0.5,
	"UpperArm.L": 0.6, "UpperArm.R": 0.6, "LowerArm.L": 0.3, "LowerArm.R": 0.3,
}
## Ragdoll басталғанда соққы импульсін күшейту. Extra push on the hit body part.
@export var ragdoll_impulse_scale := 1.4

@export_group("Falling")
## Осы жылдамдықпен құласа, ауада ragdoll басталады (м/с). 0 = өшірулі.
## Falling faster than this (m/s) switches to ragdoll mid-air. 0 disables it.
@export var fall_ragdoll_speed := 8.5

@export_group("Ragdoll")
## Физикалық сүйектерді өзі жасау. Build PhysicalBone3D bodies automatically
## (if the skeleton has no PhysicalBoneSimulator3D yet).
@export var auto_build := true
## Бос болса, сүйектер автоматты таңдалады. Empty = automatic choice.
@export var ragdoll_bones := PackedStringArray()
## Сүйек аты -> радиус (метр). Optional radius per bone.
@export var bone_radius := {}
@export var total_mass := 65.0
@export_flags_3d_physics var ragdoll_layer := 4
@export_flags_3d_physics var ragdoll_mask := 1 | 8
## Ragdoll кезінде кейіпкер капсуласын өшіру. Disable the character capsule while ragdolled.
@export var disable_character_collision := true

@export_group("Get up")
@export var min_lie_time := 1.2
@export var max_lie_time := 5.0
## Денелер осыдан баяу қозғалса, тоқтады деп саналады. Settled below this speed (m/s).
@export var settle_speed := 0.35
## Шалқасынан тұру анимациясы. Get-up from the back.
@export var get_up_back_animation: Animation
## Етпетінен тұру анимациясы. Get-up from the front.
@export var get_up_front_animation: Animation
@export var get_up_speed := 1.0
## Ragdoll қалпынан анимацияға ауысу уақыты. Blend from the ragdoll pose to the animation.
@export var blend_time := 0.4
## Жамбас сүйегінің басқа қарайтын осі. Hips bone axis pointing toward the head.
@export var hips_up_axis := Vector3.UP
## Жамбас сүйегінің ішке (алға) қарайтын осі. Hips bone axis pointing to the belly.
@export var hips_forward_axis := Vector3.BACK
@export_flags_3d_physics var floor_mask := 1

var simulator: PhysicalBoneSimulator3D
var flinch: HitFlinchModifier
var pose_blend: RagdollPoseBlend

var _state := State.NORMAL
var _timer := 0.0
var _still_time := 0.0
var _get_up_duration := 1.0
var _bodies: Array[PhysicalBone3D] = []
var _disabled_shapes: Array[CollisionShape3D] = []
var _pending_impulse := Vector3.ZERO
var _pending_point := Vector3.ZERO
var _pending_velocity := Vector3.ZERO
var _pending_frames := 0


func _ready() -> void:
	if character == null and get_parent() is CharacterBody3D:
		character = get_parent()
	if skeleton == null and character != null:
		skeleton = _find_skeleton(character)
	if visual_root == null and skeleton != null:
		visual_root = skeleton.get_parent() as Node3D
	if skeleton == null:
		push_error("HitRagdoll: no Skeleton3D found")
		set_physics_process(false)
		return
	_setup.call_deferred()


func _find_skeleton(n: Node) -> Skeleton3D:
	for c in n.get_children():
		if c is Skeleton3D:
			return c
		var s := _find_skeleton(c)
		if s:
			return s
	return null


func _setup() -> void:
	for c in skeleton.get_children():
		if c is PhysicalBoneSimulator3D:
			simulator = c
	if simulator == null and auto_build:
		var b := RagdollBuilder.new()
		b.radius_overrides = bone_radius
		b.total_mass = total_mass
		b.collision_layer = ragdoll_layer
		b.collision_mask = ragdoll_mask
		simulator = b.build(skeleton, ragdoll_bones)
	if simulator:
		for c in simulator.get_children():
			if c is PhysicalBone3D:
				_bodies.append(c)
		if character:
			simulator.physical_bones_add_collision_exception(character.get_rid())
	flinch = HitFlinchModifier.new()
	flinch.name = "HitFlinch"
	flinch.set_bones(flinch_bones)
	skeleton.add_child(flinch)
	pose_blend = RagdollPoseBlend.new()
	pose_blend.name = "RagdollPoseBlend"
	skeleton.add_child(pose_blend)
	# Ретімен: анимация -> серпілу -> тұру ауысуы -> физика. Modifier order matters.
	if simulator:
		skeleton.move_child(simulator, -1)


# ------------------------------------------------------------------ public API

## Денеге (капсула немесе физикалық сүйек) тиесілі HitRagdoll-ды табу.
## Finds the HitRagdoll that owns [param body] (the character or one of its physical bones).
static func find_for(body: Node) -> HitRagdoll:
	var n := body
	while n != null:
		if n is HitRagdoll:
			return n
		for c in n.get_children():
			if c is HitRagdoll:
				return c
		n = n.get_parent()
	return null


## Кейіпкерді соғу. point/impulse әлем координатасында. Hit the character (world space).
func apply_hit(point: Vector3, impulse: Vector3) -> void:
	var strong := impulse.length() >= strong_hit_impulse
	match _state:
		State.RAGDOLL:
			# Физика допты өзі итереді, сондықтан аздап қана қосамыз. Physics already pushes.
			_push_nearest(point, impulse * 0.5)
		_:
			if strong:
				var v := character.velocity if character else Vector3.ZERO
				start_ragdoll(&"hit", v, point, impulse * ragdoll_impulse_scale)
			else:
				_flinch(point, impulse)
	hit_received.emit(point, impulse, strong)


## Ragdoll-ді кодпен бастау. Start the ragdoll from code.
func start_ragdoll(reason: StringName = &"hit", velocity := Vector3.ZERO, point := Vector3.ZERO, impulse := Vector3.ZERO) -> void:
	if simulator == null or _state == State.RAGDOLL:
		return
	_state = State.RAGDOLL
	_timer = 0.0
	_still_time = 0.0
	flinch.reset()
	pose_blend.clear()
	if disable_character_collision and character:
		_set_character_collision(false)
	simulator.physical_bones_start_simulation()
	# Денелер келесі физика қадамында ғана қозғала алады. Bodies wake on the next step.
	_pending_velocity = velocity
	_pending_point = point
	_pending_impulse = impulse
	_pending_frames = 1
	ragdoll_started.emit(reason)


## Кейіпкер ragdoll немесе тұру күйінде ме. True while ragdolled or getting up.
func is_busy() -> bool:
	return _state != State.NORMAL


func is_ragdoll() -> bool:
	return _state == State.RAGDOLL


func is_getting_up() -> bool:
	return _state == State.GETTING_UP


func get_state_name() -> StringName:
	return [&"normal", &"ragdoll", &"getting_up"][_state]


## Дененің (жамбастың) әлемдегі орны: камера үшін. Hips position in the world (for cameras).
func get_body_position() -> Vector3:
	var hb := _hips_body()
	if _state == State.RAGDOLL and hb:
		return (hb.global_transform * hb.body_offset.affine_inverse()).origin
	var idx := skeleton.find_bone(hips_bone)
	return skeleton.global_transform * skeleton.get_bone_global_pose(idx).origin


# ------------------------------------------------------------------ internals

func _flinch(point: Vector3, impulse: Vector3) -> void:
	var inv := skeleton.global_transform.affine_inverse()
	flinch.add_hit(inv * point, inv.basis * impulse, flinch_radius)
	if character:
		character.velocity += Vector3(impulse.x, 0.0, impulse.z) * knockback_scale


func _push_nearest(point: Vector3, impulse: Vector3) -> void:
	var best: PhysicalBone3D
	var best_d := INF
	for b in _bodies:
		var d := b.global_position.distance_squared_to(point)
		if d < best_d:
			best_d = d
			best = b
	if best:
		best.apply_impulse(impulse, point - best.global_position)


func _hips_body() -> PhysicalBone3D:
	for b in _bodies:
		if b.bone_name == String(hips_bone):
			return b
	return null


func _set_character_collision(enabled: bool) -> void:
	if not enabled:
		_disabled_shapes.clear()
		for c in character.get_children():
			if c is CollisionShape3D and not c.disabled:
				c.disabled = true
				_disabled_shapes.append(c)
	else:
		for c in _disabled_shapes:
			c.disabled = false
		_disabled_shapes.clear()


func _physics_process(delta: float) -> void:
	match _state:
		State.NORMAL:
			if fall_ragdoll_speed > 0.0 and character and not character.is_on_floor() \
					and character.velocity.y < -fall_ragdoll_speed:
				start_ragdoll(&"fall", character.velocity)
		State.RAGDOLL:
			_update_ragdoll(delta)
		State.GETTING_UP:
			_timer += delta
			pose_blend.weight = clampf(1.0 - _timer / maxf(blend_time, 0.01), 0.0, 1.0)
			if _timer >= _get_up_duration:
				pose_blend.clear()
				_state = State.NORMAL
				recovered.emit()


func _update_ragdoll(delta: float) -> void:
	if _pending_frames > 0:
		_pending_frames -= 1
		if _pending_frames == 0:
			for b in _bodies:
				b.linear_velocity = _pending_velocity
			if _pending_impulse != Vector3.ZERO:
				_push_nearest(_pending_point, _pending_impulse)
		return
	_timer += delta
	var speed := 0.0
	for b in _bodies:
		speed += b.linear_velocity.length()
	speed /= maxf(_bodies.size(), 1)
	_still_time = _still_time + delta if speed < settle_speed else 0.0
	if (_timer > min_lie_time and _still_time > 0.3) or _timer > max_lie_time:
		_start_get_up()


func _start_get_up() -> void:
	var hb := _hips_body()
	if hb == null:
		return
	# 1) Ragdoll-дің әлемдегі қалпын сақтаймыз. Capture world transforms of the bodies' bones.
	var world := {}
	for b in _bodies:
		var idx := skeleton.find_bone(b.bone_name)
		world[idx] = (b.global_transform * b.body_offset.affine_inverse()).orthonormalized()
	var hips_idx := skeleton.find_bone(hips_bone)
	var hips_world: Transform3D = world[hips_idx]
	var face_up := (hips_world.basis * hips_forward_axis).y > 0.0
	var anim := get_up_back_animation if face_up else get_up_front_animation
	simulator.physical_bones_stop_simulation()

	# 2) Кейіпкерді жатқан денеге туралаймыз. Align the character root to the body.
	if visual_root and character:
		var start := _anim_start_hips(anim)
		var skel_in_visual := visual_root.global_transform.affine_inverse() * skeleton.global_transform
		var a_dir := skel_in_visual.basis * (start.basis * hips_up_axis)
		var w_dir := hips_world.basis * hips_up_axis
		var yaw := atan2(w_dir.x, w_dir.z) - atan2(a_dir.x, a_dir.z)
		visual_root.global_basis = Basis(Vector3.UP, yaw)
		character.global_position = hips_world.origin
		var anim_hips_world := skeleton.global_transform * start.origin
		var shift := hips_world.origin - anim_hips_world
		character.global_position += Vector3(shift.x, 0.0, shift.z)
		character.global_position.y = _floor_height(hips_world.origin)
		character.velocity = Vector3.ZERO
	if disable_character_collision and character:
		_set_character_collision(true)

	# 3) Сақталған қалыпты жаңа қаңқа кеңістігіне ауыстырамыз. Re-express the snapshot.
	var inv := skeleton.global_transform.affine_inverse()
	var model := {}
	for idx in world:
		model[idx] = inv * world[idx]
	var local := {}
	for idx in model:
		var parent := skeleton.get_bone_parent(idx)
		var parent_model: Transform3D
		if parent < 0:
			parent_model = Transform3D()
		elif model.has(parent):
			parent_model = model[parent]
		else:
			parent_model = skeleton.get_bone_global_pose(parent)
		local[idx] = (parent_model.affine_inverse() * model[idx]).orthonormalized()
	pose_blend.set_snapshot(local)
	pose_blend.weight = 1.0

	_get_up_duration = (anim.length if anim else 1.5) / maxf(get_up_speed, 0.01)
	_state = State.GETTING_UP
	_timer = 0.0
	get_up_started.emit(face_up, _get_up_duration)


## Анимацияның бірінші кадрындағы жамбас қалпы (қаңқа кеңістігінде). Hips pose at t=0.
func _anim_start_hips(anim: Animation) -> Transform3D:
	var idx := skeleton.find_bone(hips_bone)
	var xf := skeleton.get_bone_rest(idx)
	if anim == null:
		return Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.15, 0))
	for t in anim.get_track_count():
		var path := String(anim.track_get_path(t))
		if not path.ends_with(":" + String(hips_bone)):
			continue
		match anim.track_get_type(t):
			Animation.TYPE_POSITION_3D:
				xf.origin = anim.position_track_interpolate(t, 0.0)
			Animation.TYPE_ROTATION_3D:
				xf.basis = Basis(anim.rotation_track_interpolate(t, 0.0))
	return xf


func _floor_height(at: Vector3) -> float:
	var space := character.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.DOWN * 3.0, floor_mask)
	q.exclude = [character.get_rid()]
	var hit := space.intersect_ray(q)
	return hit.position.y if hit else at.y - 0.12
